package com.example.urban.controller;

import com.example.urban.dto.AdminDto.TeamRequest;
import com.example.urban.dto.AdminDto.TeamResponse;
import com.example.urban.dto.PageResponse;
import com.example.urban.dto.UserDto.UserResponse;
import com.example.urban.security.AuthenticatedUser;
import com.example.urban.service.StaffService;
import com.example.urban.service.TeamService;
import com.example.urban.util.PageUtils;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/admin/teams")
@RequiredArgsConstructor
public class AdminTeamController {

    private final TeamService teamService;
    private final StaffService staffService;

    @GetMapping
    public List<TeamResponse> getTeams(@AuthenticationPrincipal AuthenticatedUser principal) {
        return teamService.getTeams(principal.id());
    }

    @GetMapping("/{teamId}")
    public TeamResponse getTeam(@AuthenticationPrincipal AuthenticatedUser principal, @PathVariable Long teamId) {
        return teamService.getTeam(principal.id(), teamId);
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public TeamResponse createTeam(@AuthenticationPrincipal AuthenticatedUser principal,
                                   @Valid @RequestBody TeamRequest request) {
        return teamService.createTeam(principal.id(), request);
    }

    @PutMapping("/{teamId}")
    public TeamResponse updateTeam(@AuthenticationPrincipal AuthenticatedUser principal,
                                   @PathVariable Long teamId,
                                   @Valid @RequestBody TeamRequest request) {
        return teamService.updateTeam(principal.id(), teamId, request);
    }

    @DeleteMapping("/{teamId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteTeam(@AuthenticationPrincipal AuthenticatedUser principal, @PathVariable Long teamId) {
        teamService.deleteTeam(principal.id(), teamId);
    }

    @GetMapping("/{teamId}/members")
    public PageResponse<UserResponse> searchTeamMembers(@AuthenticationPrincipal AuthenticatedUser principal,
                                                        @PathVariable Long teamId,
                                                        @RequestParam(required = false) String search,
                                                        @RequestParam(required = false) Boolean active,
                                                        @RequestParam(defaultValue = "0") int page,
                                                        @RequestParam(defaultValue = "20") int size) {
        return staffService.searchTeamMembers(principal.id(), teamId, search, active, PageUtils.of(page, size));
    }

    @PutMapping("/{teamId}/members/{staffId}")
    public UserResponse addTeamMember(@AuthenticationPrincipal AuthenticatedUser principal,
                                      @PathVariable Long teamId, @PathVariable Long staffId) {
        return staffService.addToTeam(principal.id(), teamId, staffId);
    }

    @DeleteMapping("/{teamId}/members/{staffId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void removeTeamMember(@AuthenticationPrincipal AuthenticatedUser principal,
                                 @PathVariable Long teamId, @PathVariable Long staffId) {
        staffService.removeFromTeam(principal.id(), teamId, staffId);
    }
}
