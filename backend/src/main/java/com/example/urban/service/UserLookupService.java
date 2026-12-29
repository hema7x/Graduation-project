package com.example.urban.service;

import com.example.urban.entity.User;
import com.example.urban.enums.UserRole;
import com.example.urban.exception.HttpErrors;
import com.example.urban.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Loads the account behind a request and checks that it is active and has the expected role. */
@Service
@RequiredArgsConstructor
@Transactional(readOnly = true)
public class UserLookupService {

    private final UserRepository userRepository;

    public User getActiveUser(Long userId) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> HttpErrors.notFound("User not found"));
        if (!user.isActive()) {
            throw HttpErrors.forbidden("This account is inactive");
        }
        return user;
    }

    public User getCitizen(Long userId) {
        return getUserWithRole(userId, UserRole.CITIZEN);
    }

    public User getAdmin(Long userId) {
        return getUserWithRole(userId, UserRole.ADMIN);
    }

    public User getMaintenanceWorker(Long userId) {
        return getUserWithRole(userId, UserRole.MAINTENANCE);
    }

    public User getReportManager(Long userId) {
        User user = getActiveUser(userId);
        if (!user.getRole().canManageReports()) {
            throw HttpErrors.forbidden("This operation is only allowed for admins and workers");
        }
        return user;
    }

    private User getUserWithRole(Long userId, UserRole role) {
        User user = getActiveUser(userId);
        if (user.getRole() != role) {
            throw HttpErrors.forbidden("This operation is not allowed for this role");
        }
        return user;
    }
}
