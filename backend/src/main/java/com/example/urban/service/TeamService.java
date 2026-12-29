package com.example.urban.service;

import com.example.urban.dto.AdminDto.TeamRequest;
import com.example.urban.dto.AdminDto.TeamResponse;
import com.example.urban.entity.MaintenanceTeam;
import com.example.urban.entity.User;
import com.example.urban.enums.ReportStatus;
import com.example.urban.exception.HttpErrors;
import com.example.urban.mapper.TeamMapper;
import com.example.urban.repository.CitizenConfirmationRepository;
import com.example.urban.repository.MaintenanceTeamRepository;
import com.example.urban.repository.ReportAssignmentRepository;
import com.example.urban.repository.UserRepository;
import com.example.urban.util.RatingUtils;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Set;

@Service
@RequiredArgsConstructor
public class TeamService {

    private static final Set<ReportStatus> ACTIVE_TASK_STATUSES = Set.of(
            ReportStatus.ASSIGNED, ReportStatus.IN_PROGRESS, ReportStatus.PENDING_VERIFICATION);

    private final MaintenanceTeamRepository teamRepository;
    private final UserRepository userRepository;
    private final UserLookupService userLookupService;
    private final ReportAssignmentRepository assignmentRepository;
    private final CitizenConfirmationRepository confirmationRepository;
    private final TeamMapper teamMapper;

    @Transactional(readOnly = true)
    public List<TeamResponse> getTeams(Long adminId) {
        User admin = userLookupService.getReportManager(adminId);
        return teamRepository.findByGovernorate_IdOrderByNameAsc(admin.getGovernorate().getId())
                .stream().map(this::toResponse).toList();
    }

    @Transactional(readOnly = true)
    public TeamResponse getTeam(Long adminId, Long teamId) {
        return toResponse(findManagedTeam(userLookupService.getAdmin(adminId), teamId));
    }

    @Transactional
    public TeamResponse createTeam(Long adminId, TeamRequest request) {
        User admin = userLookupService.getAdmin(adminId);
        if (teamRepository.existsByGovernorate_IdAndNameIgnoreCase(
                admin.getGovernorate().getId(), request.name().trim())) {
            throw nameAlreadyUsed();
        }
        MaintenanceTeam team = new MaintenanceTeam();
        team.setGovernorate(admin.getGovernorate());
        teamMapper.applyRequest(team, request);
        return toResponse(teamRepository.save(team));
    }

    @Transactional
    public TeamResponse updateTeam(Long adminId, Long teamId, TeamRequest request) {
        User admin = userLookupService.getAdmin(adminId);
        MaintenanceTeam team = findManagedTeam(admin, teamId);
        if (teamRepository.existsByGovernorate_IdAndNameIgnoreCaseAndIdNot(
                admin.getGovernorate().getId(), request.name().trim(), teamId)) {
            throw nameAlreadyUsed();
        }
        teamMapper.applyRequest(team, request);
        return toResponse(team);
    }

    @Transactional
    public void deleteTeam(Long adminId, Long teamId) {
        MaintenanceTeam team = findManagedTeam(userLookupService.getAdmin(adminId), teamId);
        if (userRepository.existsByTeam_Id(teamId) || assignmentRepository.existsByTeam_Id(teamId)) {
            throw HttpErrors.conflict("A team with workers or report assignment history cannot be deleted");
        }
        teamRepository.delete(team);
    }

    /** Finds a team and checks that it is in the admin's governorate. */
    MaintenanceTeam findManagedTeam(User admin, Long teamId) {
        MaintenanceTeam team = teamRepository.findById(teamId)
                .orElseThrow(() -> HttpErrors.notFound("Maintenance team not found"));
        if (!admin.isInGovernorate(team.getGovernorate())) {
            throw HttpErrors.forbidden("Admin can only manage teams in their governorate");
        }
        return team;
    }

    private RuntimeException nameAlreadyUsed() {
        return HttpErrors.conflict("A team with this name already exists in your governorate");
    }

    private TeamResponse toResponse(MaintenanceTeam team) {
        Long teamId = team.getId();
        return teamMapper.toResponse(team,
                userRepository.countByTeam_IdAndActiveTrue(teamId),
                assignmentRepository.countCurrentByTeamIdAndStatuses(teamId, ACTIVE_TASK_STATUSES),
                RatingUtils.roundAverage(confirmationRepository.averageRatingByTeamId(teamId)),
                confirmationRepository.countRatingsByTeamId(teamId));
    }
}
