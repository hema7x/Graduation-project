package com.example.urban.repository;

import com.example.urban.entity.Report;
import com.example.urban.enums.AiVerdict;
import com.example.urban.enums.IssueType;
import com.example.urban.enums.Priority;
import com.example.urban.enums.ReportStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDateTime;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

/** Search terms must be lower-case; null means no filter. */
public interface ReportRepository extends JpaRepository<Report, Long> {

    Optional<Report> findByCode(String code);

    List<Report> findAllByOrderByCreatedAtDescIdDesc();

    @EntityGraph(attributePaths = "citizen")
    List<Report> findByCitizen_IdAndGovernorate_IdOrderByCreatedAtDescIdDesc(Long citizenId, Integer governorateId);

    @EntityGraph(attributePaths = "citizen")
    List<Report> findTop5ByCitizen_IdOrderByCreatedAtDescIdDesc(Long citizenId);

    @EntityGraph(attributePaths = "citizen")
    Optional<Report> findFirstByCitizen_IdAndStatusOrderByCreatedAtDescIdDesc(Long citizenId, ReportStatus status);

    @EntityGraph(attributePaths = "citizen")
    List<Report> findTop5ByGovernorate_IdAndStatusNotInOrderByPriorityScoreDescIdDesc(
            Integer governorateId, Collection<ReportStatus> excludedStatuses);

    long countByGovernorate_IdAndAiVerdict(Integer governorateId, AiVerdict verdict);

    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("update Report r set r.supporters = r.supporters + 1 where r.id = :id")
    void incrementSupporters(@Param("id") Long id);

    @Query("""
            select r from Report r join fetch r.citizen c
            where r.governorate.id = :governorateId
              and (:status is null or r.status = :status)
              and (:priority is null or r.priority = :priority)
              and (:verdict is null or r.aiVerdict = :verdict)
              and (:issueType is null or r.issueType = :issueType)
              and (:search is null
                   or lower(r.code) like concat('%', :search, '%')
                   or lower(r.title) like concat('%', :search, '%')
                   or lower(r.description) like concat('%', :search, '%')
                   or lower(r.district) like concat('%', :search, '%')
                   or lower(r.streetOrLandmark) like concat('%', :search, '%')
                   or lower(c.fullName) like concat('%', :search, '%'))
            order by r.createdAt desc, r.id desc
            """)
    Page<Report> searchForAdmin(@Param("governorateId") Integer governorateId,
                                @Param("status") ReportStatus status,
                                @Param("priority") Priority priority,
                                @Param("verdict") AiVerdict verdict,
                                @Param("issueType") IssueType issueType,
                                @Param("search") String search,
                                Pageable pageable);

    @Query("""
            select r from Report r join fetch r.citizen c
            where c.id = :citizenId
              and (:status is null or r.status = :status)
              and (:issueType is null or r.issueType = :issueType)
              and (:search is null
                   or lower(r.code) like concat('%', :search, '%')
                   or lower(r.streetOrLandmark) like concat('%', :search, '%')
                   or lower(r.district) like concat('%', :search, '%'))
            order by r.createdAt desc, r.id desc
            """)
    Page<Report> searchForCitizen(@Param("citizenId") Long citizenId,
                                  @Param("status") ReportStatus status,
                                  @Param("issueType") IssueType issueType,
                                  @Param("search") String search,
                                  Pageable pageable);

    @Query(value = """
            select r.code as code,
                   r.issue_type as issueType,
                   r.street_or_landmark as streetOrLandmark,
                   (select mt.name
                    from report_assignments ra
                    join maintenance_teams mt on mt.id = ra.team_id
                    where ra.report_id = r.id
                    order by ra.id desc limit 1) as teamName,
                   coalesce(
                       (select sh.changed_at from status_history sh
                        where sh.report_id = r.id and sh.new_status = 'RESOLVED'
                        order by sh.changed_at desc, sh.id desc limit 1),
                       (select cc.confirmed_at
                        from report_assignments ra
                        join resolution_submissions rs on rs.assignment_id = ra.id
                        join citizen_confirmations cc on cc.resolution_submission_id = rs.id
                        where ra.report_id = r.id
                        order by ra.id desc, rs.submitted_at desc, rs.id desc limit 1)
                   ) as resolvedAt,
                   (select cc.stars
                    from report_assignments ra
                    join resolution_submissions rs on rs.assignment_id = ra.id
                    join citizen_confirmations cc on cc.resolution_submission_id = rs.id
                    where ra.report_id = r.id
                    order by ra.id desc, rs.submitted_at desc, rs.id desc limit 1) as stars
            from reports r
            where r.governorate_id = :governorateId and r.status = 'RESOLVED'
            order by r.created_at desc, r.id desc
            """, countQuery = """
            select count(*) from reports
            where governorate_id = :governorateId and status = 'RESOLVED'
            """, nativeQuery = true)
    Page<ResolvedReportProjection> findResolvedByGovernorateId(
            @Param("governorateId") Integer governorateId, Pageable pageable);

