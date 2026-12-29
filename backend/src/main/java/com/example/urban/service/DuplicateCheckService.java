package com.example.urban.service;

import com.example.urban.entity.Report;
import com.example.urban.repository.ReportRepository;
import com.example.urban.service.AiClient.Detection;
import com.example.urban.service.AiClient.DuplicateDecision;
import com.example.urban.service.AiClient.LocatedPhoto;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;

import java.nio.file.Path;
import java.util.List;
import java.util.Optional;

/** Finds an open report of the same problem close to a new photo. */
@Slf4j
@Service
@RequiredArgsConstructor
public class DuplicateCheckService {

    private static final int SEARCH_RADIUS_METERS = 50;
    private static final DuplicateMatch NO_MATCH = new DuplicateMatch(null, false);

    private final ReportRepository reportRepository;
    private final FileStorageService fileStorageService;
    private final AiClient aiClient;

    /** {@code originalReportId} is null unless the AI is sure; {@code possible} means it was not sure. */
    public record DuplicateMatch(Long originalReportId, boolean possible) {

        public boolean isConfirmed() {
            return originalReportId != null;
        }
    }

    public DuplicateMatch findDuplicate(MultipartFile photo, double latitude, double longitude, Detection detection) {
        List<Report> candidates = reportRepository.findOpenNearby(
                detection.issueType().name(), longitude, latitude, SEARCH_RADIUS_METERS);
        if (candidates.isEmpty()) {
            return NO_MATCH;
        }
        return fileStorageService.withTemporaryFile(photo, path -> compareWithCandidates(
                new LocatedPhoto(path.toString(), latitude, longitude, detection.problemType()), candidates));
    }

    private DuplicateMatch compareWithCandidates(LocatedPhoto newPhoto, List<Report> candidates) {
        boolean possible = false;
        for (Report candidate : candidates) {
            DuplicateDecision decision = compare(newPhoto, candidate);
            if (decision == DuplicateDecision.CONFIRMED) {
                return new DuplicateMatch(candidate.getId(), possible);
            }
            possible |= decision == DuplicateDecision.POSSIBLE;
        }
        return new DuplicateMatch(null, possible);
    }

    /** One missing or unreadable stored photo must not stop citizens from reporting. */
    private DuplicateDecision compare(LocatedPhoto newPhoto, Report candidate) {
        Optional<Path> candidatePath = fileStorageService.findStoredFile(candidate.getPhotoUrl());
        if (candidatePath.isEmpty()) {
            log.warn("Duplicate check skipped report {}: its photo is missing", candidate.getCode());
            return DuplicateDecision.NOT_DUPLICATE;
        }
        try {
            return aiClient.compareReports(newPhoto, new LocatedPhoto(candidatePath.get().toString(),
                    candidate.getLatitude(), candidate.getLongitude(), newPhoto.problemType()));
        } catch (ResponseStatusException exception) {
            log.warn("Duplicate check against report {} failed: {}", candidate.getCode(), exception.getReason());
            return DuplicateDecision.NOT_DUPLICATE;
        }
    }
}
