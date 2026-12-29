package com.example.urban.repository;

import com.example.urban.enums.IssueType;

public record IssueTypeCount(IssueType issueType, Long count) {
}
