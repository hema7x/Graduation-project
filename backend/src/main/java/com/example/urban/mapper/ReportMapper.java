package com.example.urban.mapper;

import com.example.urban.dto.ReportDto.*;
import com.example.urban.entity.*;
import com.example.urban.enums.IssueType;
import com.example.urban.enums.ReportStatus;
import lombok.RequiredArgsConstructor;
import com.example.urban.repository.ResolvedReportProjection;
import org.springframework.stereotype.Component;

import java.time.LocalDateTime;
import java.time.Duration;
import java.util.Comparator;
import java.util.List;

@Component
@RequiredArgsConstructor
public class ReportMapper {

    private final GovernorateMapper governorateMapper;
    private final TeamMapper teamMapper;

    public Report toEntity(CreateReportRequest request, User citizen, Governorate governorate,
                           String code, String photoUrl, AiAnalysisResponse analysis) {
        Report report = new Report();
        report.setCode(code);
        report.setCitizen(citizen);
        report.setGovernorate(governorate);
        report.setIssueType(analysis.issueType());
        report.setDistrict(request.district());
        report.setStreetOrLandmark(request.streetOrLandmark());
        report.setLatitude(request.latitude());
        report.setLongitude(request.longitude());
        report.setTitle(request.title());
        report.setDescription(request.description());
        report.setPhotoUrl(photoUrl);
        report.setPriority(analysis.priority());
        report.setPriorityScore(analysis.priorityScore());
        report.setAiDetectedClass(analysis.detectedClass());
        report.setAiConfidence(analysis.confidence());
        report.setAiSeverityScore(analysis.severityScore());
        report.setAiVerdict(analysis.verdict());
        return report;
    }

    public ReportSummaryResponse toSummary(Report report) {
        return new ReportSummaryResponse(
                report.getId(), report.getCode(), report.getIssueType(),
                report.getStreetOrLandmark(), report.getDistrict(), report.getStatus(),
                report.getPriority(), report.getPriorityScore(), report.getAiVerdict(),
                report.getSupporters(), report.getCitizen().getFullName(),
                report.getPhotoUrl(), report.getCreatedAt(), report.getLatitude(), report.getLongitude());
    }

    public HotspotPointResponse toHotspotPoint(Report report) {
        return new HotspotPointResponse(
                report.getId(), report.getCode(), report.getIssueType(), report.getStatus(),
                report.getPriority(), report.getStreetOrLandmark(), report.getLatitude(), report.getLongitude());
    }

    private AiAssessmentResponse toAssessment(Report report) {
        return new AiAssessmentResponse(
                report.getAiDetectedClass(), report.getIssueType(),
                report.getAiConfidence(), report.getAiSeverityScore(), report.getAiVerdict());
    }

    private TimelineEntryResponse toTimelineEntry(StatusHistory entry) {
        return new TimelineEntryResponse(
                entry.getNewStatus(), entry.getNote(),
                entry.getChangedBy() == null ? null : entry.getChangedBy().getFullName(),
                entry.getChangedAt());
    }

    private ResolutionResponse toResolution(ResolutionSubmission submission, boolean includeRepairCheck) {
        if (submission == null) {
            return null;
        }
        return new ResolutionResponse(
                submission.getAfterPhotoUrl(), submission.getNote(),
                includeRepairCheck ? submission.getAiChangeScore() : null,
                includeRepairCheck ? submission.getAiRepairScore() : null,
                includeRepairCheck ? submission.getAiDecision() : null,
                submission.getSubmittedBy().getFullName(), submission.getSubmittedAt());
    }

    public ConfirmationResponse toConfirmation(CitizenConfirmation confirmation) {
        if (confirmation == null) {
            return null;
        }
        return new ConfirmationResponse(
                confirmation.isConfirmed(), confirmation.getStars(),
                confirmation.getComment(), confirmation.getConfirmedAt());
    }

    public ResolvedReportResponse toResolved(ResolvedReportProjection resolved) {
        return new ResolvedReportResponse(
                resolved.getCode(), IssueType.valueOf(resolved.getIssueType()), resolved.getStreetOrLandmark(),
                resolved.getTeamName(), resolved.getResolvedAt(), resolved.getStars());
    }

    public ReportDetailsResponse toDetails(Report report, MaintenanceTeam team,
                                           ResolutionSubmission submission,
                                           CitizenConfirmation confirmation,
                                           List<StatusHistory> history, boolean includeRepairCheck) {
        return new ReportDetailsResponse(
                report.getId(), report.getCode(), report.getIssueType(), report.getStatus(),
                report.getPriority(), report.getPriorityScore(), report.getSupporters(),
                report.getCitizen().getFullName(),
                governorateMapper.toResponse(report.getGovernorate()),
                report.getDistrict(), report.getStreetOrLandmark(),
                report.getLatitude(), report.getLongitude(),
                report.getTitle(), report.getDescription(), report.getPhotoUrl(),
                report.getCreatedAt(), durationInMinutes(report, history), toAssessment(report),
                teamMapper.toSummary(team),
                toResolution(submission, includeRepairCheck), toConfirmation(confirmation),
                history.stream().map(this::toTimelineEntry).toList());
    }

    /** From submission until the report was resolved, or until now while it is still open. */
    private long durationInMinutes(Report report, List<StatusHistory> history) {
        LocalDateTime end = LocalDateTime.now();
        if (report.getStatus() == ReportStatus.RESOLVED) {
            end = history.stream()
                    .filter(entry -> entry.getNewStatus() == ReportStatus.RESOLVED)
                    .map(StatusHistory::getChangedAt)
                    .max(Comparator.naturalOrder())
                    .orElse(end);
        }
        return Math.max(0, Duration.between(report.getCreatedAt(), end).toMinutes());
    }
}
