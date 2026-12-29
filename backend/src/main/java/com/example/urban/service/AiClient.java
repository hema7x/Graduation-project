package com.example.urban.service;

import com.example.urban.enums.IssueType;
import com.example.urban.enums.RepairCheck;
import com.example.urban.exception.HttpErrors;
import com.fasterxml.jackson.annotation.JsonProperty;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestClientResponseException;

import java.math.BigDecimal;
import java.net.http.HttpClient;
import java.nio.file.Path;
import java.time.Duration;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/** Talks to the Python AI service and rejects answers the app cannot use. */
@Slf4j
@Component
public class AiClient {

    private static final Duration CONNECT_TIMEOUT = Duration.ofSeconds(5);
    private static final Duration READ_TIMEOUT = Duration.ofSeconds(30);

    private final RestClient restClient;

    /** A problem found in a photo. {@code problemType} is the AI's own name for it, such as "pothole". */
    public record Detection(String problemType, IssueType issueType, BigDecimal confidence, int severityScore) {
    }

    /** A photo stored on disk and where it was taken. */
    public record LocatedPhoto(@JsonProperty("image_path") String path,
                               @JsonProperty("lat") double latitude,
                               @JsonProperty("lng") double longitude,
                               @JsonProperty("problem_type") String problemType) {
    }

    public enum DuplicateDecision { CONFIRMED, POSSIBLE, NOT_DUPLICATE }

    public record RepairComparison(RepairCheck decision, BigDecimal changeScore, BigDecimal repairScore) {
    }

    private record AnalyzeImageResponse(List<RawDetection> detections,
                                        @JsonProperty("rejection_reason") String rejectionReason) {
    }

    private record RawDetection(@JsonProperty("problem_type") String problemType,
                                Double confidence,
                                @JsonProperty("severity_score") Double severityScore) {

        private double confidenceOrZero() {
            return confidence == null ? 0 : confidence;
        }
    }

    private record PriorityResponse(@JsonProperty("priority_score") Double priorityScore) {
    }

    private record DuplicateResponse(String decision, Double similarity) {
    }

    private record RepairResponse(String decision, @JsonProperty("change_score") Double changeScore,
                                  @JsonProperty("repair_score") Double repairScore) {
    }

    public AiClient(@Value("${app.ai.base-url}") String baseUrl) {
        var requestFactory = new JdkClientHttpRequestFactory(
                HttpClient.newBuilder().connectTimeout(CONNECT_TIMEOUT).build());
        requestFactory.setReadTimeout(READ_TIMEOUT);
        this.restClient = RestClient.builder().baseUrl(baseUrl).requestFactory(requestFactory).build();
    }

    /**
     * Returns the problem the AI is most confident about.
     * {@code placeNote} is what the citizen wrote about the place; problems near a vital place are more severe.
     */
    public Detection detectProblem(byte[] photo, String contentType, double latitude, double longitude,
                                   String placeNote) {
        AnalyzeImageResponse response = post("/ai/analyze-image", MediaType.MULTIPART_FORM_DATA,
                toMultipart(photo, contentType, latitude, longitude, placeNote), AnalyzeImageResponse.class);
        List<RawDetection> detections = response.detections() == null ? List.of() : response.detections();
        RawDetection best = detections.stream()
                .max(Comparator.comparingDouble(RawDetection::confidenceOrZero))
                .orElseThrow(() -> HttpErrors.unprocessable(rejectionMessage(response.rejectionReason())));

        double confidence = requireInRange(best.confidence(), 1, "confidence");
        double severity = requireInRange(best.severityScore(), 100, "severity");
        String problemType = String.valueOf(best.problemType()).trim().toLowerCase(Locale.ROOT);
        return new Detection(problemType, toIssueType(problemType), BigDecimal.valueOf(confidence), (int) severity);
    }

    /** Returns a score from 0 to 100 for a report that is being submitted now. */
    public BigDecimal scorePriority(Detection detection, long similarReports, long hotspotReports) {
        PriorityResponse response = postJson("/ai/priority", Map.of(
                "problem_type", detection.problemType(),
                "severity_score", detection.severityScore(),
                "similar_reports_count", similarReports,
                "days_open", 0,
                "hotspot_report_count", hotspotReports), PriorityResponse.class);
        return BigDecimal.valueOf(requireInRange(response.priorityScore(), 100, "priority"));
    }

