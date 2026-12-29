package com.example.urban.controller;

import com.example.urban.dto.ReportDto.AiAnalysisResponse;
import com.example.urban.security.AuthenticatedUser;
import com.example.urban.service.ImageAnalysisService;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.http.MediaType;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

@RestController
@Validated
@RequiredArgsConstructor
@RequestMapping("/api/ai")
public class AiController {

    private final ImageAnalysisService imageAnalysisService;

    @PostMapping(value = "/analyze-image", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public AiAnalysisResponse analyzeImage(@AuthenticationPrincipal AuthenticatedUser principal,
                                           @RequestPart("photo") MultipartFile photo,
                                           @RequestParam @DecimalMin("-90") @DecimalMax("90") double latitude,
                                           @RequestParam @DecimalMin("-180") @DecimalMax("180") double longitude,
                                           @RequestParam(defaultValue = "") @Size(max = 1000) String placeNote) {
        return imageAnalysisService.analyze(principal.id(), photo, latitude, longitude, placeNote);
    }
}
