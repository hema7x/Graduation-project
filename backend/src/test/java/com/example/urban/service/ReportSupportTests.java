package com.example.urban.service;

import com.example.urban.dto.ReportDto.AiAnalysisResponse;
import com.example.urban.entity.Report;
import com.example.urban.entity.User;
import com.example.urban.enums.AiVerdict;
import com.example.urban.enums.IssueType;
import com.example.urban.enums.Priority;
import com.example.urban.repository.ReportRepository;
import com.example.urban.repository.ReportSupportRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.math.BigDecimal;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class ReportSupportTests {

    private final ReportRepository reports = mock(ReportRepository.class);
    private final ReportSupportRepository supports = mock(ReportSupportRepository.class);
    private final UserLookupService users = mock(UserLookupService.class);
    private final ReportService service = new ReportService(
            reports, users, null, null, null, null, null, supports, null, null, null);
    private final Report original = new Report();

    @BeforeEach
    void setUp() {
        original.setId(1L);
        original.setCode("UA-1001");
        original.setCitizen(user(10L));
        original.setPriority(Priority.LOW);
        original.setPriorityScore(BigDecimal.valueOf(20));
        when(reports.findById(1L)).thenReturn(Optional.of(original));
    }

    @Test
    void anotherCitizenAddsSupportAndCanRaisePriority() {
        assertTrue(submitAs(20L));
        verify(reports).incrementSupporters(1L);
        assertEquals(Priority.MEDIUM, original.getPriority());
    }

    @Test
    void ownerAndEarlierSupporterAreNotCountedAgain() {
        when(supports.existsByReport_IdAndCitizen_Id(1L, 20L)).thenReturn(true);
        assertFalse(submitAs(10L));
        assertFalse(submitAs(20L));
        verify(reports, never()).incrementSupporters(any());
    }

    private boolean submitAs(Long citizenId) {
        when(users.getCitizen(citizenId)).thenReturn(user(citizenId));
        return service.supportReport(citizenId,
                new AiAnalysisResponse(true, 1L, false, "pothole", IssueType.ROAD_DAMAGE, BigDecimal.ONE, 90,
                        AiVerdict.NOT_VERIFIED, Priority.MEDIUM, BigDecimal.valueOf(35), "id")).supportAdded();
    }

    private User user(Long id) {
        User user = new User();
        user.setId(id);
        return user;
    }
}
