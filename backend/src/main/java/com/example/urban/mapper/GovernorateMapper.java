package com.example.urban.mapper;

import com.example.urban.dto.GovernorateResponse;
import com.example.urban.entity.Governorate;
import org.springframework.stereotype.Component;

@Component
public class GovernorateMapper {

    public GovernorateResponse toResponse(Governorate governorate) {
        return new GovernorateResponse(governorate.getId(), governorate.getNameEn(), governorate.getNameAr());
    }
}
