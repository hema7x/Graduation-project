package com.example.urban.service;

import com.example.urban.exception.HttpErrors;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;

import javax.imageio.ImageIO;
import javax.imageio.ImageReader;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.Arrays;
import java.util.Iterator;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Function;
import java.util.regex.Pattern;

/**
 * Saves and finds photos. The database stores only their public URL, "/uploads/{name}".
 * With a {@link PhotoCloud} the photos live online, and the folder only keeps copies of the ones in use,
 * because the AI service reads photos from disk. Without one, the folder is where they live.
 */
@Slf4j
@Service
public class FileStorageService {

    public static final String PUBLIC_PREFIX = "/uploads/";
    private static final long MAX_IMAGE_BYTES = 10L * 1024 * 1024;
    private static final long MAX_IMAGE_PIXELS = 25_000_000L;

    /** Only names this class gives; anything else is never looked up. */
    private static final Pattern FILE_NAME = Pattern.compile("[0-9a-f-]{36}\\.(jpg|png)");

    private final Path uploadFolder;
    private final Optional<PhotoCloud> cloud;

    private enum ImageType {
        JPEG("image/jpeg", "jpg"),
        PNG("image/png", "png");

        private final String contentType;
        private final String extension;

        ImageType(String contentType, String extension) {
            this.contentType = contentType;
            this.extension = extension;
        }

        private static ImageType fromContentType(String contentType) {
            return Arrays.stream(values())
                    .filter(type -> type.contentType.equalsIgnoreCase(contentType))
                    .findFirst()
                    .orElseThrow(() -> HttpErrors.badRequest("Only JPEG and PNG images are supported"));
        }
    }

    public FileStorageService(@Value("${app.upload-dir}") Path uploadFolder, Optional<PhotoCloud> cloud) {
        this.cloud = cloud;
        this.uploadFolder = cloud.isPresent()
                ? Path.of(System.getProperty("java.io.tmpdir"), "urban-photos").toAbsolutePath().normalize()
                : locate(uploadFolder, Path.of("").toAbsolutePath());
        try {
            Files.createDirectories(this.uploadFolder);
        } catch (IOException exception) {
            throw new IllegalStateException("Could not initialize image storage", exception);
        }
        log.info("{} {}", cloud.isPresent() ? "Copies of the online photos are kept in" : "Photos are stored in",
                this.uploadFolder);
    }

    /**
     * A relative folder always means one inside "backend", even when an IDE starts the app from the
     * project's main folder. Otherwise the app would look in an empty folder and show no photos.
     */
    static Path locate(Path uploadFolder, Path workingFolder) {
        Path backend = workingFolder.resolve("backend");
        boolean startedFromMainFolder = Files.isRegularFile(backend.resolve("pom.xml"));
        return (startedFromMainFolder ? backend : workingFolder).resolve(uploadFolder).normalize();
    }

    /** Saves a photo under a random name and returns its public URL. */
    public String store(MultipartFile photo) {
        ImageType type = validate(photo);
        Path file = saveToFolder(photo, type);
        String fileName = file.getFileName().toString();
        if (cloud.isPresent()) {
            try {
                cloud.get().upload(fileName, type.contentType, file);
            } catch (IOException exception) {
                deleteFromFolder(file);
                throw storageFailure(exception);
            }
        }
        return PUBLIC_PREFIX + fileName;
    }

    /** Gives {@code work} a photo on disk that exists only until it ends, and never goes online. */
    public <T> T withTemporaryFile(MultipartFile photo, Function<Path, T> work) {
        Path file = saveToFolder(photo, validate(photo));
        try {
            return work.apply(file);
        } finally {
            deleteFromFolder(file);
        }
    }

    private Path saveToFolder(MultipartFile photo, ImageType type) {
        Path file = uploadFolder.resolve(UUID.randomUUID() + "." + type.extension);
        try (InputStream input = photo.getInputStream()) {
            // The system may clean its temporary folder while the app is running.
            Files.createDirectories(uploadFolder);
            Files.copy(input, file);
            return file;
        } catch (IOException exception) {
            throw storageFailure(exception);
        }
    }

