package com.example.urban.mapper;

import com.example.urban.dto.UserDto.NotificationResponse;
import com.example.urban.entity.Notification;
import com.example.urban.entity.Report;
import com.example.urban.entity.User;
import com.example.urban.enums.NotificationType;
import org.springframework.stereotype.Component;

@Component
public class NotificationMapper {

    public Notification toEntity(User recipient, Report report, NotificationType type, String message) {
        Notification notification = new Notification();
        notification.setUser(recipient);
        notification.setReport(report);
        notification.setType(type);
        notification.setMessage(message);
        return notification;
    }

    public NotificationResponse toResponse(Notification notification) {
        return new NotificationResponse(
                notification.getId(), notification.getType(), notification.getMessage(),
                notification.isRead(), notification.getReport().getId(),
                notification.getReport().getCode(), notification.getCreatedAt());
    }
}
