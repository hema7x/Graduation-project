package com.example.urban.service;

import com.example.urban.dto.AdminDto.AdminDashboardResponse;
import com.example.urban.dto.AdminDto.DailyCountResponse;
import com.example.urban.dto.MaintenanceDto.MaintenanceDashboardResponse;
import com.example.urban.dto.ReportDto.ReportSummaryResponse;
import com.example.urban.dto.UserDto.CitizenDashboardResponse;
import com.example.urban.dto.UserDto.GovernorateMonthlyStats;
import com.example.urban.entity.MaintenanceTeam;
import com.example.urban.entity.Report;
import com.example.urban.entity.ReportAssignment;
import com.example.urban.entity.User;
import com.example.urban.enums.AiVerdict;
import com.example.urban.enums.IssueType;
import com.example.urban.enums.ReportStatus;
import com.example.urban.enums.TaskTab;
import com.example.urban.exception.HttpErrors;
import com.example.urban.mapper.ReportMapper;
import com.example.urban.repository.CitizenConfirmationRepository;
import com.example.urban.repository.ReportAssignmentRepository;
import com.example.urban.repository.ReportRepository;
import com.example.urban.repository.StatusCount;
import com.example.urban.repository.StatusHistoryRepository;
import com.example.urban.util.RatingUtils;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.Arrays;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
@Transactional(readOnly = true)
public class DashboardService {

    private static final ZoneId CAIRO_ZONE = ZoneId.of("Africa/Cairo");
    private static final int DAYS_IN_CHART = 7;
    private static final Set<ReportStatus> CLOSED_STATUSES = Arrays.stream(ReportStatus.values())
            .filter(ReportStatus::isClosed).collect(Collectors.toUnmodifiableSet());

    private final UserLookupService userLookupService;
    private final ReportRepository reportRepository;
    private final ReportAssignmentRepository assignmentRepository;
    private final StatusHistoryRepository statusHistoryRepository;
    private final CitizenConfirmationRepository confirmationRepository;
    private final ReportMapper reportMapper;

    public CitizenDashboardResponse getCitizenDashboard(Long citizenId) {
        User citizen = userLookupService.getCitizen(citizenId);
        Map<ReportStatus, Long> byStatus = toStatusMap(reportRepository.countStatusesForCitizen(citizenId));
        ReportSummaryResponse pendingConfirmation = reportRepository
                .findFirstByCitizen_IdAndStatusOrderByCreatedAtDescIdDesc(
                        citizenId, ReportStatus.AWAITING_CONFIRMATION)
                .map(reportMapper::toSummary).orElse(null);

        return new CitizenDashboardResponse(
                citizen.getGovernorate().getNameEn(),
                getMonthlyStats(citizen.getGovernorate().getId()),
                total(byStatus),
                beingFixed(byStatus),
                byStatus.get(ReportStatus.AWAITING_CONFIRMATION),
                byStatus.get(ReportStatus.RESOLVED),
                byStatus,
                toSummaries(reportRepository.findTop5ByCitizen_IdOrderByCreatedAtDescIdDesc(citizenId)),
                pendingConfirmation);
    }

    public AdminDashboardResponse getAdminDashboard(Long adminId) {
        Integer governorateId = userLookupService.getReportManager(adminId).getGovernorate().getId();
        Map<ReportStatus, Long> byStatus = toStatusMap(reportRepository.countStatusesForGovernorate(governorateId));
        long closed = CLOSED_STATUSES.stream().mapToLong(byStatus::get).sum();

        return new AdminDashboardResponse(
                total(byStatus) - closed,
                byStatus.get(ReportStatus.UNDER_REVIEW),
                beingFixed(byStatus),
                byStatus.get(ReportStatus.PENDING_VERIFICATION),
                byStatus.get(ReportStatus.RESOLVED),
                reportRepository.countByGovernorate_IdAndAiVerdict(governorateId, AiVerdict.POSSIBLE_FAKE),
                countLastDays(governorateId),
                countByIssueType(governorateId),
                byStatus,
                toSummaries(reportRepository.findTop5ByGovernorate_IdAndStatusNotInOrderByPriorityScoreDescIdDesc(
                        governorateId, CLOSED_STATUSES)));
    }

