package com.example.urban.security;

import com.example.urban.enums.UserRole;

public record AuthenticatedUser(Long id, UserRole role) {
}
