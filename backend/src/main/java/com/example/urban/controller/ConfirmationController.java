package com.example.urban.controller;

import com.example.urban.dto.ReportDto.ConfirmationResponse;
import com.example.urban.dto.UserDto.ConfirmResolutionRequest;
import com.example.urban.service.ConfirmationService;
import com.example.urban.security.AuthenticatedUser;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/reports/{reportId}/confirmation")
@RequiredArgsConstructor
public class ConfirmationController {

    private final ConfirmationService confirmationService;

    @PostMapping
    public ConfirmationResponse confirmRepair(@AuthenticationPrincipal AuthenticatedUser principal,
                                              @PathVariable Long reportId,
                                              @Valid @RequestBody ConfirmResolutionRequest request) {
        return confirmationService.confirmRepair(principal.id(), reportId, request);
    }
}
