package com.example.urban.service;

import com.example.urban.dto.UserDto.ResetPasswordRequest;
import com.example.urban.entity.User;
import com.example.urban.exception.HttpErrors;
import com.example.urban.repository.UserRepository;
import com.example.urban.security.JwtTokenService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.env.Environment;
import org.springframework.core.env.Profiles;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Emails password reset links. The link's signature covers the current password hash,
 * so it stops working once the password changes and no token table is needed.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class PasswordResetService {

    private static final Duration LINK_LIFETIME = Duration.ofMinutes(30);
    private static final Duration RESEND_DELAY = Duration.ofMinutes(1);

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtTokenService tokenService;
    private final ObjectProvider<JavaMailSender> mailSender;
    private final Environment environment;
    private final Map<Long, Instant> lastSent = new ConcurrentHashMap<>();

    @Value("${app.frontend-url}")
    private String frontendUrl;

    @Value("${app.mail.from}")
    private String mailFrom;

    /** Never reveals whether the email belongs to an account. */
    public void sendResetLink(String email) {
        Instant now = Instant.now();
        lastSent.values().removeIf(sent -> sent.isBefore(now.minus(RESEND_DELAY)));
        for (User user : userRepository.findByEmailIgnoreCaseAndActiveTrue(email.trim())) {
            if (lastSent.putIfAbsent(user.getId(), now) != null) continue;
            String link = frontendUrl + "/reset-password#" + createResetToken(user, now.plus(LINK_LIFETIME));
            String recipient = user.getEmail();
            String username = user.getUsername();
            // Sent off the request thread so response time does not reveal that the account exists.
            Thread.startVirtualThread(() -> sendEmail(recipient, username, link));
        }
    }

    @Transactional
    public void resetPassword(ResetPasswordRequest request) {
        if (!request.newPassword().equals(request.confirmPassword())) {
            throw HttpErrors.badRequest("Passwords do not match");
        }
        User user = findUserByToken(request.token());
        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
    }

    String createResetToken(User user, Instant expiresAt) {
        long expiry = expiresAt.getEpochSecond();
        return user.getId() + "." + expiry + "." + signLink(user, expiry);
    }

    private User findUserByToken(String token) {
        String[] parts = token.split("\\.", -1);
        if (parts.length != 3) throw invalidLink();
        long userId;
        long expiry;
        try {
            userId = Long.parseLong(parts[0]);
            expiry = Long.parseLong(parts[1]);
        } catch (NumberFormatException exception) {
            throw invalidLink();
        }
        if (expiry <= Instant.now().getEpochSecond()) throw invalidLink();
        return userRepository.findById(userId)
                .filter(User::isActive)
                .filter(user -> MessageDigest.isEqual(
                        signLink(user, expiry).getBytes(StandardCharsets.UTF_8),
                        parts[2].getBytes(StandardCharsets.UTF_8)))
                .orElseThrow(this::invalidLink);
    }

    private String signLink(User user, long expiry) {
        return tokenService.signFor("password-reset",
                user.getId() + ":" + expiry + ":" + user.getEmail() + ":" + user.getPasswordHash());
    }

    private ResponseStatusException invalidLink() {
        return HttpErrors.badRequest("Reset link is invalid or expired");
    }

    private void sendEmail(String recipient, String username, String link) {
        JavaMailSender sender = mailSender.getIfAvailable();
        if (sender == null) {
            if (environment.acceptsProfiles(Profiles.of("prod"))) {
                log.error("Password reset email not sent: spring.mail.host is not configured");
            } else {
                log.warn("Mail is not configured. Password reset link for {}: {}", username, link);
            }
            return;
        }
        SimpleMailMessage message = new SimpleMailMessage();
        message.setFrom(mailFrom);
        message.setTo(recipient);
        message.setSubject("Urban AI - إعادة تعيين كلمة السر / Reset your password");
        message.setText("""
                أهلاً %1$s،
                افتح اللينك ده عشان تختار كلمة سر جديدة. اللينك صالح 30 دقيقة ولمرة واحدة.
                لو مش إنت اللي طلبت ده، تجاهل الرسالة.

                Hello %1$s,
                Open this link to choose a new password. It works once, for 30 minutes.
                If you did not ask for this, ignore this email.

                %2$s
                """.formatted(username, link));
        try {
            sender.send(message);
        } catch (RuntimeException exception) {
            log.error("Could not send password reset email", exception);
        }
    }
}
