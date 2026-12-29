package com.example.urban.util;

import com.example.urban.exception.HttpErrors;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;

public final class PageUtils {

    private static final int MAX_PAGE_SIZE = 100;

    private PageUtils() {
    }

    public static Pageable of(int page, int size) {
        if (page < 0 || size < 1 || size > MAX_PAGE_SIZE) {
            throw HttpErrors.badRequest("Page must be non-negative and size must be between 1 and " + MAX_PAGE_SIZE);
        }
        return PageRequest.of(page, size);
    }
}
