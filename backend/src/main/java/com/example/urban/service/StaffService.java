package com.example.urban.service;

import com.example.urban.dto.AdminDto.CreateStaffRequest;
import com.example.urban.dto.PageResponse;
import com.example.urban.dto.UserDto.UserResponse;
import com.example.urban.entity.MaintenanceTeam;
import com.example.urban.entity.User;
import com.example.urban.enums.UserRole;
import com.example.urban.exception.HttpErrors;
import com.example.urban.mapper.UserMapper;
import com.example.urban.repository.UserRepository;
import com.example.urban.util.SearchUtils;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.EnumSet;
import java.util.Set;

/** Lets an admin manage the staff accounts of their governorate. */
@Service
@RequiredArgsConstructor
public class StaffService {

    private static final Set<UserRole> STAFF_ROLES = EnumSet.complementOf(EnumSet.of(UserRole.CITIZEN));

    private final UserRepository userRepository;
    private final UserLookupService userLookupService;
    private final TeamService teamService;
    private final UserMapper userMapper;
    private final PasswordEncoder passwordEncoder;

    @Transactional(readOnly = true)
    public PageResponse<UserResponse> searchStaff(Long adminId, UserRole role, String search, Pageable pageable) {
        User admin = userLookupService.getAdmin(adminId);
        if (role == UserRole.CITIZEN) {
            throw HttpErrors.badRequest("This list only supports admins and maintenance workers");
        }
        Set<UserRole> roles = role == null ? STAFF_ROLES : Set.of(role);
        return PageResponse.from(userRepository
                .searchStaff(admin.getGovernorate().getId(), roles, SearchUtils.normalize(search), pageable)
                .map(userMapper::toResponse));
    }

    @Transactional(readOnly = true)
    public PageResponse<UserResponse> searchTeamMembers(Long adminId, Long teamId, String search,
                                                        Boolean active, Pageable pageable) {
        teamService.findManagedTeam(userLookupService.getAdmin(adminId), teamId);
        return PageResponse.from(userRepository
                .searchTeamMembers(teamId, SearchUtils.normalize(search), active, pageable)
                .map(userMapper::toResponse));
    }

    @Transactional
    public UserResponse createStaff(Long adminId, CreateStaffRequest request) {
        User admin = userLookupService.getAdmin(adminId);
        if (request.role() == UserRole.CITIZEN) {
            throw HttpErrors.badRequest("A staff role must be ADMIN, WORKER or MAINTENANCE");
        }
        if (userRepository.existsByUsername(request.username())) {
            throw HttpErrors.conflict("Username is already in use");
        }
        if (userRepository.existsByEmailIgnoreCase(request.email().trim())) {
            throw HttpErrors.conflict("Email is already in use");
        }
        if (request.governorateId() != null && !request.governorateId().equals(admin.getGovernorate().getId())) {
            throw HttpErrors.forbidden("Admin can only create staff in their own governorate");
        }
        User staff = userMapper.toStaff(request, admin.getGovernorate(), findTeamFor(admin, request.teamId(), request.role()),
                passwordEncoder.encode(request.password()));
        return userMapper.toResponse(userRepository.save(staff));
    }

    @Transactional
    public void activate(Long adminId, Long staffId) {
        User staff = findManagedStaff(adminId, staffId);
        if (staff.isActive()) {
            throw HttpErrors.conflict("Staff account is already active");
        }
        staff.setActive(true);
    }

    @Transactional
    public void deactivate(Long adminId, Long staffId) {
        if (adminId.equals(staffId)) {
            throw HttpErrors.badRequest("An admin cannot deactivate their own account");
        }
        User staff = findManagedStaff(adminId, staffId);
        if (!staff.isActive()) {
            throw HttpErrors.conflict("Staff account is already inactive");
        }
        staff.setActive(false);
    }

    /** A staff member has one team at a time, so adding them to a team takes them out of the old one. */
    @Transactional
    public UserResponse addToTeam(Long adminId, Long teamId, Long staffId) {
        User staff = findManagedStaff(adminId, staffId);
        staff.setTeam(findTeamFor(userLookupService.getAdmin(adminId), teamId, staff.getRole()));
        return userMapper.toResponse(staff);
    }

    /** The account stays, without a team. The team keeps its tasks. */
    @Transactional
    public void removeFromTeam(Long adminId, Long teamId, Long staffId) {
        MaintenanceTeam team = teamService.findManagedTeam(userLookupService.getAdmin(adminId), teamId);
        User staff = findManagedStaff(adminId, staffId);
        if (!staff.isInTeam(team)) {
            throw HttpErrors.conflict("This worker is not in this team");
        }
        staff.setTeam(null);
    }

    /** Each team takes one role. A new account can wait for a team. */
    private MaintenanceTeam findTeamFor(User admin, Long teamId, UserRole role) {
        if (teamId == null) {
            return null;
        }
        MaintenanceTeam team = teamService.findManagedTeam(admin, teamId);
        if (team.getMemberRole() != role) {
            throw HttpErrors.badRequest("This team only takes " + team.getMemberRole() + " accounts");
        }
        return team;
    }

    private User findManagedStaff(Long adminId, Long staffId) {
        User admin = userLookupService.getAdmin(adminId);
        User staff = userRepository.findById(staffId)
                .orElseThrow(() -> HttpErrors.notFound("Staff account not found"));
        if (staff.getRole() == UserRole.CITIZEN) {
            throw HttpErrors.badRequest("Citizen accounts cannot be changed through staff management");
        }
        boolean managed = admin.isInGovernorate(staff.getGovernorate())
                || (staff.getTeam() != null && admin.isInGovernorate(staff.getTeam().getGovernorate()));
        if (!managed) {
            throw HttpErrors.forbidden("Admin can only manage staff in their governorate");
        }
        return staff;
    }
}
