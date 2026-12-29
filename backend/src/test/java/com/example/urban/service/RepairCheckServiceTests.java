package com.example.urban.service;

import com.example.urban.entity.Report;
import com.example.urban.entity.ReportAssignment;
import com.example.urban.entity.ResolutionSubmission;
import com.example.urban.enums.RepairCheck;
import com.example.urban.repository.ResolutionSubmissionRepository;
import com.example.urban.service.AiClient.RepairComparison;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.web.server.ResponseStatusException;

import java.math.BigDecimal;
import java.nio.file.Path;
import java.util.Optional;
import java.util.function.Function;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class RepairCheckServiceTests {

    private final ResolutionSubmissionRepository submissions = mock(ResolutionSubmissionRepository.class);
    private final FileStorageService storage = mock(FileStorageService.class);
    private final AiClient ai = mock(AiClient.class);
    private final RepairCheckService service = new RepairCheckService(submissions, storage, ai);

    @BeforeEach
    void setUp() {
        Report report = new Report();
        report.setPhotoUrl("/uploads/before.jpg");
        ReportAssignment assignment = new ReportAssignment();
        assignment.setReport(report);
        ResolutionSubmission submission = new ResolutionSubmission();
        submission.setId(3L);
        submission.setAssignment(assignment);
        submission.setAfterPhotoUrl("/uploads/after.jpg");
        when(submissions.findFirstByAssignment_Report_IdOrderByIdDesc(1L)).thenReturn(Optional.of(submission));
        when(storage.findStoredFile("/uploads/before.jpg")).thenReturn(Optional.of(Path.of("before.jpg")));
        when(storage.findStoredFile("/uploads/after.jpg")).thenReturn(Optional.of(Path.of("after.jpg")));
    }

    @Test
    void savesTheOpinionForTheSubmittedRepair() {
        when(ai.compareRepair(Path.of("before.jpg"), Path.of("after.jpg")))
                .thenReturn(new RepairComparison(RepairCheck.LOOKS_FIXED, BigDecimal.TEN, BigDecimal.ONE));
        service.checkLatestRepair(1L);
        verify(submissions).saveRepairCheck(3L, RepairCheck.LOOKS_FIXED, BigDecimal.TEN, BigDecimal.ONE);
    }

    @Test
    void checksAPhotoBeforeSubmitWithoutSavingAnything() {
        MockMultipartFile photo = new MockMultipartFile("photo", new byte[]{1});
        when(storage.withTemporaryFile(eq(photo), any())).thenAnswer(call ->
                call.<Function<Path, RepairComparison>>getArgument(1).apply(Path.of("after.jpg")));
        when(ai.compareRepair(Path.of("before.jpg"), Path.of("after.jpg")))
                .thenReturn(new RepairComparison(RepairCheck.PROBLEM_STILL_VISIBLE, BigDecimal.TEN, BigDecimal.ONE));
        assertEquals(RepairCheck.PROBLEM_STILL_VISIBLE,
                service.checkBeforeSubmit("/uploads/before.jpg", photo).aiDecision());
        verify(storage, never()).store(any());
        verify(submissions, never()).saveRepairCheck(any(), any(), any(), any());
    }

    @Test
    void anUnavailableAiServiceDoesNotFailTheRepair() {
        when(ai.compareRepair(any(), any())).thenThrow(new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE));
        assertDoesNotThrow(() -> service.checkLatestRepair(1L));
        verify(submissions, never()).saveRepairCheck(any(), any(), any(), any());
    }
}
