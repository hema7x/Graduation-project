package com.example.urban.controller;

import com.example.urban.dto.MaintenanceDto.RepairCheckResponse;
import com.example.urban.dto.MaintenanceDto.ResolveTaskRequest;
import com.example.urban.dto.ReportDto.ReportSummaryResponse;
import com.example.urban.enums.TaskTab;
import com.example.urban.service.MaintenanceService;
import com.example.urban.service.RepairCheckService;
import com.example.urban.security.AuthenticatedUser;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.http.MediaType;

import java.util.List;

@RestController
@RequestMapping("/api/maintenance/tasks")
@RequiredArgsConstructor
public class MaintenanceController {

    private final MaintenanceService maintenanceService;
    private final RepairCheckService repairCheckService;

    @GetMapping
    public List<ReportSummaryResponse> getTasks(@AuthenticationPrincipal AuthenticatedUser principal,
                                                @RequestParam(required = false) TaskTab tab) {
        return maintenanceService.getTasks(principal.id(), tab);
    }

    @PostMapping("/{reportId}/start")
    public ReportSummaryResponse startTask(@AuthenticationPrincipal AuthenticatedUser principal,
                                           @PathVariable Long reportId) {
        return maintenanceService.startTask(principal.id(), reportId);
    }

    /** Lets the team see the AI's opinion on the after photo before submitting it. Nothing is saved. */
    @PostMapping(value = "/{reportId}/repair-check", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public RepairCheckResponse checkRepair(@AuthenticationPrincipal AuthenticatedUser principal,
                                           @PathVariable Long reportId,
                                           @RequestPart("photo") MultipartFile photo) {
        String beforePhotoUrl = maintenanceService.getBeforePhotoUrl(principal.id(), reportId);
        return repairCheckService.checkBeforeSubmit(beforePhotoUrl, photo);
    }

    @PostMapping(value = "/{reportId}/resolution", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ReportSummaryResponse submitResult(@AuthenticationPrincipal AuthenticatedUser principal,
                                              @PathVariable Long reportId,
                                              @Valid @RequestPart("data") ResolveTaskRequest request,
                                              @RequestPart(value = "photo", required = false) MultipartFile photo) {
        ReportSummaryResponse report = maintenanceService.submitResult(principal.id(), reportId, request, photo);
        if (request.fixed()) {
            repairCheckService.checkLatestRepair(reportId);
        }
        return report;
    }

}
