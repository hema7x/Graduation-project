package com.example.urban.service;

import jakarta.annotation.PreDestroy;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnExpression;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;
import software.amazon.awssdk.auth.credentials.AwsBasicCredentials;
import software.amazon.awssdk.auth.credentials.StaticCredentialsProvider;
import software.amazon.awssdk.core.checksums.RequestChecksumCalculation;
import software.amazon.awssdk.core.checksums.ResponseChecksumValidation;
import software.amazon.awssdk.core.exception.SdkException;
import software.amazon.awssdk.core.sync.RequestBody;
import software.amazon.awssdk.http.urlconnection.UrlConnectionHttpClient;
import software.amazon.awssdk.regions.Region;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.S3Configuration;
import software.amazon.awssdk.services.s3.model.NoSuchKeyException;

import java.io.IOException;
import java.net.URI;
import java.nio.file.Path;
import java.time.Duration;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Keeps photos in a private online bucket. It works with any S3-compatible service; the project uses Backblaze B2.
 * It is used only when its keys are set.
 */
@Slf4j
@Component
@ConditionalOnExpression("!'${app.photos.endpoint:}${app.photos.key-id:}'.isBlank()")
public class S3PhotoCloud implements PhotoCloud {

    private static final Duration TIME_LIMIT = Duration.ofSeconds(30);
    private static final Pattern BACKBLAZE_HOST = Pattern.compile("s3\\.([a-z0-9-]+)\\.backblazeb2\\.com");

    private final S3Client client;
    private final String bucket;

    public S3PhotoCloud(@Value("${app.photos.endpoint}") String endpoint,
                        @Value("${app.photos.bucket}") String bucket,
                        @Value("${app.photos.key-id}") String keyId,
                        @Value("${app.photos.application-key}") String applicationKey) {
        if (endpoint.isBlank() || bucket.isBlank() || keyId.isBlank() || applicationKey.isBlank()) {
            throw new IllegalStateException("Online photo storage needs PHOTOS_ENDPOINT, PHOTOS_BUCKET, "
                    + "PHOTOS_KEY_ID and PHOTOS_APPLICATION_KEY. Complete them, or leave all of them empty.");
        }
        this.bucket = bucket.trim();
        URI address = toAddress(endpoint);
        this.client = S3Client.builder()
                .endpointOverride(address)
                .region(Region.of(regionOf(address)))
                .credentialsProvider(StaticCredentialsProvider.create(
                        AwsBasicCredentials.create(keyId.trim(), applicationKey.trim())))
                // S3-compatible services may refuse chunked uploads and the newer checksums.
                .serviceConfiguration(S3Configuration.builder()
                        .pathStyleAccessEnabled(true).chunkedEncodingEnabled(false).build())
                .requestChecksumCalculation(RequestChecksumCalculation.WHEN_REQUIRED)
                .responseChecksumValidation(ResponseChecksumValidation.WHEN_REQUIRED)
                .overrideConfiguration(limits -> limits.apiCallTimeout(TIME_LIMIT))
                .httpClientBuilder(UrlConnectionHttpClient.builder())
                .build();
    }

    /** Backblaze shows the endpoint without "https://". */
    static URI toAddress(String endpoint) {
        String address = endpoint.trim();
        return URI.create(address.contains("://") ? address : "https://" + address);
    }

    /** The signature must name the region, which Backblaze writes in the endpoint. Others, like Cloudflare, take "auto". */
    static String regionOf(URI address) {
        Matcher backblaze = BACKBLAZE_HOST.matcher(String.valueOf(address.getHost()));
        return backblaze.matches() ? backblaze.group(1) : "auto";
    }

    /** Wrong keys should show up when the app starts, not when a citizen sends a photo. */
    @EventListener(ApplicationReadyEvent.class)
    public void checkConnection() {
        try {
            client.listObjectsV2(request -> request.bucket(bucket).maxKeys(1));
            log.info("Photos are stored in the online bucket {}", bucket);
        } catch (SdkException exception) {
            log.error("The online photo storage refused the connection, so photos cannot be saved. "
                    + "Check the PHOTOS_ values and the bucket name {}: {}", bucket, exception.getMessage());
        }
    }

    @Override
    public void upload(String fileName, String contentType, Path photo) throws IOException {
        try {
            client.putObject(request -> request.bucket(bucket).key(fileName).contentType(contentType),
                    RequestBody.fromFile(photo));
        } catch (SdkException exception) {
            throw new IOException("Could not upload a photo", exception);
        }
    }

    @Override
    public boolean download(String fileName, Path target) throws IOException {
        try {
            client.getObject(request -> request.bucket(bucket).key(fileName), target);
            return true;
        } catch (NoSuchKeyException exception) {
            return false;
        } catch (SdkException exception) {
            throw new IOException("Could not download a photo", exception);
        }
    }

    @Override
    public void delete(String fileName) throws IOException {
        try {
            client.deleteObject(request -> request.bucket(bucket).key(fileName));
        } catch (SdkException exception) {
            throw new IOException("Could not delete a photo", exception);
        }
    }

    @PreDestroy
    void close() {
        client.close();
    }
}
