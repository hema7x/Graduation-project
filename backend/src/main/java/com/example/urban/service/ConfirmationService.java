package com.example.urban.service;

import com.example.urban.dto.ReportDto.ConfirmationResponse;
import com.example.urban.dto.UserDto.ConfirmResolutionRequest;
import com.example.urban.entity.CitizenConfirmation;
import com.example.urban.entity.MaintenanceTeam;
import com.example.urban.entity.Report;
import com.example.urban.entity.ResolutionSubmission;
import com.example.urban.entity.User;
import com.example.urban.enums.NotificationType;
import com.example.urban.enums.ReportStatus;
import com.example.urban.exception.HttpErrors;
import com.example.urban.mapper.ReportMapper;
import com.example.urban.repository.CitizenConfirmationRepository;
import com.example.urban.repository.ResolutionSubmissionRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class ConfirmationService {

    private final CitizenConfirmationRepository confirmationRepository;
    private final ResolutionSubmissionRepository resolutionRepository;
    private final UserLookupService userLookupService;
    private final StatusHistoryService statusHistoryService;
    private final NotificationService notificationService;
    private final ReportMapper reportMapper;

    @Transactional
    public ConfirmationResponse confirmRepair(Long citizenId, Long reportId, ConfirmResolutionRequest request) {
        User citizen = userLookupService.getCitizen(citizenId);
        ResolutionSubmission submission = resolutionRepository
                .findFirstByAssignment_Report_IdOrderByIdDesc(reportId)
                .orElseThrow(() -> HttpErrors.notFound("No repair submission found for this report"));
        Report report = submission.getAssignment().getReport();
        ensureCanConfirm(citizen, report, submission);
        if (request.confirmed() && request.stars() == null) {
            throw HttpErrors.badRequest("A star rating is required for confirmation");
        }

        CitizenConfirmation confirmation = saveConfirmation(submission, request);
        MaintenanceTeam team = submission.getAssignment().getTeam();
        if (request.confirmed()) {
            resolveReport(citizen, report, team, confirmation);
        } else {
            returnReportToAdmin(citizen, report, team, request.comment());
        }
        return reportMapper.toConfirmation(confirmation);
    }

    private void ensureCanConfirm(User citizen, Report report, ResolutionSubmission submission) {
        if (!report.getCitizen().getId().equals(citizen.getId())) {
            throw HttpErrors.forbidden("This resolution belongs to another citizen");
        }
        if (report.getStatus() != ReportStatus.AWAITING_CONFIRMATION) {
            throw HttpErrors.conflict("This report is not awaiting confirmation");
        }
        if (confirmationRepository.existsByResolutionSubmission_Id(submission.getId())) {
            throw HttpErrors.conflict("This repair has already been confirmed");
        }
    }

    private CitizenConfirmation saveConfirmation(ResolutionSubmission submission, ConfirmResolutionRequest request) {
        CitizenConfirmation confirmation = new CitizenConfirmation();
        confirmation.setResolutionSubmission(submission);
        confirmation.setConfirmed(request.confirmed());
        confirmation.setStars(request.confirmed() ? request.stars() : null);
        confirmation.setComment(request.comment());
        // Flushed so the database fills in the confirmation time that is returned to the citizen.
        return confirmationRepository.saveAndFlush(confirmation);
    }

    private void resolveReport(User citizen, Report report, MaintenanceTeam team, CitizenConfirmation confirmation) {
        statusHistoryService.changeStatus(report, ReportStatus.RESOLVED, citizen, confirmation.getComment());
        notificationService.notifyTeam(team, report, NotificationType.REPAIR_CONFIRMED,
                "The citizen confirmed report " + report.getCode() + " and rated your team "
                        + confirmation.getStars() + "/5.");
    }

    private void returnReportToAdmin(User citizen, Report report, MaintenanceTeam team, String comment) {
        statusHistoryService.changeStatus(report, ReportStatus.RETURNED_TO_ADMIN, citizen, comment);
        notificationService.notifyAdmins(report, NotificationType.REPAIR_NOT_CONFIRMED,
                "The citizen did not confirm report " + report.getCode() + "; it was returned for admin review.");
        notificationService.notifyTeam(team, report, NotificationType.REPAIR_NOT_CONFIRMED,
                "The citizen did not confirm report " + report.getCode() + ". Please review the repair.");
    }
}
