package com.example.urban.service;

import com.example.urban.dto.UserDto.NotificationResponse;
import com.example.urban.entity.MaintenanceTeam;
import com.example.urban.entity.Notification;
import com.example.urban.entity.Report;
import com.example.urban.entity.User;
import com.example.urban.enums.NotificationType;
import com.example.urban.enums.UserRole;
import com.example.urban.exception.HttpErrors;
import com.example.urban.mapper.NotificationMapper;
import com.example.urban.repository.NotificationRepository;
import com.example.urban.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Set;

@Service
@RequiredArgsConstructor
public class NotificationService {

    private static final Set<UserRole> REPORT_MANAGERS = Set.of(UserRole.ADMIN, UserRole.WORKER);

    private final NotificationRepository notificationRepository;
    private final UserRepository userRepository;
    private final NotificationMapper notificationMapper;

    @Transactional
    public void notifyCitizen(Report report, NotificationType type, String message) {
        notifyAll(List.of(report.getCitizen()), report, type, message);
    }

    @Transactional
    public void notifyAdmins(Report report, NotificationType type, String message) {
        notifyAll(userRepository.findByRoleInAndGovernorate_IdAndActiveTrue(
                REPORT_MANAGERS, report.getGovernorate().getId()), report, type, message);
    }

    @Transactional
    public void notifyTeam(MaintenanceTeam team, Report report, NotificationType type, String message) {
        notifyAll(userRepository.findByTeam_IdAndActiveTrue(team.getId()), report, type, message);
    }

    /** Tells everyone in the team except the person who did the work. */
    @Transactional
    public void notifyTeammates(User worker, Report report, NotificationType type, String message) {
        List<User> teammates = userRepository.findByTeam_IdAndActiveTrue(worker.getTeam().getId()).stream()
                .filter(member -> !member.getId().equals(worker.getId()))
                .toList();
        notifyAll(teammates, report, type, message);
    }

    @Transactional(readOnly = true)
    public List<NotificationResponse> getLatest(Long userId) {
        return notificationRepository.findTop50ByUser_IdOrderByCreatedAtDescIdDesc(userId)
                .stream().map(notificationMapper::toResponse).toList();
    }

    @Transactional(readOnly = true)
    public long countUnread(Long userId) {
        return notificationRepository.countByUser_IdAndReadFalse(userId);
    }

    @Transactional
    public NotificationResponse markAsRead(Long userId, Long notificationId) {
        Notification notification = notificationRepository.findByIdAndUser_Id(notificationId, userId)
                .orElseThrow(() -> HttpErrors.notFound("Notification not found"));
        notification.setRead(true);
        return notificationMapper.toResponse(notification);
    }

    @Transactional
    public int markAllAsRead(Long userId) {
        return notificationRepository.markAllAsRead(userId);
    }

    private void notifyAll(List<User> recipients, Report report, NotificationType type, String message) {
        notificationRepository.saveAll(recipients.stream()
                .map(recipient -> notificationMapper.toEntity(recipient, report, type, message))
                .toList());
    }
}
