package com.example.urban.enums;

import java.util.Arrays;
import java.util.Set;
import java.util.stream.Collectors;

public enum TaskTab {
    NEW(Set.of(ReportStatus.ASSIGNED)),
    IN_PROGRESS(Set.of(ReportStatus.IN_PROGRESS)),
    AWAITING_VERIFICATION(Set.of(
            ReportStatus.PENDING_VERIFICATION,
            ReportStatus.AWAITING_CONFIRMATION)),
    COMPLETED(Set.of(ReportStatus.RESOLVED));

    private final Set<ReportStatus> statuses;

    TaskTab(Set<ReportStatus> statuses) {
        this.statuses = Set.copyOf(statuses);
    }

    public Set<ReportStatus> statuses() {
        return statuses;
    }

    public static Set<ReportStatus> allStatuses() {
        return Arrays.stream(values())
                .flatMap(tab -> tab.statuses.stream())
                .collect(Collectors.toUnmodifiableSet());
    }
}
