package com.example.urban.controller;

import com.example.urban.dto.UserDto.ChangePasswordRequest;
import com.example.urban.dto.UserDto.LoginResponse;
import com.example.urban.dto.UserDto.UpdateProfileRequest;
import com.example.urban.dto.UserDto.UserResponse;
import com.example.urban.service.UserService;
import com.example.urban.security.AuthenticatedUser;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.security.core.annotation.AuthenticationPrincipal;

@RestController
@RequestMapping("/api/users/me")
@RequiredArgsConstructor
public class UserController {

    private final UserService userService;

    @GetMapping
    public UserResponse getProfile(@AuthenticationPrincipal AuthenticatedUser principal) {
        return userService.getProfile(principal.id());
    }

    @PatchMapping
    public UserResponse updateProfile(@AuthenticationPrincipal AuthenticatedUser principal,
                                      @Valid @RequestBody UpdateProfileRequest request) {
        return userService.updateProfile(principal.id(), request);
    }

    @PatchMapping("/password")
    public LoginResponse changePassword(@AuthenticationPrincipal AuthenticatedUser principal,
                                        @Valid @RequestBody ChangePasswordRequest request) {
        return userService.changePassword(principal.id(), request);
    }
}
