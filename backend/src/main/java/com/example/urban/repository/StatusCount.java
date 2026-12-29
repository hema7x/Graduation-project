package com.example.urban.repository;

import com.example.urban.enums.ReportStatus;

public record StatusCount(ReportStatus status, Long count) {
}
