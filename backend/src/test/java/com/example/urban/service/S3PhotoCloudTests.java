package com.example.urban.service;

import org.junit.jupiter.api.Test;

import java.net.URI;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

class S3PhotoCloudTests {

    @Test
    void readsTheBackblazeRegionFromTheEndpoint() {
        URI address = S3PhotoCloud.toAddress(" s3.us-east-005.backblazeb2.com ");
        assertEquals(URI.create("https://s3.us-east-005.backblazeb2.com"), address);
        assertEquals("us-east-005", S3PhotoCloud.regionOf(address));
        assertEquals("auto", S3PhotoCloud.regionOf(S3PhotoCloud.toAddress("https://account.r2.cloudflarestorage.com")));
    }

    @Test
    void refusesToStartWithHalfOfTheKeys() {
        assertThrows(IllegalStateException.class,
                () -> new S3PhotoCloud("s3.us-east-005.backblazeb2.com", "photos", "key", " "));
    }
}
