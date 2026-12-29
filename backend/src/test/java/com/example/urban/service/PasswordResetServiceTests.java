package com.example.urban.service;

import com.example.urban.dto.UserDto.ResetPasswordRequest;
import com.example.urban.entity.User;
import com.example.urban.repository.UserRepository;
import com.example.urban.security.JwtTokenService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.web.server.ResponseStatusException;

import java.time.Instant;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class PasswordResetServiceTests {

    private final UserRepository users = mock(UserRepository.class);
    private final JwtTokenService tokens = mock(JwtTokenService.class);
    private final BCryptPasswordEncoder encoder = new BCryptPasswordEncoder(4);
    private final PasswordResetService service =
            new PasswordResetService(users, encoder, tokens, null, null);
    private final User user = new User();

    @BeforeEach
    void setUp() {
        user.setId(5L);
        user.setEmail("citizen@example.com");
        user.setPasswordHash(encoder.encode("old-password"));
        when(users.findById(5L)).thenReturn(Optional.of(user));
        when(tokens.signFor(anyString(), anyString()))
                .thenAnswer(call -> Integer.toHexString(call.getArgument(1).hashCode()));
    }

    @Test
    void linkChangesThePasswordOnlyOnce() {
        String token = service.createResetToken(user, Instant.now().plusSeconds(60));

        service.resetPassword(request(token));

        assertTrue(encoder.matches("new-password", user.getPasswordHash()));
        assertThrows(ResponseStatusException.class, () -> service.resetPassword(request(token)));
    }

    @Test
    void rejectsExpiredTamperedAndInactive() {
        String expired = service.createResetToken(user, Instant.now().minusSeconds(1));
        String valid = service.createResetToken(user, Instant.now().plusSeconds(60));

        assertThrows(ResponseStatusException.class, () -> service.resetPassword(request(expired)));
        assertThrows(ResponseStatusException.class, () -> service.resetPassword(request(valid + "x")));
        assertThrows(ResponseStatusException.class, () -> service.resetPassword(request("nonsense")));
        user.setActive(false);
        assertThrows(ResponseStatusException.class, () -> service.resetPassword(request(valid)));
    }

    private ResetPasswordRequest request(String token) {
        return new ResetPasswordRequest(token, "new-password", "new-password");
    }
}