    /** Reports not closed yet, of the same type, close enough to be the same problem. */
    @Query(value = """
            select * from reports r
            where r.status not in ('REJECTED', 'RESOLVED')
              and r.issue_type = :issueType
              and ST_Distance_Sphere(point(r.longitude, r.latitude), point(:longitude, :latitude)) <= :meters
            order by r.created_at desc
            limit 10
            """, nativeQuery = true)
    List<Report> findOpenNearby(@Param("issueType") String issueType,
                                @Param("longitude") double longitude,
                                @Param("latitude") double latitude,
                                @Param("meters") int meters);

    @Query(value = """
            select cast(coalesce(sum(r.supporters), 0) as signed) from reports r
            where r.status <> 'REJECTED'
              and r.created_at >= :since
              and r.issue_type = :issueType
              and ST_Distance_Sphere(point(r.longitude, r.latitude), point(:longitude, :latitude)) <= :meters
            """, nativeQuery = true)
    long countNearbySupportersSince(@Param("issueType") String issueType,
                                    @Param("since") LocalDateTime since,
                                    @Param("longitude") double longitude,
                                    @Param("latitude") double latitude,
                                    @Param("meters") int meters);

    @Query(value = """
            select count(*) from reports r
            where r.status <> 'REJECTED'
              and ST_Distance_Sphere(point(r.longitude, r.latitude), point(:longitude, :latitude)) <= :meters
            """, nativeQuery = true)
    long countNearby(@Param("longitude") double longitude,
                     @Param("latitude") double latitude,
                     @Param("meters") int meters);

    @Query("select r.createdAt from Report r where r.governorate.id = :governorateId and r.createdAt >= :from")
    List<LocalDateTime> findCreationTimesSince(@Param("governorateId") Integer governorateId,
                                               @Param("from") LocalDateTime from);

    @Query("""
            select new com.example.urban.repository.StatusCount(r.status, count(r)) from Report r
            where r.governorate.id = :governorateId
            group by r.status
            """)
    List<StatusCount> countStatusesForGovernorate(@Param("governorateId") Integer governorateId);

    @Query("""
            select new com.example.urban.repository.StatusCount(r.status, count(r)) from Report r
            where r.governorate.id = :governorateId and r.createdAt >= :from and r.createdAt < :to
            group by r.status
            """)
    List<StatusCount> countStatusesForGovernorateBetween(@Param("governorateId") Integer governorateId,
                                                         @Param("from") LocalDateTime from,
                                                         @Param("to") LocalDateTime to);

    @Query("""
            select new com.example.urban.repository.StatusCount(r.status, count(r)) from Report r
            where r.citizen.id = :citizenId
            group by r.status
            """)
    List<StatusCount> countStatusesForCitizen(@Param("citizenId") Long citizenId);

    @Query("""
            select new com.example.urban.repository.IssueTypeCount(r.issueType, count(r)) from Report r
            where r.governorate.id = :governorateId
            group by r.issueType
            """)
    List<IssueTypeCount> countIssueTypesForGovernorate(@Param("governorateId") Integer governorateId);

    @Query("""
            select new com.example.urban.repository.CitizenReportCount(r.citizen.id, count(r))
            from Report r
            where r.citizen.id in :citizenIds and r.governorate.id = :governorateId
            group by r.citizen.id
            """)
    List<CitizenReportCount> countReportsByCitizen(@Param("citizenIds") Collection<Long> citizenIds,
                                                   @Param("governorateId") Integer governorateId);
}
