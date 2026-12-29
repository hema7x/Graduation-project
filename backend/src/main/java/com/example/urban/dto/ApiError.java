package com.example.urban.dto;

import java.time.LocalDateTime;
import java.util.Map;

public record ApiError(
        int status,
        String message,
        Map<String, String> fieldErrors,
        LocalDateTime timestamp
) {
}
