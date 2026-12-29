package com.example.urban.repository;

import com.example.urban.entity.MaintenanceTeam;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface MaintenanceTeamRepository extends JpaRepository<MaintenanceTeam, Long> {

    List<MaintenanceTeam> findByGovernorate_IdOrderByNameAsc(Integer governorateId);

    boolean existsByGovernorate_IdAndNameIgnoreCase(Integer governorateId, String name);

    boolean existsByGovernorate_IdAndNameIgnoreCaseAndIdNot(Integer governorateId, String name, Long id);
}
