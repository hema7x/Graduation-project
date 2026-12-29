package com.example.urban.controller;

import com.example.urban.dto.AdminDto.ReportFilterRequest;
import com.example.urban.dto.AdminDto.ReviewReportRequest;
import com.example.urban.dto.AdminDto.VerifyRepairRequest;
import com.example.urban.dto.PageResponse;
import com.example.urban.dto.ReportDto.HotspotPointResponse;
import com.example.urban.dto.ReportDto.ReportSummaryResponse;
import com.example.urban.dto.ReportDto.ResolvedReportResponse;
import com.example.urban.security.AuthenticatedUser;
import com.example.urban.service.AdminReportService;
import com.example.urban.util.PageUtils;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.ModelAttribute;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/admin/reports")
@RequiredArgsConstructor
public class AdminReportController {

    private final AdminReportService adminReportService;

    @GetMapping
    public PageResponse<ReportSummaryResponse> searchReports(@AuthenticationPrincipal AuthenticatedUser principal,
                                                             @Valid @ModelAttribute ReportFilterRequest filters,
                                                             @RequestParam(defaultValue = "0") int page,
                                                             @RequestParam(defaultValue = "20") int size) {
        return adminReportService.searchReports(principal.id(), filters, PageUtils.of(page, size));
    }

    @GetMapping("/hotspots")
    public List<HotspotPointResponse> getHotspotPoints() {
        return adminReportService.getHotspotPoints();
    }

    @GetMapping("/resolved")
    public PageResponse<ResolvedReportResponse> getResolvedReports(
            @AuthenticationPrincipal AuthenticatedUser principal,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return adminReportService.getResolvedReports(principal.id(), PageUtils.of(page, size));
    }

    @PostMapping("/{reportId}/review")
    public ReportSummaryResponse reviewReport(@AuthenticationPrincipal AuthenticatedUser principal,
                                              @PathVariable Long reportId,
                                              @Valid @RequestBody ReviewReportRequest request) {
        return adminReportService.reviewReport(principal.id(), reportId, request);
    }

    @PostMapping("/{reportId}/verify-repair")
    public ReportSummaryResponse verifyRepair(@AuthenticationPrincipal AuthenticatedUser principal,
                                              @PathVariable Long reportId,
                                              @Valid @RequestBody VerifyRepairRequest request) {
        return adminReportService.verifyRepair(principal.id(), reportId, request);
    }
}
