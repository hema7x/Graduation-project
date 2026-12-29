package com.example.urban.service;

import com.example.urban.entity.Governorate;
import com.example.urban.entity.Report;
import com.example.urban.entity.User;
import com.example.urban.enums.UserRole;
import com.example.urban.mapper.ReportMapper;
import com.example.urban.mapper.UserMapper;
import com.example.urban.repository.ReportRepository;
import com.example.urban.repository.ReportSupportRepository;
import com.example.urban.repository.UserRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class CitizenServiceTests {

    private static final int MENOUFIA = 12;
    private static final int CAIRO = 1;

    private final UserRepository users = mock(UserRepository.class);
    private final ReportRepository reports = mock(ReportRepository.class);
    private final ReportSupportRepository supports = mock(ReportSupportRepository.class);
    private final UserLookupService lookup = mock(UserLookupService.class);
    private final UserMapper userMapper = mock(UserMapper.class);
    private final CitizenService service =
            new CitizenService(users, reports, supports, lookup, userMapper, mock(ReportMapper.class));
    private final User citizen = user(7L, UserRole.CITIZEN, CAIRO);

    @BeforeEach
    void setUp() {
        when(lookup.getAdmin(1L)).thenReturn(user(1L, UserRole.ADMIN, MENOUFIA));
        when(users.findByUsername("citizen")).thenReturn(Optional.of(citizen));
    }

    @Test
    void citizenFromAnotherGovernorateIsShownAfterReportingHere() {
        when(reports.findByCitizen_IdAndGovernorate_IdOrderByCreatedAtDescIdDesc(7L, MENOUFIA))
                .thenReturn(List.of(new Report()));
        service.getCitizenDetails(1L, "citizen");
        verify(userMapper).toAdminCitizenDetails(eq(citizen), any());
    }

    @Test
    void citizenFromAnotherGovernorateIsShownAfterSupportingAReportHere() {
        when(supports.existsByCitizen_IdAndReport_Governorate_Id(7L, MENOUFIA)).thenReturn(true);
        service.getCitizenDetails(1L, "citizen");
        verify(userMapper).toAdminCitizenDetails(citizen, List.of());
    }

    @Test
    void unrelatedCitizenStaysHidden() {
        assertThatThrownBy(() -> service.getCitizenDetails(1L, "citizen")).hasMessageContaining("Citizen not found");
    }

    private static User user(Long id, UserRole role, int governorateId) {
        Governorate governorate = new Governorate();
        governorate.setId(governorateId);
        User user = new User();
        user.setId(id);
        user.setRole(role);
        user.setGovernorate(governorate);
        return user;
    }
}
