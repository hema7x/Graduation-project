package com.example.urban.mapper;

import com.example.urban.dto.AdminDto.CreateStaffRequest;
import com.example.urban.dto.ReportDto.ReportSummaryResponse;
import com.example.urban.dto.UserDto.AdminCitizenDetailsResponse;
import com.example.urban.dto.UserDto.AdminCitizenResponse;
import com.example.urban.dto.UserDto.RegisterRequest;
import com.example.urban.dto.UserDto.UpdateProfileRequest;
import com.example.urban.dto.UserDto.UserResponse;
import com.example.urban.entity.Governorate;
import com.example.urban.entity.MaintenanceTeam;
import com.example.urban.entity.User;
import com.example.urban.enums.ReportStatus;
import com.example.urban.enums.UserRole;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.util.List;

@Component
@RequiredArgsConstructor
public class UserMapper {

    private final GovernorateMapper governorateMapper;
    private final TeamMapper teamMapper;

    public UserResponse toResponse(User user) {
        return new UserResponse(
                user.getId(),
                user.getFullName(),
                user.getUsername(),
                maskNationalId(user.getNationalId()),
                user.getEmail(),
                user.getMobile(),
                user.getRole(),
                governorateMapper.toResponse(user.getGovernorate()),
                teamMapper.toSummary(user.getTeam()),
                user.isActive());
    }

    public User toCitizen(RegisterRequest request, Governorate governorate, String passwordHash) {
        User user = new User();
        user.setFullName(request.fullName());
        user.setNationalId(request.nationalId());
        user.setEmail(request.email().trim());
        user.setMobile(request.mobile());
        user.setUsername(request.username());
        user.setPasswordHash(passwordHash);
        user.setRole(UserRole.CITIZEN);
        user.setGovernorate(governorate);
        return user;
    }

    public User toStaff(CreateStaffRequest request, Governorate governorate,
                        MaintenanceTeam team, String passwordHash) {
        User user = new User();
        user.setFullName(request.fullName());
        user.setUsername(request.username());
        user.setEmail(request.email().trim());
        user.setMobile(request.mobile());
        user.setPasswordHash(passwordHash);
        user.setRole(request.role());
        user.setGovernorate(governorate);
        user.setTeam(team);
        return user;
    }

    public void applyProfile(User user, UpdateProfileRequest request, Governorate governorate) {
        user.setFullName(request.fullName());
        user.setEmail(request.email().trim());
        user.setMobile(request.mobile());
        user.setGovernorate(governorate);
    }

    public AdminCitizenResponse toAdminCitizen(User user, long totalReports) {
        return new AdminCitizenResponse(
                user.getId(), user.getFullName(), user.getUsername(),
                maskNationalId(user.getNationalId()), user.getEmail(), user.getMobile(), user.getRole(),
                governorateMapper.toResponse(user.getGovernorate()), user.isActive(), user.getCreatedAt(),
                totalReports);
    }

    public AdminCitizenDetailsResponse toAdminCitizenDetails(User user, List<ReportSummaryResponse> reports) {
        return new AdminCitizenDetailsResponse(
                user.getId(), user.getFullName(), user.getUsername(), user.getEmail(), user.getMobile(),
                governorateMapper.toResponse(user.getGovernorate()), maskNationalId(user.getNationalId()),
                user.getCreatedAt(), reports.size(), countByStatus(reports, ReportStatus.RESOLVED),
                countByStatus(reports, ReportStatus.REJECTED),
                reports);
    }

    private long countByStatus(List<ReportSummaryResponse> reports, ReportStatus status) {
        return reports.stream().filter(report -> report.status() == status).count();
    }

    private String maskNationalId(String nationalId) {
        if (nationalId == null) {
            return nationalId;
        }
        if (nationalId.length() <= 3) {
            return "*".repeat(nationalId.length());
        }
        if (nationalId.length() <= 6) {
            return "*".repeat(nationalId.length() - 3)
                    + nationalId.substring(nationalId.length() - 3);
        }
        return nationalId.substring(0, 3)
                + "*".repeat(nationalId.length() - 6)
                + nationalId.substring(nationalId.length() - 3);
    }
}
