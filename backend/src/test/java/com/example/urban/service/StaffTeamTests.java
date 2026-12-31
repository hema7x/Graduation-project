package com.example.urban.service;

import com.example.urban.dto.AdminDto.CreateStaffRequest;
import com.example.urban.entity.Governorate;
import com.example.urban.entity.MaintenanceTeam;
import com.example.urban.entity.User;
import com.example.urban.enums.UserRole;
import com.example.urban.mapper.UserMapper;
import com.example.urban.repository.UserRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class StaffTeamTests {

    private final UserRepository users = mock(UserRepository.class);
    private final UserLookupService lookup = mock(UserLookupService.class);
    private final TeamService teams = mock(TeamService.class);
    private final UserMapper mapper = mock(UserMapper.class);
    private final StaffService service =
            new StaffService(users, lookup, teams, mapper, mock(PasswordEncoder.class));
    private final User admin = user(1L, UserRole.ADMIN, 12);
    private final MaintenanceTeam road = team(10L);
    private final MaintenanceTeam water = team(20L);
    private final MaintenanceTeam reviewers = team(30L);

    @BeforeEach
    void setUp() {
        when(lookup.getAdmin(1L)).thenReturn(admin);
        when(teams.findManagedTeam(admin, 10L)).thenReturn(road);
        when(teams.findManagedTeam(admin, 20L)).thenReturn(water);
        reviewers.setMemberRole(UserRole.WORKER);
        when(teams.findManagedTeam(admin, 30L)).thenReturn(reviewers);
    }

    @Test
    void workerJoinsMovesAndLeavesTeams() {
        User worker = saved(user(2L, UserRole.MAINTENANCE, 12));
        service.addToTeam(1L, 10L, 2L);
        assertThat(worker.getTeam()).isSameAs(road);
        service.addToTeam(1L, 20L, 2L);
        assertThat(worker.getTeam()).isSameAs(water);
        assertThatThrownBy(() -> service.removeFromTeam(1L, 10L, 2L)).hasMessageContaining("409");
        service.removeFromTeam(1L, 20L, 2L);
        assertThat(worker.getTeam()).isNull();
    }

    @Test
    void onlyMaintenanceStaffOfTheGovernorateCanJoin() {
        saved(user(3L, UserRole.WORKER, 12));
        saved(user(4L, UserRole.MAINTENANCE, 1));
        assertThatThrownBy(() -> service.addToTeam(1L, 10L, 3L)).hasMessageContaining("400");
        assertThatThrownBy(() -> service.addToTeam(1L, 10L, 4L)).hasMessageContaining("403");
    }

    @Test
    void workerTeamTakesOnlyWorkers() {
        User worker = saved(user(5L, UserRole.WORKER, 12));
        saved(user(6L, UserRole.MAINTENANCE, 12));
        saved(user(7L, UserRole.ADMIN, 12));
        service.addToTeam(1L, 30L, 5L);
        assertThat(worker.getTeam()).isSameAs(reviewers);
        assertThatThrownBy(() -> service.addToTeam(1L, 30L, 6L)).hasMessageContaining("400");
        assertThatThrownBy(() -> service.addToTeam(1L, 30L, 7L)).hasMessageContaining("400");
        assertThatThrownBy(() -> service.createStaff(1L, new CreateStaffRequest("Name", "name", "name@example.com",
                "01012345678", "password", UserRole.MAINTENANCE, 30L, null))).hasMessageContaining("400");
    }

    @Test
    void maintenanceAccountCanBeCreatedWithoutATeam() {
        service.createStaff(1L, new CreateStaffRequest("Name", "name", "name@example.com", "01012345678",
                "password", UserRole.MAINTENANCE, null, null));
        verify(mapper).toStaff(any(), eq(admin.getGovernorate()), isNull(), any());
    }

    private User saved(User user) {
        when(users.findById(user.getId())).thenReturn(Optional.of(user));
        return user;
    }

    private static MaintenanceTeam team(Long id) {
        MaintenanceTeam team = new MaintenanceTeam();
        team.setId(id);
        team.setGovernorate(governorate(12));
        return team;
    }

    private static User user(Long id, UserRole role, int governorateId) {
        User user = new User();
        user.setId(id);
        user.setRole(role);
        user.setGovernorate(governorate(governorateId));
        return user;
    }

    private static Governorate governorate(int id) {
        Governorate governorate = new Governorate();
        governorate.setId(id);
        return governorate;
    }
}
