package com.example.urban.repository;

import com.example.urban.entity.CitizenConfirmation;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Optional;

public interface CitizenConfirmationRepository extends JpaRepository<CitizenConfirmation, Long> {

    Optional<CitizenConfirmation> findByResolutionSubmission_Id(Long submissionId);

    boolean existsByResolutionSubmission_Id(Long submissionId);

    @Query("""
            select avg(c.stars) from CitizenConfirmation c
            where c.resolutionSubmission.assignment.team.id = :teamId and c.confirmed = true and c.stars is not null
            """)
    Double averageRatingByTeamId(@Param("teamId") Long teamId);

    @Query("""
            select count(c) from CitizenConfirmation c
            where c.resolutionSubmission.assignment.team.id = :teamId and c.confirmed = true and c.stars is not null
            """)
    long countRatingsByTeamId(@Param("teamId") Long teamId);
}
