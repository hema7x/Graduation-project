package com.example.urban.dto;

import com.example.urban.enums.RepairCheck;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;
import java.util.List;

public final class MaintenanceDto {

    private MaintenanceDto() {
    }

    public record ResolveTaskRequest(
            @NotNull Boolean fixed,
            @Size(max = 2000) String note
    ) {
    }

    /** What the AI thinks of a repair photo that is not submitted yet. */
    public record RepairCheckResponse(RepairCheck aiDecision, BigDecimal aiRepairScore) {
    }

    public record MaintenanceDashboardResponse(
            String teamName,
            long newTasks,
            long inProgress,
            long awaitingVerification,
            long completed,
            Double myRating,
            List<ReportDto.ReportSummaryResponse> todayTasks
    ) {
    }
}
