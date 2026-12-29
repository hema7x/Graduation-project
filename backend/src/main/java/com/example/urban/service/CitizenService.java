package com.example.urban.service;

import com.example.urban.dto.PageResponse;
import com.example.urban.dto.ReportDto.ReportSummaryResponse;
import com.example.urban.dto.UserDto.AdminCitizenDetailsResponse;
import com.example.urban.dto.UserDto.AdminCitizenResponse;
import com.example.urban.entity.Report;
import com.example.urban.entity.User;
import com.example.urban.enums.UserRole;
import com.example.urban.exception.HttpErrors;
import com.example.urban.mapper.ReportMapper;
import com.example.urban.mapper.UserMapper;
import com.example.urban.repository.CitizenReportCount;
import com.example.urban.repository.ReportRepository;
import com.example.urban.repository.ReportSupportRepository;
import com.example.urban.repository.UserRepository;
import com.example.urban.util.SearchUtils;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

/** Shows an admin the citizens who live or report in their governorate, with their reports in it only. */
@Service
@RequiredArgsConstructor
@Transactional(readOnly = true)
public class CitizenService {

    private final UserRepository userRepository;
    private final ReportRepository reportRepository;
    private final ReportSupportRepository supportRepository;
    private final UserLookupService userLookupService;
    private final UserMapper userMapper;
    private final ReportMapper reportMapper;

    public PageResponse<AdminCitizenResponse> searchCitizens(Long adminId, String search, Boolean active,
                                                             Pageable pageable) {
        Integer governorateId = userLookupService.getAdmin(adminId).getGovernorate().getId();
        Page<User> citizens = userRepository.searchCitizens(
                governorateId, SearchUtils.normalize(search), active, pageable);
        Map<Long, CitizenReportCount> counts = countReports(citizens.getContent(), governorateId);
        return PageResponse.from(citizens.map(citizen -> {
            CitizenReportCount count = counts.getOrDefault(
                    citizen.getId(), new CitizenReportCount(citizen.getId(), 0L));
            return userMapper.toAdminCitizen(citizen, count.total());
        }));
    }

    public AdminCitizenDetailsResponse getCitizenDetails(Long adminId, String username) {
        User admin = userLookupService.getAdmin(adminId);
        // Someone else's citizen gets the same answer as a wrong name, so usernames cannot be probed.
        User citizen = userRepository.findByUsername(username)
                .filter(user -> user.getRole() == UserRole.CITIZEN)
                .orElseThrow(() -> HttpErrors.notFound("Citizen not found"));
        Integer governorateId = admin.getGovernorate().getId();
        List<Report> reports = reportRepository
                .findByCitizen_IdAndGovernorate_IdOrderByCreatedAtDescIdDesc(citizen.getId(), governorateId);
        if (reports.isEmpty() && !admin.isInGovernorate(citizen.getGovernorate())
                && !supportRepository.existsByCitizen_IdAndReport_Governorate_Id(citizen.getId(), governorateId)) {
            throw HttpErrors.notFound("Citizen not found");
        }
        List<ReportSummaryResponse> summaries = reports.stream().map(reportMapper::toSummary).toList();
        return userMapper.toAdminCitizenDetails(citizen, summaries);
    }

    private Map<Long, CitizenReportCount> countReports(List<User> citizens, Integer governorateId) {
        if (citizens.isEmpty()) {
            return Map.of();
        }
        List<Long> ids = citizens.stream().map(User::getId).toList();
        return reportRepository.countReportsByCitizen(ids, governorateId).stream()
                .collect(Collectors.toMap(CitizenReportCount::citizenId, Function.identity()));
    }
}
