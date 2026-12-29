package com.example.urban.enums;

public enum ReportStatus {
    UNDER_REVIEW,
    ASSIGNED,
    IN_PROGRESS,
    PENDING_VERIFICATION,
    AWAITING_CONFIRMATION,
    RESOLVED,
    RETURNED_TO_ADMIN,
    REJECTED;

    public boolean isAwaitingReview() {
        return this == UNDER_REVIEW || this == RETURNED_TO_ADMIN;
    }

    public boolean isClosed() {
        return this == RESOLVED || this == REJECTED;
    }
}
