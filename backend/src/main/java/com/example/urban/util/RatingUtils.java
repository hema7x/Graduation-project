package com.example.urban.util;

public final class RatingUtils {

    private RatingUtils() {
    }

    /** Rounds an average rating to one decimal; null means there are no ratings yet. */
    public static Double roundAverage(Double average) {
        return average == null ? null : Math.round(average * 10.0) / 10.0;
    }
}
