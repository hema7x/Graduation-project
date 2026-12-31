package com.example.urban.service;

import com.example.urban.dto.AdminDto.ReportFilterRequest;
import com.example.urban.dto.AdminDto.ReviewReportRequest;
import com.example.urban.dto.AdminDto.VerifyRepairRequest;
import com.example.urban.dto.PageResponse;
import com.example.urban.dto.ReportDto.HotspotPointResponse;
import com.example.urban.dto.ReportDto.ReportSummaryResponse;
import com.example.urban.dto.ReportDto.ResolvedReportResponse;
import com.example.urban.entity.MaintenanceTeam;
import com.example.urban.entity.Report;
import com.example.urban.entity.ReportAssignment;
import com.example.urban.entity.User;
import com.example.urban.enums.NotificationType;
import com.example.urban.enums.ReportStatus;
import com.example.urban.enums.UserRole;
import com.example.urban.exception.HttpErrors;
import com.example.urban.mapper.ReportMapper;
import com.example.urban.repository.MaintenanceTeamRepository;
import com.example.urban.repository.ReportAssignmentRepository;
import com.example.urban.repository.ReportRepository;
import com.example.urban.util.SearchUtils;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

/** What admins and workers do with the reports of their governorate. */
@Service
@RequiredArgsConstructor
public class AdminReportService {

    private final ReportRepository reportRepository;
    private final UserLookupService userLookupService;
    private final MaintenanceTeamRepository teamRepository;
    private final ReportAssignmentRepository assignmentRepository;
    private final ReportMapper reportMapper;
    private final StatusHistoryService statusHistoryService;
    private final NotificationService notificationService;

    @Transactional(readOnly = true)
    public PageResponse<ReportSummaryResponse> searchReports(Long adminId, ReportFilterRequest filters,
                                                             Pageable pageable) {
        User admin = userLookupService.getReportManager(adminId);
        return PageResponse.from(reportRepository.searchForAdmin(
                        admin.getGovernorate().getId(), filters.status(), filters.priority(), filters.aiVerdict(),
                        filters.issueType(), SearchUtils.normalize(filters.search()), pageable)
                .map(reportMapper::toSummary));
    }

    @Transactional(readOnly = true)
    public PageResponse<ResolvedReportResponse> getResolvedReports(Long adminId, Pageable pageable) {
        User admin = userLookupService.getReportManager(adminId);
        return PageResponse.from(reportRepository
                .findResolvedByGovernorateId(admin.getGovernorate().getId(), pageable)
                .map(reportMapper::toResolved));
    }

    /** The map covers every governorate, unlike the report lists. */
    @Transactional(readOnly = true)
    public List<HotspotPointResponse> getHotspotPoints() {
        return reportRepository.findAllByOrderByCreatedAtDescIdDesc()
                .stream().map(reportMapper::toHotspotPoint).toList();
    }

    @Transactional
    public ReportSummaryResponse reviewReport(Long adminId, Long reportId, ReviewReportRequest request) {
        User admin = userLookupService.getReportManager(adminId);
        Report report = findManagedReport(admin, reportId);
        if (!report.getStatus().isAwaitingReview()) {
            throw HttpErrors.conflict("Report is not awaiting admin review");
        }
        if (request.valid()) {
            assignReport(admin, report, request);
        } else {
            rejectReport(admin, report, request.note());
        }
        return reportMapper.toSummary(report);
    }

    @Transactional
    public ReportSummaryResponse verifyRepair(Long adminId, Long reportId, VerifyRepairRequest request) {
        User admin = userLookupService.getReportManager(adminId);
        Report report = findManagedReport(admin, reportId);
        if (report.getStatus() != ReportStatus.PENDING_VERIFICATION) {
            throw HttpErrors.conflict("Report is not awaiting repair verification");
        }
        if (request.approved()) {
            statusHistoryService.changeStatus(report, ReportStatus.AWAITING_CONFIRMATION, admin, request.note());
            notificationService.notifyCitizen(report, NotificationType.REPAIR_AWAITING_CONFIRMATION,
                    "Report " + report.getCode() + " is fixed. Please confirm.");
            notificationService.notifyTeam(findCurrentTeam(report), report,
                    NotificationType.REPAIR_AWAITING_CONFIRMATION,
                    "The admin approved the repair of report " + report.getCode() + ".");
        } else {
            returnRepairToTeam(admin, report, request.note());
        }
        return reportMapper.toSummary(report);
    }

    private void assignReport(User admin, Report report, ReviewReportRequest request) {
        if (request.priority() == null || request.teamId() == null) {
            throw HttpErrors.badRequest("Priority and maintenance team are required for a valid report");
        }
        MaintenanceTeam team = teamRepository.findById(request.teamId())
                .orElseThrow(() -> HttpErrors.notFound("Maintenance team not found"));
        if (!admin.isInGovernorate(team.getGovernorate())) {
            throw HttpErrors.badRequest("The selected team must belong to the report's governorate");
        }
        if (team.getMemberRole() != UserRole.MAINTENANCE) {
            throw HttpErrors.badRequest("Only a maintenance team can repair a report");
        }

        ReportAssignment assignment = new ReportAssignment();
        assignment.setReport(report);
        assignment.setTeam(team);
        assignment.setAssignedBy(admin);
        assignmentRepository.save(assignment);

        report.setPriority(request.priority());
        statusHistoryService.changeStatus(report, ReportStatus.ASSIGNED, admin, request.note());
        notificationService.notifyCitizen(report, NotificationType.REPORT_ASSIGNED,
                "Your report " + report.getCode() + " was assigned to a team.");
        notificationService.notifyTeam(team, report, NotificationType.REPORT_ASSIGNED,
                "Report " + report.getCode() + " was assigned to your team.");
    }

    private void rejectReport(User admin, Report report, String note) {
        statusHistoryService.changeStatus(report, ReportStatus.REJECTED, admin, note);
        notificationService.notifyCitizen(report, NotificationType.REPORT_REJECTED,
                "Your report " + report.getCode() + " was rejected.");
    }

    private void returnRepairToTeam(User admin, Report report, String note) {
        statusHistoryService.changeStatus(report, ReportStatus.IN_PROGRESS, admin, note);
        notificationService.notifyTeam(findCurrentTeam(report), report, NotificationType.REPAIR_RETURNED,
                "The admin returned report " + report.getCode() + " to your team.");
    }

    private MaintenanceTeam findCurrentTeam(Report report) {
        return assignmentRepository.findFirstByReport_IdOrderByIdDesc(report.getId())
                .map(ReportAssignment::getTeam)
                .orElseThrow(() -> HttpErrors.conflict("Report has no maintenance assignment"));
    }

    private Report findManagedReport(User admin, Long reportId) {
        Report report = reportRepository.findById(reportId)
                .orElseThrow(() -> HttpErrors.notFound("Report not found"));
        if (!admin.isInGovernorate(report.getGovernorate())) {
            throw HttpErrors.forbidden("Admin can only manage reports in their governorate");
        }
        return report;
    }
}
