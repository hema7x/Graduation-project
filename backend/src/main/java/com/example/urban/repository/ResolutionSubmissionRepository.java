package com.example.urban.repository;

import com.example.urban.entity.ResolutionSubmission;
import com.example.urban.enums.RepairCheck;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.Optional;

public interface ResolutionSubmissionRepository extends JpaRepository<ResolutionSubmission, Long> {

    Optional<ResolutionSubmission> findFirstByAssignment_IdOrderByIdDesc(Long assignmentId);

    @EntityGraph(attributePaths = "assignment.report")
    Optional<ResolutionSubmission> findFirstByAssignment_Report_IdOrderByIdDesc(Long reportId);

    @Transactional
    @Modifying
    @Query("""
            update ResolutionSubmission s set s.aiDecision = :decision, s.aiChangeScore = :changeScore,
                s.aiRepairScore = :repairScore
            where s.id = :id
            """)
    void saveRepairCheck(@Param("id") Long id, @Param("decision") RepairCheck decision,
                         @Param("changeScore") BigDecimal changeScore,
                         @Param("repairScore") BigDecimal repairScore);
}
