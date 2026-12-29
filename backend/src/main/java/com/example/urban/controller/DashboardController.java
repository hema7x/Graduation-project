package com.example.urban.controller;

import com.example.urban.dto.AdminDto.AdminDashboardResponse;
import com.example.urban.dto.MaintenanceDto.MaintenanceDashboardResponse;
import com.example.urban.dto.UserDto.CitizenDashboardResponse;
import com.example.urban.service.DashboardService;
import com.example.urban.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/dashboard")
@RequiredArgsConstructor
public class DashboardController {

    private final DashboardService dashboardService;

    @GetMapping("/citizen")
    public CitizenDashboardResponse getCitizenDashboard(@AuthenticationPrincipal AuthenticatedUser principal) {
        return dashboardService.getCitizenDashboard(principal.id());
    }

    @GetMapping("/admin")
    public AdminDashboardResponse getAdminDashboard(@AuthenticationPrincipal AuthenticatedUser principal) {
        return dashboardService.getAdminDashboard(principal.id());
    }

    @GetMapping("/maintenance")
    public MaintenanceDashboardResponse getMaintenanceDashboard(@AuthenticationPrincipal AuthenticatedUser principal) {
        return dashboardService.getMaintenanceDashboard(principal.id());
    }
}
