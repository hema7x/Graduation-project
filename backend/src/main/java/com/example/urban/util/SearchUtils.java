package com.example.urban.util;

import java.util.Locale;

public final class SearchUtils {

    private SearchUtils() {
    }

    /** Lower-cases a search term for the repository queries; blank means no filter. */
    public static String normalize(String search) {
        return search == null || search.isBlank() ? null : search.trim().toLowerCase(Locale.ROOT);
    }
}
