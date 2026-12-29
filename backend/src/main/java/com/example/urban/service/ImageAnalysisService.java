package com.example.urban.service;

import com.example.urban.dto.ReportDto.AiAnalysisResponse;
import com.example.urban.enums.AiVerdict;
import com.example.urban.enums.Priority;
import com.example.urban.exception.HttpErrors;
import com.example.urban.repository.ReportRepository;
import com.example.urban.service.AiClient.Detection;
import com.example.urban.service.DuplicateCheckService.DuplicateMatch;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.math.BigDecimal;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDateTime;
import java.util.HexFormat;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Analyzes a citizen's photo and remembers the result until the report is submitted,
 * so the browser cannot change what the AI decided.
 * Not transactional: the AI calls are slow and must not hold a database connection.
 */
@Service
@RequiredArgsConstructor
public class ImageAnalysisService {

    private static final Duration ANALYSIS_LIFETIME = Duration.ofMinutes(15);
    private static final int SIMILAR_REPORTS_RADIUS_METERS = 50;
    private static final int SIMILAR_REPORTS_DAYS = 7;
    private static final int HOTSPOT_RADIUS_METERS = 100;

    private final AiClient aiClient;
    private final FileStorageService fileStorageService;
    private final DuplicateCheckService duplicateCheckService;
    private final ReportRepository reportRepository;

    private final Map<String, SavedAnalysis> savedAnalyses = new ConcurrentHashMap<>();

    private record SavedAnalysis(Long citizenId, String photoHash, double latitude, double longitude,
                                 AiAnalysisResponse result, Instant createdAt) {

        private boolean isExpired() {
            return createdAt.isBefore(Instant.now().minus(ANALYSIS_LIFETIME));
        }

        private boolean isFor(Long citizenId, String photoHash, double latitude, double longitude) {
            return this.citizenId.equals(citizenId) && this.photoHash.equals(photoHash)
                    && this.latitude == latitude && this.longitude == longitude;
        }
    }

    public AiAnalysisResponse analyze(Long citizenId, MultipartFile photo, double latitude, double longitude,
                                      String placeNote) {
        fileStorageService.ensureValid(photo);
        byte[] photoBytes = readBytes(photo);
        Detection detection = aiClient.detectProblem(
                photoBytes, photo.getContentType(), latitude, longitude, placeNote);
        BigDecimal priorityScore = scorePriority(detection, latitude, longitude);
        DuplicateMatch duplicate = duplicateCheckService.findDuplicate(photo, latitude, longitude, detection);

        AiAnalysisResponse result = new AiAnalysisResponse(
                duplicate.isConfirmed(), duplicate.originalReportId(), duplicate.possible(),
                detection.problemType(), detection.issueType(), detection.confidence(), detection.severityScore(),
                AiVerdict.NOT_VERIFIED, Priority.fromScore(priorityScore.doubleValue()), priorityScore,
                UUID.randomUUID().toString());
        savedAnalyses.values().removeIf(SavedAnalysis::isExpired);
        savedAnalyses.put(result.analysisId(), new SavedAnalysis(
                citizenId, hash(photoBytes), latitude, longitude, result, Instant.now()));
        return result;
    }

    /** Returns a saved analysis once, and only for the same citizen, photo and location. */
    public AiAnalysisResponse consume(Long citizenId, String analysisId, MultipartFile photo,
                                      double latitude, double longitude) {
        SavedAnalysis saved = savedAnalyses.get(analysisId);
        if (saved == null || saved.isExpired()) {
            throw HttpErrors.conflict("The AI analysis expired. Analyze the photo again before submitting.");
        }
        if (!saved.isFor(citizenId, hash(readBytes(photo)), latitude, longitude)) {
            throw HttpErrors.conflict(
                    "The photo or location changed after AI analysis. Analyze it again before submitting.");
        }
        if (!savedAnalyses.remove(analysisId, saved)) {
            throw HttpErrors.conflict("This AI analysis has already been used.");
        }
        return saved.result();
    }

    private BigDecimal scorePriority(Detection detection, double latitude, double longitude) {
        long similarReports = reportRepository.countNearbySupportersSince(detection.issueType().name(),
                LocalDateTime.now().minusDays(SIMILAR_REPORTS_DAYS), longitude, latitude,
                SIMILAR_REPORTS_RADIUS_METERS);
        long hotspotReports = reportRepository.countNearby(longitude, latitude, HOTSPOT_RADIUS_METERS);
        return aiClient.scorePriority(detection, similarReports, hotspotReports);
    }

    private static byte[] readBytes(MultipartFile photo) {
        try {
            return photo.getBytes();
        } catch (IOException exception) {
            throw HttpErrors.badRequest("Could not read the uploaded image");
        }
    }

    private static String hash(byte[] bytes) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes));
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 is unavailable", exception);
        }
    }
}
