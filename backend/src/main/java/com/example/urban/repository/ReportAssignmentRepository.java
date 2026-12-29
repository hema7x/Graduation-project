package com.example.urban.repository;

import com.example.urban.entity.ReportAssignment;
import com.example.urban.enums.ReportStatus;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface ReportAssignmentRepository extends JpaRepository<ReportAssignment, Long> {

    @Query("""
            select a from ReportAssignment a
            join fetch a.report r
            join fetch r.citizen
            where a.team.id = :teamId
              and a.id = (select max(a2.id) from ReportAssignment a2 where a2.report = a.report)
            order by a.id desc
            """)
    List<ReportAssignment> findCurrentByTeamId(@Param("teamId") Long teamId);

    @Query("""
            select count(a) from ReportAssignment a
            where a.team.id = :teamId
              and a.report.status in :statuses
              and a.id = (select max(a2.id) from ReportAssignment a2 where a2.report = a.report)
            """)
    long countCurrentByTeamIdAndStatuses(@Param("teamId") Long teamId,
                                         @Param("statuses") Collection<ReportStatus> statuses);

    Optional<ReportAssignment> findFirstByReport_IdOrderByIdDesc(Long reportId);

    boolean existsByTeam_Id(Long teamId);
}
