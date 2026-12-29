package com.example.urban.dto;

import com.example.urban.enums.IssueType;
import com.example.urban.enums.NotificationType;
import com.example.urban.enums.ReportStatus;
import com.example.urban.enums.UserRole;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.time.LocalDateTime;
import java.time.Instant;
import java.util.List;
import java.util.Map;

public final class UserDto {

    private UserDto() {
    }

    public record RegisterRequest(
            @NotBlank @Size(max = 150) String fullName,
            @NotBlank @Pattern(regexp = "\\d{14}", message = "National ID must be 14 digits") String nationalId,
            @NotBlank @Email @Size(max = 254) String email,
            @NotBlank @Pattern(regexp = "01\\d{9}", message = "Mobile must be 01XXXXXXXXX") String mobile,
            @NotNull Integer governorateId,
            @NotBlank @Pattern(regexp = "[A-Za-z0-9._]{3,50}") String username,
            @NotBlank @Size(min = 8, max = 100) String password,
            @NotBlank String confirmPassword
    ) {
    }

    public record LoginRequest(
            @NotBlank String username,
            @NotBlank String password,
            @NotNull UserRole role,
            Integer governorateId
    ) {
    }

    public record UserResponse(
            Long id,
            String fullName,
            String username,
            String nationalIdMasked,
            String email,
            String mobile,
            UserRole role,
            GovernorateResponse governorate,
            TeamSummaryResponse team,
            boolean active
    ) {
    }

    public record AdminCitizenResponse(
            Long id,
            String fullName,
            String username,
            String nationalIdMasked,
            String email,
            String mobile,
            UserRole role,
            GovernorateResponse governorate,
            boolean active,
            LocalDateTime joinedAt,
            long totalReports
    ) {
    }

    public record AdminCitizenDetailsResponse(
            Long id,
            String fullName,
            String username,
            String email,
            String mobile,
            GovernorateResponse governorate,
            String nationalIdMasked,
            LocalDateTime joinedAt,
            long totalReports,
            long resolved,
            long rejected,
            List<ReportDto.ReportSummaryResponse> reports
    ) {
    }

    public record LoginResponse(UserResponse user, String accessToken, String tokenType, Instant expiresAt) {
    }

    public record UpdateProfileRequest(
            @NotBlank @Size(max = 150) String fullName,
            @NotBlank @Email @Size(max = 254) String email,
            @NotBlank @Pattern(regexp = "01\\d{9}") String mobile,
            @NotNull Integer governorateId
    ) {
    }

    public record ChangePasswordRequest(
            @NotBlank String currentPassword,
            @NotBlank @Size(min = 8, max = 100) String newPassword,
            @NotBlank String confirmPassword
    ) {
    }

    public record ForgotPasswordRequest(@NotBlank @Email @Size(max = 254) String email) {
    }

    public record ResetPasswordRequest(
            @NotBlank @Size(max = 200) String token,
            @NotBlank @Size(min = 8, max = 100) String newPassword,
            @NotBlank String confirmPassword
    ) {
    }

    public record ConfirmResolutionRequest(
            @NotNull Boolean confirmed,
            @Min(1) @Max(5) Integer stars,
            @Size(max = 500) String comment
    ) {
    }

    public record NotificationResponse(
            Long id,
            NotificationType type,
            String message,
            boolean read,
            Long reportId,
            String reportCode,
            LocalDateTime createdAt
    ) {
    }

    public record CitizenDashboardResponse(
            String governorateName,
            GovernorateMonthlyStats governorate,
            long totalReports,
            long inProgress,
            long awaitingConfirmation,
            long resolved,
            Map<ReportStatus, Long> byStatus,
            List<ReportDto.ReportSummaryResponse> recentReports,
            ReportDto.ReportSummaryResponse pendingConfirmation
    ) {
    }

    public record GovernorateMonthlyStats(long newReports, long beingFixed, int resolutionRate) {
    }

    public record TeamSummaryResponse(Long id, String name, IssueType issueType) {
    }
}
