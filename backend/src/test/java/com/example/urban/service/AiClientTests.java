package com.example.urban.service;

import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class AiClientTests {

    private HttpServer aiService;
    private String answer;

    @BeforeEach
    void startFakeAiService() throws IOException {
        aiService = HttpServer.create(new InetSocketAddress(InetAddress.getLoopbackAddress(), 0), 0);
        aiService.createContext("/ai/analyze-image", exchange -> {
            exchange.getRequestBody().readAllBytes();
            byte[] body = answer.getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "application/json");
            exchange.sendResponseHeaders(200, body.length);
            exchange.getResponseBody().write(body);
            exchange.close();
        });
        aiService.start();
    }

    @AfterEach
    void stopFakeAiService() {
        aiService.stop(0);
    }

    @Test
    void rejectedPhotoTellsTheCitizenWhy() {
        assertRejected("\"other_problem\"", "not one we handle");
        assertRejected("\"no_problem\"", "no problem in this photo");
        assertRejected("\"unclear\"", "photo is not clear");
        assertRejected("null", "photo is not clear");
    }

    @Test
    void mostConfidentProblemIsUsed() {
        answer = """
                {"rejection_reason": null, "detections": [
                  {"problem_type": "puddle", "confidence": 0.6, "severity_score": 60},
                  {"problem_type": "garbage", "confidence": 0.9, "severity_score": 90}]}""";
        assertThat(detect().problemType()).isEqualTo("garbage");
    }

    private void assertRejected(String reason, String message) {
        answer = "{\"detections\": [], \"rejection_reason\": " + reason + "}";
        assertThatThrownBy(this::detect).hasMessageContaining("422").hasMessageContaining(message);
    }

    private AiClient.Detection detect() {
        String url = "http://localhost:" + aiService.getAddress().getPort();
        return new AiClient(url).detectProblem(new byte[]{1}, "image/jpeg", 30, 31, "");
    }
}