    private static ResponseStatusException storageFailure(IOException exception) {
        log.error("Could not store a photo", exception);
        return new ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR, "Could not store the uploaded image");
    }

    /** Refuses anything that is not a real JPEG or PNG photo of a reasonable size. */
    public void ensureValid(MultipartFile photo) {
        validate(photo);
    }

    public void delete(String publicUrl) {
        toFileName(publicUrl).ifPresent(fileName -> {
            deleteFromFolder(uploadFolder.resolve(fileName));
            cloud.ifPresent(online -> {
                try {
                    online.delete(fileName);
                } catch (IOException exception) {
                    log.warn("Could not delete the online photo {}", fileName, exception);
                }
            });
        });
    }

    /** Finds the photo behind a public URL, bringing it from the online storage when it is not here. */
    public Optional<Path> findStoredFile(String publicUrl) {
        return toFileName(publicUrl).flatMap(fileName -> {
            Path file = uploadFolder.resolve(fileName);
            return Files.isRegularFile(file) || bringFromCloud(fileName, file) ? Optional.of(file) : Optional.empty();
        });
    }

    /** Downloads under another name first, so nobody reads a photo that is not complete yet. */
    private boolean bringFromCloud(String fileName, Path file) {
        if (cloud.isEmpty()) {
            return false;
        }
        Path incomplete = uploadFolder.resolve(UUID.randomUUID() + ".part");
        try {
            Files.createDirectories(uploadFolder);
            if (!cloud.get().download(fileName, incomplete)) {
                return false;
            }
            Files.move(incomplete, file, StandardCopyOption.REPLACE_EXISTING);
            return true;
        } catch (IOException exception) {
            log.warn("Could not bring the online photo {}", fileName, exception);
            return Files.isRegularFile(file);
        } finally {
            deleteFromFolder(incomplete);
        }
    }

    private static Optional<String> toFileName(String publicUrl) {
        return Optional.ofNullable(publicUrl)
                .filter(url -> url.startsWith(PUBLIC_PREFIX))
                .map(url -> url.substring(PUBLIC_PREFIX.length()))
                .filter(name -> FILE_NAME.matcher(name).matches());
    }

    private static void deleteFromFolder(Path file) {
        try {
            Files.deleteIfExists(file);
        } catch (IOException exception) {
            log.warn("Could not delete photo {}", file, exception);
        }
    }

    /** The folder as a location Spring can serve files from. */
    public String getResourceLocation() {
        return uploadFolder.toUri().toString();
    }

    private ImageType validate(MultipartFile photo) {
        if (photo == null || photo.isEmpty()) {
            throw HttpErrors.badRequest("A photo is required");
        }
        if (photo.getSize() > MAX_IMAGE_BYTES) {
            throw new ResponseStatusException(HttpStatus.CONTENT_TOO_LARGE, "The image must not exceed 10 MB");
        }
        ImageType type = ImageType.fromContentType(photo.getContentType());
        validateContent(photo, type);
        return type;
    }

    /** Reads the image header, so a renamed file or a decompression bomb is refused without decoding it. */
    private void validateContent(MultipartFile photo, ImageType expectedType) {
        try (InputStream stream = photo.getInputStream(); var input = ImageIO.createImageInputStream(stream)) {
            Iterator<ImageReader> readers = ImageIO.getImageReaders(input);
            if (!readers.hasNext()) {
                throw HttpErrors.badRequest("The uploaded file is not a valid image");
            }
            ImageReader reader = readers.next();
            try {
                if (!reader.getFormatName().equalsIgnoreCase(expectedType.name())) {
                    throw HttpErrors.badRequest("The image content does not match its content type");
                }
                reader.setInput(input, true, true);
                if ((long) reader.getWidth(0) * reader.getHeight(0) > MAX_IMAGE_PIXELS) {
                    throw HttpErrors.badRequest("The image dimensions are too large");
                }
            } finally {
                reader.dispose();
            }
        } catch (IOException exception) {
            throw HttpErrors.badRequest("Could not read the uploaded image");
        }
    }
}
