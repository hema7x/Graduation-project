package com.example.urban.service;

import com.example.urban.dto.GovernorateResponse;
import com.example.urban.entity.Governorate;
import com.example.urban.exception.HttpErrors;
import com.example.urban.mapper.GovernorateMapper;
import com.example.urban.repository.GovernorateRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@RequiredArgsConstructor
@Transactional(readOnly = true)
public class GovernorateService {

    private final GovernorateRepository governorateRepository;
    private final GovernorateMapper governorateMapper;

    public List<GovernorateResponse> getAllSortedByName() {
        return governorateRepository.findAll(Sort.by("nameEn"))
                .stream().map(governorateMapper::toResponse).toList();
    }

    public Governorate findGovernorate(Integer id) {
        return governorateRepository.findById(id)
                .orElseThrow(() -> HttpErrors.notFound("Governorate not found"));
    }
}
