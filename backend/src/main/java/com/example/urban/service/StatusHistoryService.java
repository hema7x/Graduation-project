package com.example.urban.service;

import com.example.urban.entity.Report;
import com.example.urban.entity.StatusHistory;
import com.example.urban.entity.User;
import com.example.urban.enums.ReportStatus;
import com.example.urban.repository.StatusHistoryRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class StatusHistoryService {

    private static final int MAX_NOTE_LENGTH = 255;

    private final StatusHistoryRepository statusHistoryRepository;

    /** The only way a report's status should change, so the timeline never misses a step. */
    @Transactional
    public void changeStatus(Report report, ReportStatus newStatus, User changedBy, String note) {
        report.setStatus(newStatus);

        StatusHistory entry = new StatusHistory();
        entry.setReport(report);
        entry.setNewStatus(newStatus);
        entry.setChangedBy(changedBy);
        entry.setNote(shorten(note));
        statusHistoryRepository.save(entry);
    }

    private String shorten(String note) {
        return note == null || note.length() <= MAX_NOTE_LENGTH ? note : note.substring(0, MAX_NOTE_LENGTH);
    }
}
