package com.example.urban.repository;

import com.example.urban.entity.StatusHistory;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDateTime;
import java.util.Collection;
import java.util.List;
import java.util.Set;

public interface StatusHistoryRepository extends JpaRepository<StatusHistory, Long> {

    @EntityGraph(attributePaths = "changedBy")
    List<StatusHistory> findByReport_IdOrderByChangedAtAscIdAsc(Long reportId);

    @Query("""
            select distinct h.report.id from StatusHistory h
            where h.report.id in :reportIds and h.changedAt >= :from
            """)
    Set<Long> findReportIdsChangedSince(@Param("reportIds") Collection<Long> reportIds,
                                        @Param("from") LocalDateTime from);
}
