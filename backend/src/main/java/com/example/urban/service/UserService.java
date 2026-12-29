package com.example.urban.service;

import com.example.urban.dto.UserDto.ChangePasswordRequest;
import com.example.urban.dto.UserDto.LoginRequest;
import com.example.urban.dto.UserDto.LoginResponse;
import com.example.urban.dto.UserDto.RegisterRequest;
import com.example.urban.dto.UserDto.UpdateProfileRequest;
import com.example.urban.dto.UserDto.UserResponse;
import com.example.urban.entity.Governorate;
import com.example.urban.entity.User;
import com.example.urban.enums.UserRole;
import com.example.urban.exception.HttpErrors;
import com.example.urban.mapper.UserMapper;
import com.example.urban.repository.UserRepository;
import com.example.urban.security.JwtTokenService;
import com.example.urban.security.JwtTokenService.IssuedToken;
import lombok.RequiredArgsConstructor;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class UserService {

    private final UserRepository userRepository;
    private final UserLookupService userLookupService;
    private final GovernorateService governorateService;
    private final UserMapper userMapper;
    private final PasswordEncoder passwordEncoder;
    private final JwtTokenService jwtTokenService;

    @Transactional
    public UserResponse registerCitizen(RegisterRequest request) {
        if (!request.password().equals(request.confirmPassword())) {
            throw HttpErrors.badRequest("Passwords do not match");
        }
        if (userRepository.existsByUsername(request.username())) {
            throw HttpErrors.conflict("Username is already in use");
        }
        if (userRepository.existsByEmailIgnoreCase(request.email().trim())) {
            throw HttpErrors.conflict("Email is already in use");
        }
        if (userRepository.existsByNationalId(request.nationalId())) {
            throw HttpErrors.conflict("National ID is already registered");
        }
        Governorate governorate = governorateService.findGovernorate(request.governorateId());
        User citizen = userMapper.toCitizen(request, governorate, passwordEncoder.encode(request.password()));
        return userMapper.toResponse(userRepository.save(citizen));
    }

    /** Every failure gives the same answer, so it does not reveal which detail was wrong. */
    @Transactional(readOnly = true)
    public LoginResponse login(LoginRequest request) {
        User user = userRepository.findByUsername(request.username())
                .filter(User::isActive)
                .filter(found -> isLoginRoleAllowed(request.role(), found.getRole()))
                .filter(found -> request.governorateId() == null
                        || request.governorateId().equals(found.getGovernorate().getId()))
                .filter(found -> passwordEncoder.matches(request.password(), found.getPasswordHash()))
                .orElseThrow(() -> HttpErrors.unauthorized("Invalid credentials"));
        return toLoginResponse(user);
    }

    @Transactional(readOnly = true)
    public UserResponse getProfile(Long userId) {
        return userMapper.toResponse(userLookupService.getActiveUser(userId));
    }

    @Transactional
    public UserResponse updateProfile(Long userId, UpdateProfileRequest request) {
        User user = userLookupService.getActiveUser(userId);
        if (user.getRole() != UserRole.CITIZEN
                && !user.getGovernorate().getId().equals(request.governorateId())) {
            throw HttpErrors.forbidden("Only citizens can change their governorate from the profile");
        }
        if (userRepository.existsByEmailIgnoreCaseAndIdNot(request.email().trim(), userId)) {
            throw HttpErrors.conflict("Email is already in use");
        }
        userMapper.applyProfile(user, request, governorateService.findGovernorate(request.governorateId()));
        return userMapper.toResponse(user);
    }

    @Transactional
    public LoginResponse changePassword(Long userId, ChangePasswordRequest request) {
        User user = userLookupService.getActiveUser(userId);
        if (!passwordEncoder.matches(request.currentPassword(), user.getPasswordHash())) {
            throw HttpErrors.badRequest("Current password is incorrect");
        }
        if (!request.newPassword().equals(request.confirmPassword())) {
            throw HttpErrors.badRequest("Passwords do not match");
        }
        if (request.newPassword().equals(request.currentPassword())) {
            throw HttpErrors.badRequest("New password must be different from the current password");
        }
        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        // Every earlier token stops working, so the current device gets a new one.
        return toLoginResponse(user);
    }

    /** The login page has no separate choice for workers; they sign in as admins. */
    private boolean isLoginRoleAllowed(UserRole requested, UserRole actual) {
        return requested == actual || (requested == UserRole.ADMIN && actual == UserRole.WORKER);
    }

    private LoginResponse toLoginResponse(User user) {
        IssuedToken token = jwtTokenService.issueToken(user);
        return new LoginResponse(userMapper.toResponse(user), token.value(), "Bearer", token.expiresAt());
    }
}
