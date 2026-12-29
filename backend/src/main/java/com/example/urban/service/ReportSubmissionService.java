package com.example.urban.service;

import com.example.urban.dto.ReportDto.AiAnalysisResponse;
import com.example.urban.dto.ReportDto.CreateReportRequest;
import com.example.urban.dto.ReportDto.SubmitReportResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

/** Turns an analyzed photo into a new report, or into support for the report it duplicates. */
@Service
@RequiredArgsConstructor
public class ReportSubmissionService {

    private final ImageAnalysisService imageAnalysisService;
    private final FileStorageService fileStorageService;
    private final ReportService reportService;

    public SubmitReportResponse submit(Long citizenId, CreateReportRequest request, MultipartFile photo) {
        AiAnalysisResponse analysis = imageAnalysisService.consume(
                citizenId, request.analysisId(), photo, request.latitude(), request.longitude());
        if (analysis.duplicate()) {
            return reportService.supportReport(citizenId, analysis);
        }
        String photoUrl = fileStorageService.store(photo);
        try {
            return reportService.createReport(citizenId, request, photoUrl, analysis);
        } catch (RuntimeException exception) {
            fileStorageService.delete(photoUrl);
            throw exception;
        }
    }
}
