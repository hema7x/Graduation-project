package com.example.urban.controller;

import com.example.urban.dto.AdminDto.CreateStaffRequest;
import com.example.urban.dto.PageResponse;
import com.example.urban.dto.UserDto.AdminCitizenDetailsResponse;
import com.example.urban.dto.UserDto.AdminCitizenResponse;
import com.example.urban.dto.UserDto.UserResponse;
import com.example.urban.enums.UserRole;
import com.example.urban.security.AuthenticatedUser;
import com.example.urban.service.CitizenService;
import com.example.urban.service.StaffService;
import com.example.urban.util.PageUtils;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Staff and citizen accounts, as an admin sees them. */
@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminUserController {

    private final StaffService staffService;
    private final CitizenService citizenService;

    @GetMapping("/staff")
    public PageResponse<UserResponse> searchStaff(@AuthenticationPrincipal AuthenticatedUser principal,
                                                  @RequestParam(required = false) UserRole role,
                                                  @RequestParam(required = false) String search,
                                                  @RequestParam(defaultValue = "0") int page,
                                                  @RequestParam(defaultValue = "100") int size) {
        return staffService.searchStaff(principal.id(), role, search, PageUtils.of(page, size));
    }

    @PostMapping("/staff")
    @ResponseStatus(HttpStatus.CREATED)
    public UserResponse createStaff(@AuthenticationPrincipal AuthenticatedUser principal,
                                    @Valid @RequestBody CreateStaffRequest request) {
        return staffService.createStaff(principal.id(), request);
    }

    @PatchMapping("/staff/{staffId}/activate")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void activateStaff(@AuthenticationPrincipal AuthenticatedUser principal, @PathVariable Long staffId) {
        staffService.activate(principal.id(), staffId);
    }

    @PatchMapping("/staff/{staffId}/deactivate")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deactivateStaff(@AuthenticationPrincipal AuthenticatedUser principal, @PathVariable Long staffId) {
        staffService.deactivate(principal.id(), staffId);
    }

    @GetMapping("/citizens")
    public PageResponse<AdminCitizenResponse> searchCitizens(@AuthenticationPrincipal AuthenticatedUser principal,
                                                             @RequestParam(required = false) String search,
                                                             @RequestParam(required = false) Boolean active,
                                                             @RequestParam(defaultValue = "0") int page,
                                                             @RequestParam(defaultValue = "20") int size) {
        return citizenService.searchCitizens(principal.id(), search, active, PageUtils.of(page, size));
    }

    @GetMapping("/citizens/{username}")
    public AdminCitizenDetailsResponse getCitizenDetails(@AuthenticationPrincipal AuthenticatedUser principal,
                                                         @PathVariable String username) {
        return citizenService.getCitizenDetails(principal.id(), username);
    }
}
