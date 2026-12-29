package com.example.urban.repository;

import com.example.urban.entity.ReportSupport;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ReportSupportRepository extends JpaRepository<ReportSupport, Long> {

    boolean existsByReport_IdAndCitizen_Id(Long reportId, Long citizenId);

    boolean existsByCitizen_IdAndReport_Governorate_Id(Long citizenId, Integer governorateId);
}