    public DuplicateDecision compareReports(LocatedPhoto first, LocatedPhoto second) {
        DuplicateResponse response = postJson("/ai/check-duplicate",
                Map.of("report_a", first, "report_b", second), DuplicateResponse.class);
        log.info("Duplicate check: decision={}, similarity={}", response.decision(), response.similarity());
        return switch (String.valueOf(response.decision())) {
            case "duplicate_confirmed" -> DuplicateDecision.CONFIRMED;
            case "possible_duplicate_needs_review" -> DuplicateDecision.POSSIBLE;
            default -> DuplicateDecision.NOT_DUPLICATE;
        };
    }

    public RepairComparison compareRepair(Path beforePhoto, Path afterPhoto) {
        RepairResponse response = postJson("/ai/verify-resolution", Map.of(
                "before_image_path", beforePhoto.toString(),
                "after_image_path", afterPhoto.toString()), RepairResponse.class);
        try {
            RepairCheck decision = RepairCheck.valueOf(String.valueOf(response.decision()).toUpperCase(Locale.ROOT));
            return new RepairComparison(decision,
                    toDecimal(response.changeScore()), toDecimal(response.repairScore()));
        } catch (IllegalArgumentException exception) {
            throw HttpErrors.badGateway("The AI service returned an unknown repair decision");
        }
    }

    private static BigDecimal toDecimal(Double value) {
        return value == null ? null : BigDecimal.valueOf(value);
    }

    /** The website recognizes these messages to translate them. */
    private static String rejectionMessage(String reason) {
        return switch (String.valueOf(reason)) {
            case "other_problem" -> "This problem is not one we handle. "
                    + "We only accept garbage, water leaks and road damage.";
            case "no_problem" -> "There is no problem in this photo.";
            default -> "The problem in this photo is not clear. Take a closer and clearer photo.";
        };
    }

    private static IssueType toIssueType(String problemType) {
        return switch (problemType) {
            case "pothole" -> IssueType.ROAD_DAMAGE;
            case "puddle" -> IssueType.WATER_LEAKAGE;
            case "garbage" -> IssueType.GARBAGE_ACCUMULATION;
            default -> throw HttpErrors.unprocessable("The AI detected a problem type the app does not support yet.");
        };
    }

    private static double requireInRange(Double value, double max, String name) {
        if (value == null || !(value >= 0 && value <= max)) {
            throw HttpErrors.badGateway("The AI service returned an invalid " + name + " score");
        }
        return value;
    }

    private static MultiValueMap<String, Object> toMultipart(byte[] photo, String contentType,
                                                             double latitude, double longitude,
                                                             String placeNote) {
        HttpHeaders photoHeaders = new HttpHeaders();
        photoHeaders.setContentType(contentType == null
                ? MediaType.APPLICATION_OCTET_STREAM : MediaType.parseMediaType(contentType));
        photoHeaders.setContentDispositionFormData("file", "report-photo");

        MultiValueMap<String, Object> parts = new LinkedMultiValueMap<>();
        parts.add("file", new HttpEntity<>(new ByteArrayResource(photo), photoHeaders));
        parts.add("latitude", Double.toString(latitude));
        parts.add("longitude", Double.toString(longitude));
        parts.add("place_note", placeNote);
        return parts;
    }

    private <T> T postJson(String path, Object body, Class<T> responseType) {
        return post(path, MediaType.APPLICATION_JSON, body, responseType);
    }

    private <T> T post(String path, MediaType contentType, Object body, Class<T> responseType) {
        try {
            T response = restClient.post().uri(path).contentType(contentType).body(body)
                    .retrieve().body(responseType);
            if (response == null) {
                throw HttpErrors.badGateway("The AI service returned an empty response");
            }
            return response;
        } catch (RestClientResponseException exception) {
            log.warn("AI request {} returned HTTP {}", path, exception.getStatusCode().value());
            // The service refuses an uploaded photo with a 4xx status when the photo itself is the problem.
            if (contentType.equals(MediaType.MULTIPART_FORM_DATA) && exception.getStatusCode().is4xxClientError()) {
                throw HttpErrors.unprocessable("The AI service could not analyze this image");
            }
            throw HttpErrors.badGateway("The AI service could not complete the analysis");
        } catch (RestClientException exception) {
            log.warn("AI request {} failed: {}", path, exception.getMessage());
            throw HttpErrors.serviceUnavailable("The AI service is unavailable. Start the AI service and try again.");
        }
    }
}
