package com.example.urban.security;

import com.example.urban.entity.User;
import com.example.urban.enums.UserRole;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.mock.env.MockEnvironment;
import org.springframework.test.util.ReflectionTestUtils;

import java.util.Base64;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

class JwtTokenServiceTests {

    private final JwtTokenService service = new JwtTokenService(new MockEnvironment());
    private final User user = new User();

    @BeforeEach
    void setUp() {
        ReflectionTestUtils.setField(service, "expirationSeconds", 3600L);
        service.initialize();
        user.setId(5L);
        user.setRole(UserRole.CITIZEN);
        user.setPasswordHash("old-hash");
    }

    @Test
    void changingThePasswordEndsEarlierSessions() {
        JwtTokenService.TokenClaims claims = service.verify(service.issueToken(user).value()).orElseThrow();

        assertTrue(service.isValidFor(claims, user));
        user.setPasswordHash("new-hash");
        assertFalse(service.isValidFor(claims, user));
    }

    @Test
    void forgedAndMalformedTokensAreRejected() {
        String token = service.issueToken(user).value();
        String[] parts = token.split("\\.");
        String payload = new String(Base64.getUrlDecoder().decode(parts[1])).replace("CITIZEN", "ADMIN");
        String forged = parts[0] + "." + Base64.getUrlEncoder().withoutPadding().encodeToString(payload.getBytes())
                + "." + parts[2];

        assertTrue(service.verify(token).isPresent());
        for (String invalid : List.of(forged, token + "x", parts[0] + "." + parts[1] + ".", "nonsense", "..", "")) {
            assertTrue(service.verify(invalid).isEmpty(), invalid);
        }
    }

    @Test
    void expiredTokensAreRejected() {
        ReflectionTestUtils.setField(service, "expirationSeconds", -1L);
        assertTrue(service.verify(service.issueToken(user).value()).isEmpty());
    }
}
