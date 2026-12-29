package com.example.urban.dto;

import com.example.urban.enums.AiVerdict;
import com.example.urban.enums.IssueType;
import com.example.urban.enums.Priority;
import com.example.urban.enums.RepairCheck;
import com.example.urban.enums.ReportStatus;
import com.example.urban.dto.UserDto.TeamSummaryResponse;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

public final class ReportDto {

    private ReportDto() {
    }

    public record CreateReportRequest(
            @NotNull IssueType issueType,
            @NotBlank @Size(max = 36) String analysisId,
            @NotNull @DecimalMin("-90") @DecimalMax("90") Double latitude,
            @NotNull @DecimalMin("-180") @DecimalMax("180") Double longitude,
            @NotNull Integer governorateId,
            @NotBlank @Size(max = 100) String district,
            @NotBlank @Size(max = 255) String streetOrLandmark,
            @Size(max = 150) String title,
            @Size(max = 500) String description
    ) {
    }

    public record SubmitReportResponse(boolean duplicate, boolean supportAdded, String code,
                                       ReportStatus status, String message) {
    }

    public record ReportSummaryResponse(
            Long id,
            String code,
            IssueType issueType,
            String streetOrLandmark,
            String district,
            ReportStatus status,
            Priority priority,
            BigDecimal priorityScore,
            AiVerdict aiVerdict,
            Integer supporters,
            String citizenName,
            String photoUrl,
            LocalDateTime createdAt,
            Double latitude,
            Double longitude
    ) {
    }

    public record HotspotPointResponse(
            Long id,
            String code,
            IssueType issueType,
            ReportStatus status,
            Priority priority,
            String streetOrLandmark,
            Double latitude,
            Double longitude
    ) {
    }

    public record AiAnalysisResponse(
            boolean duplicate,
            Long duplicateOfReportId,
            boolean possibleDuplicate,
            String detectedClass,
            IssueType issueType,
            BigDecimal confidence,
            Integer severityScore,
            AiVerdict verdict,
            Priority priority,
            BigDecimal priorityScore,
            String analysisId
    ) {
    }

    public record ReportDetailsResponse(
            Long id,
            String code,
            IssueType issueType,
            ReportStatus status,
            Priority priority,
            BigDecimal priorityScore,
            Integer supporters,
            String citizenName,
            GovernorateResponse governorate,
            String district,
            String streetOrLandmark,
            Double latitude,
            Double longitude,
            String title,
            String description,
            String photoUrl,
            LocalDateTime createdAt,
            Long durationMinutes,
            AiAssessmentResponse aiAssessment,
            TeamSummaryResponse team,
            ResolutionResponse resolution,
            ConfirmationResponse confirmation,
            List<TimelineEntryResponse> timeline
    ) {
    }

    public record AiAssessmentResponse(
            String detectedClass,
            IssueType mappedCategory,
            BigDecimal confidence,
            Integer severityScore,
            AiVerdict verdict
    ) {
    }

    public record TimelineEntryResponse(
            ReportStatus status,
            String note,
            String changedByName,
            LocalDateTime changedAt
    ) {
    }

    public record ResolutionResponse(
            String afterPhotoUrl,
            String note,
            BigDecimal aiChangeScore,
            BigDecimal aiRepairScore,
            RepairCheck aiDecision,
            String submittedByName,
            LocalDateTime submittedAt
    ) {
    }

    public record ConfirmationResponse(
            boolean confirmed,
            Integer stars,
            String comment,
            LocalDateTime confirmedAt
    ) {
    }

    public record ResolvedReportResponse(
            String code,
            IssueType issueType,
            String streetOrLandmark,
            String teamName,
            LocalDateTime resolvedAt,
            Integer stars
    ) {
    }

}
