package com.example.urban.repository;

import com.example.urban.entity.User;
import com.example.urban.enums.UserRole;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

/** Search terms must be lower-case; null means no filter. */
public interface UserRepository extends JpaRepository<User, Long> {

    Optional<User> findByUsername(String username);

    List<User> findByEmailIgnoreCaseAndActiveTrue(String email);

    List<User> findByTeam_IdAndActiveTrue(Long teamId);

    List<User> findByRoleInAndGovernorate_IdAndActiveTrue(Collection<UserRole> roles, Integer governorateId);

    boolean existsByUsername(String username);

    boolean existsByEmailIgnoreCase(String email);

    boolean existsByEmailIgnoreCaseAndIdNot(String email, Long id);

    boolean existsByNationalId(String nationalId);

    boolean existsByTeam_Id(Long teamId);

    long countByTeam_IdAndActiveTrue(Long teamId);

    @Query("""
            select u from User u join fetch u.governorate join fetch u.team t
            where t.id = :teamId
              and (:active is null or u.active = :active)
              and (:search is null
                   or lower(u.fullName) like concat('%', :search, '%')
                   or lower(u.username) like concat('%', :search, '%')
                   or lower(u.email) like concat('%', :search, '%'))
            order by u.fullName, u.id
            """)
    Page<User> searchTeamMembers(@Param("teamId") Long teamId,
                                 @Param("search") String search,
                                 @Param("active") Boolean active,
                                 Pageable pageable);

    /** The count query is written out because the generated one leaves out staff without a team. */
    @Query(value = """
            select u from User u join fetch u.governorate g left join fetch u.team t
            where u.role in :roles
              and (g.id = :governorateId or t.governorate.id = :governorateId)
              and (:search is null
                   or lower(u.fullName) like concat('%', :search, '%')
                   or lower(u.username) like concat('%', :search, '%')
                   or lower(u.mobile) like concat('%', :search, '%'))
            order by u.fullName, u.id
            """, countQuery = """
            select count(u) from User u left join u.team t
            where u.role in :roles
              and (u.governorate.id = :governorateId or t.governorate.id = :governorateId)
              and (:search is null
                   or lower(u.fullName) like concat('%', :search, '%')
                   or lower(u.username) like concat('%', :search, '%')
                   or lower(u.mobile) like concat('%', :search, '%'))
            """)
    Page<User> searchStaff(@Param("governorateId") Integer governorateId,
                           @Param("roles") Collection<UserRole> roles,
                           @Param("search") String search,
                           Pageable pageable);

    /** Citizens who live in the governorate, and anyone who reported or supported a problem in it. */
    @Query("""
            select u from User u join fetch u.governorate g
            where u.role = com.example.urban.enums.UserRole.CITIZEN
              and (g.id = :governorateId
                   or exists (select r.id from Report r
                              where r.citizen = u and r.governorate.id = :governorateId)
                   or exists (select s.id from ReportSupport s
                              where s.citizen = u and s.report.governorate.id = :governorateId))
              and (:active is null or u.active = :active)
              and (:search is null
                   or lower(u.fullName) like concat('%', :search, '%')
                   or lower(u.username) like concat('%', :search, '%')
                   or lower(u.mobile) like concat('%', :search, '%')
                   or lower(u.email) like concat('%', :search, '%'))
            order by u.fullName, u.id
            """)
    Page<User> searchCitizens(@Param("governorateId") Integer governorateId,
                              @Param("search") String search,
                              @Param("active") Boolean active,
                              Pageable pageable);
}
