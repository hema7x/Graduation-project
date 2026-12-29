package com.example.urban.service;

import com.example.urban.dto.MaintenanceDto.ResolveTaskRequest;
import com.example.urban.entity.MaintenanceTeam;
import com.example.urban.entity.Report;
import com.example.urban.entity.ReportAssignment;
import com.example.urban.entity.StatusHistory;
import com.example.urban.entity.User;
import com.example.urban.enums.NotificationType;
import com.example.urban.enums.ReportStatus;
import com.example.urban.mapper.ReportMapper;
import com.example.urban.repository.ReportAssignmentRepository;
import com.example.urban.repository.StatusHistoryRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.web.server.ResponseStatusException;

import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class MaintenanceReturnTests {

    private final UserLookupService users = mock(UserLookupService.class);
    private final ReportAssignmentRepository assignments = mock(ReportAssignmentRepository.class);
    private final StatusHistoryRepository history = mock(StatusHistoryRepository.class);
    private final NotificationService notifications = mock(NotificationService.class);
    private final MaintenanceService service = new MaintenanceService(users, assignments, null, null,
            mock(ReportMapper.class), new StatusHistoryService(history), notifications);
    private final Report report = new Report();
    private final User worker = new User();

    @BeforeEach
    void setUp() {
        MaintenanceTeam team = new MaintenanceTeam();
        team.setId(2L);
        worker.setTeam(team);
        report.setStatus(ReportStatus.IN_PROGRESS);
        ReportAssignment assignment = new ReportAssignment();
        assignment.setTeam(team);
        assignment.setReport(report);
        when(users.getMaintenanceWorker(7L)).thenReturn(worker);
        when(assignments.findFirstByReport_IdOrderByIdDesc(1L)).thenReturn(Optional.of(assignment));
    }

    @Test
    void unfixedTaskGoesBackToAdminWithTheReason() {
        service.submitResult(7L, 1L, new ResolveTaskRequest(false, "Needs a crane"), null);
        assertEquals(ReportStatus.RETURNED_TO_ADMIN, report.getStatus());
        ArgumentCaptor<StatusHistory> entry = ArgumentCaptor.forClass(StatusHistory.class);
        verify(history).save(entry.capture());
        assertEquals(ReportStatus.RETURNED_TO_ADMIN, entry.getValue().getNewStatus());
        assertEquals("Needs a crane", entry.getValue().getNote());
        assertSame(worker, entry.getValue().getChangedBy());
        verify(notifications).notifyAdmins(eq(report), eq(NotificationType.TASK_RETURNED), any());
        verify(notifications).notifyTeammates(eq(worker), eq(report), eq(NotificationType.TASK_RETURNED), any());
    }

    @Test
    void aTaskATeammateFinishedCannotBeSubmittedAgain() {
        report.setStatus(ReportStatus.PENDING_VERIFICATION);
        ResponseStatusException error = assertThrows(ResponseStatusException.class,
                () -> service.submitResult(7L, 1L, new ResolveTaskRequest(true, "Done"), null));
        assertEquals("This task was already finished by the team", error.getReason());
    }

    @Test
    void aReasonIsRequired() {
        assertThrows(ResponseStatusException.class,
                () -> service.submitResult(7L, 1L, new ResolveTaskRequest(false, " "), null));
        assertEquals(ReportStatus.IN_PROGRESS, report.getStatus());
    }
}
