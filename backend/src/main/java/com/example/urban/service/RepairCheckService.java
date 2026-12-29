package com.example.urban.service;

import com.example.urban.dto.MaintenanceDto.RepairCheckResponse;
import com.example.urban.entity.ResolutionSubmission;
import com.example.urban.exception.HttpErrors;
import com.example.urban.repository.ResolutionSubmissionRepository;
import com.example.urban.service.AiClient.RepairComparison;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.nio.file.Path;
import java.util.Optional;

/**
 * Asks the AI service to compare the photos before and after a repair. The opinion of a submitted repair
 * is saved after the repair itself, so an AI problem never blocks the maintenance team
 * and no database connection is held while the AI works.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class RepairCheckService {

    private final ResolutionSubmissionRepository resolutionRepository;
    private final FileStorageService fileStorageService;
    private final AiClient aiClient;

    public RepairCheckResponse checkBeforeSubmit(String beforePhotoUrl, MultipartFile afterPhoto) {
        Path before = fileStorageService.findStoredFile(beforePhotoUrl)
                .orElseThrow(() -> HttpErrors.notFound("The photo of this report was not found"));
        RepairComparison comparison = fileStorageService.withTemporaryFile(afterPhoto,
                after -> aiClient.compareRepair(before, after));
        return new RepairCheckResponse(comparison.decision(), comparison.repairScore());
    }

    public void checkLatestRepair(Long reportId) {
        try {
            resolutionRepository.findFirstByAssignment_Report_IdOrderByIdDesc(reportId)
                    .ifPresent(this::comparePhotos);
        } catch (RuntimeException exception) {
            log.warn("Repair check for report id {} was skipped: {}", reportId, exception.getMessage());
        }
    }

    private void comparePhotos(ResolutionSubmission submission) {
        Optional<Path> before = fileStorageService.findStoredFile(
                submission.getAssignment().getReport().getPhotoUrl());
        Optional<Path> after = fileStorageService.findStoredFile(submission.getAfterPhotoUrl());
        if (before.isEmpty() || after.isEmpty()) {
            log.warn("Repair check for submission {} was skipped: a stored photo is missing", submission.getId());
            return;
        }
        RepairComparison comparison = aiClient.compareRepair(before.get(), after.get());
        resolutionRepository.saveRepairCheck(submission.getId(), comparison.decision(),
                comparison.changeScore(), comparison.repairScore());
    }
}
