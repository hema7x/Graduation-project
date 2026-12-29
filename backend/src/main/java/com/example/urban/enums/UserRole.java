package com.example.urban.enums;

public enum UserRole {
    CITIZEN,
    ADMIN,
    /** Reviews reports like an admin, but cannot manage teams or accounts. */
    WORKER,
    /** Repairs the reports assigned to their team. */
    MAINTENANCE;

    public boolean canManageReports() {
        return this == ADMIN || this == WORKER;
    }
}
