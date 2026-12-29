package com.example.urban.controller;

import com.example.urban.dto.GovernorateResponse;
import com.example.urban.service.GovernorateService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/governorates")
@RequiredArgsConstructor
public class GovernorateController {

    private final GovernorateService governorateService;

    @GetMapping
    public List<GovernorateResponse> getGovernorates() {
        return governorateService.getAllSortedByName();
    }
}
