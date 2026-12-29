package com.example.urban.service;

import com.example.urban.dto.MaintenanceDto.ResolveTaskRequest;
import com.example.urban.dto.ReportDto.ReportSummaryResponse;
import com.example.urban.entity.Report;
import com.example.urban.entity.ReportAssignment;
import com.example.urban.entity.ResolutionSubmission;
import com.example.urban.entity.User;
import com.example.urban.enums.NotificationType;
import com.example.urban.enums.ReportStatus;
import com.example.urban.enums.TaskTab;
import com.example.urban.exception.HttpErrors;
import com.example.urban.mapper.ReportMapper;
import com.example.urban.repository.ReportAssignmentRepository;
import com.example.urban.repository.ResolutionSubmissionRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;
import java.util.Set;

@Service
@RequiredArgsConstructor
public class MaintenanceService {

    private final UserLookupService userLookupService;
    private final ReportAssignmentRepository assignmentRepository;
    private final ResolutionSubmissionRepository resolutionRepository;
    private final FileStorageService fileStorageService;
    private final ReportMapper reportMapper;
    private final StatusHistoryService statusHistoryService;
    private final NotificationService notificationService;

    /** Tasks of the worker's team in one tab, or in every tab when {@code tab} is null. */
    @Transactional(readOnly = true)
    public List<ReportSummaryResponse> getTasks(Long workerId, TaskTab tab) {
        User worker = userLookupService.getMaintenanceWorker(workerId);
        if (worker.getTeam() == null) {
            return List.of();
        }
        Set<ReportStatus> statuses = tab == null ? TaskTab.allStatuses() : tab.statuses();
        return assignmentRepository.findCurrentByTeamId(worker.getTeam().getId()).stream()
                .map(ReportAssignment::getReport)
                .filter(report -> statuses.contains(report.getStatus()))
                .map(reportMapper::toSummary)
                .toList();
    }

    /** Starting a task that is already in progress changes nothing. */
    @Transactional
    public ReportSummaryResponse startTask(Long workerId, Long reportId) {
        User worker = userLookupService.getMaintenanceWorker(workerId);
        Report report = findTeamAssignment(worker, reportId).getReport();
        if (report.getStatus() == ReportStatus.ASSIGNED) {
            statusHistoryService.changeStatus(report, ReportStatus.IN_PROGRESS, worker, "Maintenance work started");
            notificationService.notifyCitizen(report, NotificationType.WORK_STARTED,
                    "Work started on report " + report.getCode() + ".");
            notificationService.notifyTeammates(worker, report, NotificationType.WORK_STARTED,
                    worker.getFullName() + " started work on report " + report.getCode() + ".");
        } else if (report.getStatus() != ReportStatus.IN_PROGRESS) {
            throw HttpErrors.conflict("This task cannot be started in its current state");
        }
        return reportMapper.toSummary(report);
    }

    /** The citizen's photo of a task the worker's team is repairing now. */
    @Transactional(readOnly = true)
    public String getBeforePhotoUrl(Long workerId, Long reportId) {
        User worker = userLookupService.getMaintenanceWorker(workerId);
        Report report = findTeamAssignment(worker, reportId).getReport();
        requireInProgress(report);
        return report.getPhotoUrl();
    }

    @Transactional
    public ReportSummaryResponse submitResult(Long workerId, Long reportId, ResolveTaskRequest request,
                                              MultipartFile photo) {
        User worker = userLookupService.getMaintenanceWorker(workerId);
        ReportAssignment assignment = findTeamAssignment(worker, reportId);
        Report report = assignment.getReport();
        requireInProgress(report);
        if (request.note() == null || request.note().isBlank()) {
            throw HttpErrors.badRequest("A note about the work is required");
        }
        if (request.fixed()) {
            submitRepair(worker, assignment, request.note(), photo);
        } else {
            returnTaskToAdmin(worker, report, request.note());
        }
        return reportMapper.toSummary(report);
    }

    private void requireInProgress(Report report) {
        if (report.getStatus() == ReportStatus.ASSIGNED) {
            throw HttpErrors.conflict("Accept the task before submitting the repair result");
        }
        if (report.getStatus() != ReportStatus.IN_PROGRESS) {
            throw HttpErrors.conflict("This task was already finished by the team");
        }
    }

    private void submitRepair(User worker, ReportAssignment assignment, String note, MultipartFile photo) {
        String photoUrl = fileStorageService.store(photo);
        try {
            ResolutionSubmission submission = new ResolutionSubmission();
            submission.setAssignment(assignment);
            submission.setSubmittedBy(worker);
            submission.setAfterPhotoUrl(photoUrl);
            submission.setNote(note);
            resolutionRepository.save(submission);

            Report report = assignment.getReport();
            statusHistoryService.changeStatus(report, ReportStatus.PENDING_VERIFICATION, worker, note);
            notificationService.notifyAdmins(report, NotificationType.REPAIR_READY_FOR_VERIFICATION,
                    "Report " + report.getCode() + " is ready for verification.");
            notificationService.notifyTeammates(worker, report, NotificationType.REPAIR_READY_FOR_VERIFICATION,
                    worker.getFullName() + " finished report " + report.getCode() + ". It is waiting for the admin to check it.");
        } catch (RuntimeException exception) {
            fileStorageService.delete(photoUrl);
            throw exception;
        }
    }

    private void returnTaskToAdmin(User worker, Report report, String reason) {
        statusHistoryService.changeStatus(report, ReportStatus.RETURNED_TO_ADMIN, worker, reason);
        notificationService.notifyAdmins(report, NotificationType.TASK_RETURNED,
                "Team returned " + report.getCode() + " to admin.");
        notificationService.notifyTeammates(worker, report, NotificationType.TASK_RETURNED,
                worker.getFullName() + " returned report " + report.getCode() + " to the admin.");
    }

    private ReportAssignment findTeamAssignment(User worker, Long reportId) {
        ReportAssignment assignment = assignmentRepository.findFirstByReport_IdOrderByIdDesc(reportId)
                .orElseThrow(() -> HttpErrors.notFound("Task assignment not found"));
        if (!worker.isInTeam(assignment.getTeam())) {
            throw HttpErrors.forbidden("This task is not assigned to your team");
        }
        return assignment;
    }
}