    public MaintenanceDashboardResponse getMaintenanceDashboard(Long workerId) {
        MaintenanceTeam team = userLookupService.getMaintenanceWorker(workerId).getTeam();
        if (team == null) {
            throw HttpErrors.conflict("Maintenance worker has no team");
        }
        List<ReportAssignment> assignments = assignmentRepository.findCurrentByTeamId(team.getId());
        Map<ReportStatus, Long> byStatus = emptyCounts(ReportStatus.class);
        assignments.forEach(assignment -> byStatus.merge(assignment.getReport().getStatus(), 1L, Long::sum));

        return new MaintenanceDashboardResponse(
                team.getName(),
                byStatus.get(ReportStatus.ASSIGNED),
                byStatus.get(ReportStatus.IN_PROGRESS),
                byStatus.get(ReportStatus.PENDING_VERIFICATION) + byStatus.get(ReportStatus.AWAITING_CONFIRMATION),
                byStatus.get(ReportStatus.RESOLVED),
                RatingUtils.roundAverage(confirmationRepository.averageRatingByTeamId(team.getId())),
                toSummaries(findTodayTasks(assignments)));
    }

    /** This month's reports in the citizen's governorate. */
    private GovernorateMonthlyStats getMonthlyStats(Integer governorateId) {
        LocalDate firstOfMonth = LocalDate.now(CAIRO_ZONE).withDayOfMonth(1);
        Map<ReportStatus, Long> byStatus = toStatusMap(reportRepository.countStatusesForGovernorateBetween(
                governorateId, firstOfMonth.atStartOfDay(), firstOfMonth.plusMonths(1).atStartOfDay()));
        long total = total(byStatus);
        int resolvedPercent = total == 0 ? 0
                : (int) Math.round(byStatus.get(ReportStatus.RESOLVED) * 100.0 / total);
        return new GovernorateMonthlyStats(byStatus.get(ReportStatus.UNDER_REVIEW), beingFixed(byStatus),
                resolvedPercent);
    }

    /** New reports per day, oldest day first; days without reports count as 0. */
    private List<DailyCountResponse> countLastDays(Integer governorateId) {
        LocalDate today = LocalDate.now(CAIRO_ZONE);
        LocalDate firstDay = today.minusDays(DAYS_IN_CHART - 1);
        Map<LocalDate, Long> countByDay = reportRepository
                .findCreationTimesSince(governorateId, firstDay.atStartOfDay()).stream()
                .collect(Collectors.groupingBy(LocalDateTime::toLocalDate, Collectors.counting()));
        return firstDay.datesUntil(today.plusDays(1))
                .map(day -> new DailyCountResponse(day, countByDay.getOrDefault(day, 0L)))
                .toList();
    }

    private Map<IssueType, Long> countByIssueType(Integer governorateId) {
        Map<IssueType, Long> counts = emptyCounts(IssueType.class);
        reportRepository.countIssueTypesForGovernorate(governorateId)
                .forEach(row -> counts.put(row.issueType(), row.count()));
        return counts;
    }

    /** Tasks that were assigned today or whose status changed today. */
    private List<Report> findTodayTasks(List<ReportAssignment> assignments) {
        if (assignments.isEmpty()) {
            return List.of();
        }
        LocalDateTime startOfToday = LocalDate.now(CAIRO_ZONE).atStartOfDay();
        List<Long> reportIds = assignments.stream().map(assignment -> assignment.getReport().getId()).toList();
        Set<Long> changedToday = statusHistoryRepository.findReportIdsChangedSince(reportIds, startOfToday);
        Set<ReportStatus> taskStatuses = TaskTab.allStatuses();
        return assignments.stream()
                .filter(assignment -> !assignment.getAssignedAt().isBefore(startOfToday)
                        || changedToday.contains(assignment.getReport().getId()))
                .map(ReportAssignment::getReport)
                .filter(report -> taskStatuses.contains(report.getStatus()))
                .toList();
    }

    private List<ReportSummaryResponse> toSummaries(List<Report> reports) {
        return reports.stream().map(reportMapper::toSummary).toList();
    }

    private static Map<ReportStatus, Long> toStatusMap(List<StatusCount> rows) {
        Map<ReportStatus, Long> counts = emptyCounts(ReportStatus.class);
        rows.forEach(row -> counts.put(row.status(), row.count()));
        return counts;
    }

    private static <E extends Enum<E>> Map<E, Long> emptyCounts(Class<E> type) {
        return Arrays.stream(type.getEnumConstants())
                .collect(Collectors.toMap(Function.identity(), value -> 0L, Long::sum, () -> new EnumMap<>(type)));
    }

    private static long total(Map<ReportStatus, Long> byStatus) {
        return byStatus.values().stream().mapToLong(Long::longValue).sum();
    }

    private static long beingFixed(Map<ReportStatus, Long> byStatus) {
        return byStatus.get(ReportStatus.ASSIGNED) + byStatus.get(ReportStatus.IN_PROGRESS);
    }
}
