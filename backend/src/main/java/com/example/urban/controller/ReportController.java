package com.example.urban.controller;

import com.example.urban.dto.ReportDto.ReportDetailsResponse;
import com.example.urban.dto.ReportDto.CreateReportRequest;
import com.example.urban.dto.ReportDto.ReportSummaryResponse;
import com.example.urban.dto.ReportDto.SubmitReportResponse;
import com.example.urban.dto.PageResponse;
import com.example.urban.enums.IssueType;
import com.example.urban.enums.ReportStatus;
import com.example.urban.service.ReportSubmissionService;
import com.example.urban.service.ReportService;
import com.example.urban.security.AuthenticatedUser;
import com.example.urban.util.PageUtils;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/reports")
@RequiredArgsConstructor
public class ReportController {

    private final ReportService reportService;
    private final ReportSubmissionService reportSubmissionService;

    @PostMapping(consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    public SubmitReportResponse submitReport(@AuthenticationPrincipal AuthenticatedUser principal,
                                             @Valid @RequestPart("data") CreateReportRequest request,
                                             @RequestPart("photo") MultipartFile photo) {
        return reportSubmissionService.submit(principal.id(), request, photo);
    }

    @GetMapping("/mine")
    public PageResponse<ReportSummaryResponse> searchMyReports(@AuthenticationPrincipal AuthenticatedUser principal,
                                                               @RequestParam(required = false) ReportStatus status,
                                                               @RequestParam(required = false) IssueType issueType,
                                                               @RequestParam(required = false) String search,
                                                               @RequestParam(defaultValue = "0") int page,
                                                               @RequestParam(defaultValue = "20") int size) {
        return reportService.searchCitizenReports(principal.id(), status, issueType, search, PageUtils.of(page, size));
    }

    @GetMapping("/{code}")
    public ReportDetailsResponse getDetails(@AuthenticationPrincipal AuthenticatedUser principal,
                                            @PathVariable String code) {
        return reportService.getDetails(principal.id(), code);
    }

}
