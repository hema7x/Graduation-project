package com.example.urban.controller;

import com.example.urban.dto.UserDto.NotificationResponse;
import com.example.urban.service.NotificationService;
import com.example.urban.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.security.core.annotation.AuthenticationPrincipal;

import java.util.List;

@RestController
@RequestMapping("/api/notifications")
@RequiredArgsConstructor
public class NotificationController {

    private final NotificationService notificationService;

    @GetMapping
    public List<NotificationResponse> getNotifications(@AuthenticationPrincipal AuthenticatedUser principal) {
        return notificationService.getLatest(principal.id());
    }

    @GetMapping("/unread-count")
    public long getUnreadCount(@AuthenticationPrincipal AuthenticatedUser principal) {
        return notificationService.countUnread(principal.id());
    }

    @PatchMapping("/{notificationId}/read")
    public NotificationResponse markAsRead(@AuthenticationPrincipal AuthenticatedUser principal,
                                           @PathVariable("notificationId") Long notificationId) {
        return notificationService.markAsRead(principal.id(), notificationId);
    }

    @PatchMapping("/read-all")
    public int markAllAsRead(@AuthenticationPrincipal AuthenticatedUser principal) {
        return notificationService.markAllAsRead(principal.id());
    }
}
