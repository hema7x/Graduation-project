package com.example.urban.repository;

import java.time.LocalDateTime;

public interface ResolvedReportProjection {
    String getCode();
    String getIssueType();
    String getStreetOrLandmark();
    String getTeamName();
    LocalDateTime getResolvedAt();
    Integer getStars();
}
