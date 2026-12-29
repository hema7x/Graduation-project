package com.example.urban.service;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.web.server.ResponseStatusException;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.HashMap;
import java.util.Map;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

class FileStorageServiceTests {

    @TempDir
    private Path folder;
    private FileStorageService storage;

    @BeforeEach
    void setUp() {
        storage = new FileStorageService(folder.resolve("uploads"), Optional.empty());
    }

    @Test
    void storesFindsAndDeletesAPhoto() throws IOException {
        byte[] png = png();
        String url = storage.store(photo("image/png", png));
        Path file = storage.findStoredFile(url).orElseThrow();
        assertArrayEquals(png, Files.readAllBytes(file));

        storage.delete(url);
        assertTrue(storage.findStoredFile(url).isEmpty());
    }

    @Test
    void aTemporaryPhotoIsGoneWhenTheWorkEnds() throws IOException {
        Path used = storage.withTemporaryFile(photo("image/png", png()), file -> {
            assertTrue(Files.exists(file));
            return file;
        });
        assertTrue(Files.notExists(used));
        assertThrows(IllegalStateException.class, () -> storage.withTemporaryFile(photo("image/png", png()), file -> {
            throw new IllegalStateException();
        }));
        try (var left = Files.list(folder.resolve("uploads"))) {
            assertEquals(0, left.count());
        }
    }

    @Test
    void photosLiveOnlineWhenThereIsACloud() throws IOException {
        FakeCloud cloud = new FakeCloud();
        FileStorageService online = new FileStorageService(folder.resolve("unused"), Optional.of(cloud));
        byte[] png = png();
        String url = online.store(photo("image/png", png));
        assertThat(cloud.photos).hasSize(1);

        Files.delete(online.findStoredFile(url).orElseThrow());
        assertArrayEquals(png, Files.readAllBytes(online.findStoredFile(url).orElseThrow()));

        online.delete(url);
        assertThat(cloud.photos).isEmpty();
        assertTrue(online.findStoredFile(url).isEmpty());

        cloud.broken = true;
        assertEquals(500, assertThrows(ResponseStatusException.class, () -> online.store(photo("image/png", png)))
                .getStatusCode().value());
        assertTrue(online.findStoredFile(url).isEmpty());
    }

    private static class FakeCloud implements PhotoCloud {

        private final Map<String, byte[]> photos = new HashMap<>();
        private boolean broken;

        @Override
        public void upload(String fileName, String contentType, Path photo) throws IOException {
            failWhenBroken();
            photos.put(fileName, Files.readAllBytes(photo));
        }

        @Override
        public boolean download(String fileName, Path target) throws IOException {
            failWhenBroken();
            if (photos.containsKey(fileName)) {
                Files.write(target, photos.get(fileName));
            }
            return photos.containsKey(fileName);
        }

        @Override
        public void delete(String fileName) {
            photos.remove(fileName);
        }

        private void failWhenBroken() throws IOException {
            if (broken) {
                throw new IOException("The cloud is down");
            }
        }
    }

    @Test
    void refusesFilesThatAreNotTheImageTheyClaimToBe() throws IOException {
        assertRefused(photo("image/png", "not an image".getBytes()));
        assertRefused(photo("image/jpeg", png()));
        assertRefused(photo("image/webp", png()));
        assertRefused(photo("image/png", new byte[0]));
        assertRefused(null);
    }

    @Test
    void neverLeavesTheUploadFolder() throws IOException {
        Path secret = Files.writeString(folder.resolve("secret.txt"), "secret");
        storage.delete("/uploads/../secret.txt");
        assertTrue(Files.exists(secret));
        assertTrue(storage.findStoredFile("/uploads/../secret.txt").isEmpty());
        assertTrue(storage.findStoredFile("/uploads/" + secret.toAbsolutePath()).isEmpty());
        assertTrue(storage.findStoredFile("/uploads/").isEmpty());
        assertTrue(storage.findStoredFile(null).isEmpty());
    }

    private void assertRefused(MockMultipartFile photo) {
        assertEquals(400, assertThrows(ResponseStatusException.class, () -> storage.store(photo))
                .getStatusCode().value());
    }

    private MockMultipartFile photo(String contentType, byte[] content) {
        return new MockMultipartFile("photo", "photo", contentType, content);
    }

    private byte[] png() throws IOException {
        ByteArrayOutputStream output = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(2, 2, BufferedImage.TYPE_INT_RGB), "png", output);
        return output.toByteArray();
    }

    @Test
    void photosStayInTheBackendFolderWhereverTheAppStarts() throws IOException {
        Path backend = Files.createDirectories(folder.resolve("backend"));
        Files.createFile(backend.resolve("pom.xml"));
        Path expected = backend.resolve("uploads");
        assertThat(FileStorageService.locate(Path.of("uploads"), folder)).isEqualTo(expected);
        assertThat(FileStorageService.locate(Path.of("uploads"), backend)).isEqualTo(expected);

        Path elsewhere = folder.resolve("photos").toAbsolutePath();
        assertThat(FileStorageService.locate(elsewhere, folder)).isEqualTo(elsewhere);
    }
}
