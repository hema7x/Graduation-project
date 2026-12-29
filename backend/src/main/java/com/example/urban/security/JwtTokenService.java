package com.example.urban.security;

import com.example.urban.entity.User;
import jakarta.annotation.PostConstruct;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.env.Environment;
import org.springframework.core.env.Profiles;
import org.springframework.stereotype.Service;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.Base64;
import java.util.Optional;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

@Slf4j
@Service
@RequiredArgsConstructor
public class JwtTokenService {

    private static final String HMAC_ALGORITHM = "HmacSHA256";
    private static final String HEADER = "{\"alg\":\"HS256\",\"typ\":\"JWT\"}";
    private static final int MIN_SECRET_BYTES = 32;
    private static final Base64.Encoder URL_ENCODER = Base64.getUrlEncoder().withoutPadding();

    private final Environment environment;

    @Value("${app.jwt.secret:}")
    private String configuredSecret;

    @Value("${app.jwt.expiration-seconds:43200}")
    private long expirationSeconds;

    private SecretKeySpec signingKey;

    @PostConstruct
    void initialize() {
        byte[] keyBytes;
        if (configuredSecret == null || configuredSecret.isBlank()) {
            if (environment.acceptsProfiles(Profiles.of("prod"))) {
                throw new IllegalStateException("JWT_SECRET must be configured in production");
            }
            keyBytes = new byte[MIN_SECRET_BYTES];
            new SecureRandom().nextBytes(keyBytes);
            log.warn("JWT_SECRET is not configured; tokens will be invalidated when this instance restarts");
        } else {
            keyBytes = configuredSecret.getBytes(StandardCharsets.UTF_8);
            if (keyBytes.length < MIN_SECRET_BYTES) {
                throw new IllegalStateException("JWT_SECRET must contain at least 32 bytes");
            }
        }
        signingKey = new SecretKeySpec(keyBytes, HMAC_ALGORITHM);
        if (expirationSeconds < 60) {
            throw new IllegalStateException("JWT expiration must be at least 60 seconds");
        }
    }

    public IssuedToken issueToken(User user) {
        Instant now = Instant.now();
        Instant expiresAt = now.plusSeconds(expirationSeconds);
        String payload = """
                {"sub":"%d","role":"%s","pwd":"%s","iat":%d,"exp":%d}""".formatted(
                user.getId(), user.getRole(), passwordVersion(user), now.getEpochSecond(), expiresAt.getEpochSecond());
        String unsignedToken = encode(HEADER) + "." + encode(payload);
        return new IssuedToken(unsignedToken + "." + sign(unsignedToken), expiresAt);
    }

    /** Reads a token; empty when it is malformed, forged or expired. */
    public Optional<TokenClaims> verify(String token) {
        String[] parts = token.split("\\.", -1);
        if (parts.length != 3 || !isSigned(parts[0] + "." + parts[1], parts[2])) {
            return Optional.empty();
        }
        try {
            String payload = decode(parts[1]);
            if (!HEADER.equals(decode(parts[0]))
                    || Long.parseLong(readClaim(payload, "exp")) <= Instant.now().getEpochSecond()) {
                return Optional.empty();
            }
            return Optional.of(new TokenClaims(Long.parseLong(readClaim(payload, "sub")),
                    readClaim(payload, "role"), readClaim(payload, "pwd")));
        } catch (IllegalArgumentException exception) {
            return Optional.empty();
        }
    }

    /** True while the account is active and still has the role and password the token was issued for. */
    public boolean isValidFor(TokenClaims claims, User user) {
        return user.isActive()
                && user.getRole().name().equals(claims.role())
                && passwordVersion(user).equals(claims.passwordVersion());
    }

    /** Signs a value for uses other than access tokens; the purpose keeps the two from being interchangeable. */
    public String signFor(String purpose, String value) {
        return sign(purpose + ":" + value);
    }

    private String passwordVersion(User user) {
        return signFor("password-version", user.getPasswordHash());
    }

    private boolean isSigned(String value, String signature) {
        return MessageDigest.isEqual(sign(value).getBytes(StandardCharsets.UTF_8),
                signature.getBytes(StandardCharsets.UTF_8));
    }

    private String sign(String value) {
        try {
            Mac mac = Mac.getInstance(HMAC_ALGORITHM);
            mac.init(signingKey);
            return URL_ENCODER.encodeToString(mac.doFinal(value.getBytes(StandardCharsets.UTF_8)));
        } catch (GeneralSecurityException exception) {
            throw new IllegalStateException("Could not sign value", exception);
        }
    }

    private static String readClaim(String json, String name) {
        Matcher matcher = Pattern.compile("\"" + name + "\":\"?([^,}\"]+)").matcher(json);
        if (!matcher.find()) {
            throw new IllegalArgumentException("Missing JWT claim");
        }
        return matcher.group(1);
    }

    private static String encode(String value) {
        return URL_ENCODER.encodeToString(value.getBytes(StandardCharsets.UTF_8));
    }

    private static String decode(String value) {
        return new String(Base64.getUrlDecoder().decode(value), StandardCharsets.UTF_8);
    }

    public record IssuedToken(String value, Instant expiresAt) {
    }

    public record TokenClaims(Long userId, String role, String passwordVersion) {
    }
}
