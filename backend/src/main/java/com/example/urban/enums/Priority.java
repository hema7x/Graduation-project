package com.example.urban.enums;

public enum Priority {
    LOW,
    MEDIUM,
    HIGH;

    private static final double HIGH_SCORE = 58;
    private static final double MEDIUM_SCORE = 45;

    /** Bands match the worked examples in the AI service's priority/priority.py. */
    public static Priority fromScore(double score) {
        if (score >= HIGH_SCORE) return HIGH;
        return score >= MEDIUM_SCORE ? MEDIUM : LOW;
    }
}
