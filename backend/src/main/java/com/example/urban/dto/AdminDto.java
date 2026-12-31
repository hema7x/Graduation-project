package com.example.urban.dto;

import com.example.urban.enums.AiVerdict;
import com.example.urban.enums.IssueType;
import com.example.urban.enums.Priority;
import com.example.urban.enums.ReportStatus;
import com.example.urban.enums.UserRole;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;

public final class AdminDto {

    private AdminDto() {
    }

    public record CreateStaffRequest(
            @NotBlank @Size(max = 150) String fullName,
            @NotBlank @Pattern(regexp = "[A-Za-z0-9._]{3,50}") String username,
            @NotBlank @Email @Size(max = 254) String email,
            @NotBlank @Pattern(regexp = "01\\d{9}") String mobile,
            @NotBlank @Size(min = 8, max = 100) String password,
            @NotNull UserRole role,
            Long teamId,
            Integer governorateId
    ) {
    }

    public record TeamRequest(
            @NotBlank @Size(max = 150) String name,
            @NotNull IssueType issueType,
            UserRole memberRole
    ) {
    }

    public record TeamResponse(
            Long id,
            String name,
            IssueType issueType,
            UserRole memberRole,
            long membersCount,
            long activeTasks,
            Double averageRating,
            long ratingsCount
    ) {
    }

    public record ReviewReportRequest(
            @NotNull Boolean valid,
            Priority priority,
            Long teamId,
            @Size(max = 255) String note
    ) {
    }

    public record VerifyRepairRequest(
            @NotNull Boolean approved,
            @Size(max = 255) String note
    ) {
    }

    public record ReportFilterRequest(
            String search,
            ReportStatus status,
            Priority priority,
            AiVerdict aiVerdict,
            IssueType issueType
    ) {
    }

    public record DailyCountResponse(LocalDate date, long count) {
    }

    public record AdminDashboardResponse(
            long openReports,
            long underReview,
            long inProgress,
            long pendingVerification,
            long resolved,
            long fakeOrFlagged,
            List<DailyCountResponse> last7Days,
            Map<IssueType, Long> byCategory,
            Map<ReportStatus, Long> byStatus,
            List<ReportDto.ReportSummaryResponse> topPriority
    ) {
    }
}
