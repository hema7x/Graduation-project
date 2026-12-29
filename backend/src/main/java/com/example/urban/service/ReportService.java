package com.example.urban.service;

import com.example.urban.dto.PageResponse;
import com.example.urban.dto.ReportDto.AiAnalysisResponse;
import com.example.urban.dto.ReportDto.CreateReportRequest;
import com.example.urban.dto.ReportDto.ReportDetailsResponse;
import com.example.urban.dto.ReportDto.ReportSummaryResponse;
import com.example.urban.dto.ReportDto.SubmitReportResponse;
import com.example.urban.entity.CitizenConfirmation;
import com.example.urban.entity.Governorate;
import com.example.urban.entity.MaintenanceTeam;
import com.example.urban.entity.Report;
import com.example.urban.entity.ReportAssignment;
import com.example.urban.entity.ReportSupport;
import com.example.urban.entity.ResolutionSubmission;
import com.example.urban.entity.User;
import com.example.urban.enums.IssueType;
import com.example.urban.enums.NotificationType;
import com.example.urban.enums.ReportStatus;
import com.example.urban.enums.UserRole;
import com.example.urban.exception.HttpErrors;
import com.example.urban.mapper.ReportMapper;
import com.example.urban.repository.CitizenConfirmationRepository;
import com.example.urban.repository.GovernorateRepository;
import com.example.urban.repository.ReportAssignmentRepository;
import com.example.urban.repository.ReportRepository;
import com.example.urban.repository.ReportSupportRepository;
import com.example.urban.repository.ResolutionSubmissionRepository;
import com.example.urban.repository.StatusHistoryRepository;
import com.example.urban.util.SearchUtils;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Optional;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class ReportService {

    private static final long FIRST_CODE_NUMBER = 1000;

    private final ReportRepository reportRepository;
    private final UserLookupService userLookupService;
    private final ReportAssignmentRepository assignmentRepository;
    private final ResolutionSubmissionRepository resolutionRepository;
    private final CitizenConfirmationRepository confirmationRepository;
    private final GovernorateRepository governorateRepository;
    private final StatusHistoryRepository historyRepository;
    private final ReportSupportRepository supportRepository;
    private final ReportMapper reportMapper;
    private final StatusHistoryService statusHistoryService;
    private final NotificationService notificationService;

    @Transactional
    public SubmitReportResponse createReport(Long citizenId, CreateReportRequest request,
                                             String photoUrl, AiAnalysisResponse analysis) {
        User citizen = userLookupService.getCitizen(citizenId);
        Governorate governorate = governorateRepository.findById(request.governorateId())
                .orElseThrow(() -> HttpErrors.badRequest("The selected report governorate does not exist"));

        // The public code is built from the id, which exists only after the first save.
        Report report = reportRepository.saveAndFlush(reportMapper.toEntity(
                request, citizen, governorate, temporaryCode(), photoUrl, analysis));
        report.setCode("UA-" + (FIRST_CODE_NUMBER + report.getId()));

        statusHistoryService.changeStatus(report, ReportStatus.UNDER_REVIEW, citizen, "Report submitted");
        notificationService.notifyAdmins(report, NotificationType.NEW_REPORT,
                "New report " + report.getCode() + " is waiting for review.");
        return new SubmitReportResponse(false, false, report.getCode(), report.getStatus(),
                "Report submitted successfully.");
    }

    /** Counts the citizen as a supporter of the report their photo duplicates, once per citizen. */
    @Transactional
    public SubmitReportResponse supportReport(Long citizenId, AiAnalysisResponse analysis) {
        User citizen = userLookupService.getCitizen(citizenId);
        Report original = reportRepository.findById(analysis.duplicateOfReportId())
                .orElseThrow(() -> HttpErrors.notFound("Report not found"));
        String code = original.getCode();
        ReportStatus status = original.getStatus();
        if (hasReportedOrSupported(citizen, original)) {
            return new SubmitReportResponse(true, false, code, status, "You have already reported this problem.");
        }

        ReportSupport support = new ReportSupport();
        support.setReport(original);
        support.setCitizen(citizen);
        supportRepository.save(support);
        raisePriorityIfHigher(original, analysis);
        reportRepository.incrementSupporters(original.getId());
        return new SubmitReportResponse(true, true, code, status,
                "This report was added as support for an existing report.");
    }

    @Transactional(readOnly = true)
    public PageResponse<ReportSummaryResponse> searchCitizenReports(Long citizenId, ReportStatus status,
                                                                    IssueType issueType, String search,
                                                                    Pageable pageable) {
        return PageResponse.from(reportRepository
                .searchForCitizen(citizenId, status, issueType, SearchUtils.normalize(search), pageable)
                .map(reportMapper::toSummary));
    }

    @Transactional(readOnly = true)
    public ReportDetailsResponse getDetails(Long viewerId, String code) {
        User viewer = userLookupService.getActiveUser(viewerId);
        Report report = reportRepository.findByCode(code)
                .orElseThrow(() -> HttpErrors.notFound("Report not found"));
        Optional<ReportAssignment> assignment =
                assignmentRepository.findFirstByReport_IdOrderByIdDesc(report.getId());
        MaintenanceTeam team = assignment.map(ReportAssignment::getTeam).orElse(null);
        if (!canView(viewer, report, team)) {
            throw HttpErrors.forbidden("You are not allowed to view this report");
        }

        ResolutionSubmission submission = assignment
                .flatMap(current -> resolutionRepository.findFirstByAssignment_IdOrderByIdDesc(current.getId()))
                .orElse(null);
        CitizenConfirmation confirmation = submission == null ? null
                : confirmationRepository.findByResolutionSubmission_Id(submission.getId()).orElse(null);
        // The repair check is for the people who do or review the repair. The citizen judges the photos alone.
        boolean includeRepairCheck = viewer.getRole() != UserRole.CITIZEN;
        return reportMapper.toDetails(report, team, submission, confirmation,
                historyRepository.findByReport_IdOrderByChangedAtAscIdAsc(report.getId()), includeRepairCheck);
    }

    private boolean hasReportedOrSupported(User citizen, Report report) {
        return report.getCitizen().getId().equals(citizen.getId())
                || supportRepository.existsByReport_IdAndCitizen_Id(report.getId(), citizen.getId());
    }

    /** More people reporting the same problem can raise its priority until an admin has set it. */
    private void raisePriorityIfHigher(Report report, AiAnalysisResponse analysis) {
        if (report.getStatus() == ReportStatus.UNDER_REVIEW
                && analysis.priorityScore().compareTo(report.getPriorityScore()) > 0) {
            report.setPriorityScore(analysis.priorityScore());
            report.setPriority(analysis.priority());
        }
    }

    private boolean canView(User viewer, Report report, MaintenanceTeam assignedTeam) {
        return switch (viewer.getRole()) {
            case CITIZEN -> report.getCitizen().getId().equals(viewer.getId());
            case ADMIN, WORKER -> viewer.isInGovernorate(report.getGovernorate());
            case MAINTENANCE -> assignedTeam != null && viewer.isInTeam(assignedTeam);
        };
    }

    private static String temporaryCode() {
        return "TMP" + UUID.randomUUID().toString().replace("-", "").substring(0, 16);
    }
}
