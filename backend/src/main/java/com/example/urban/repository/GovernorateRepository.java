package com.example.urban.repository;

import com.example.urban.entity.Governorate;
import org.springframework.data.jpa.repository.JpaRepository;

public interface GovernorateRepository extends JpaRepository<Governorate, Integer> {
}
