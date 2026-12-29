package com.example.urban.entity;

import com.example.urban.enums.UserRole;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.hibernate.annotations.ColumnDefault;

import java.time.LocalDateTime;

@Entity
@Table(name = "users")
@Getter
@Setter
@NoArgsConstructor
public class User {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "full_name", length = 150, nullable = false)
    private String fullName;

    @Column(length = 50, unique = true, nullable = false)
    private String username;

    @Column(name = "national_id", length = 14, unique = true)
    private String nationalId;

    @Column(length = 254, nullable = false)
    private String email;

    @Column(length = 20, nullable = false)
    private String mobile;

    @Column(name = "password_hash", length = 255, nullable = false)
    private String passwordHash;

    @Enumerated(EnumType.STRING)
    @Column(name = "role", nullable = false, length = 20, columnDefinition = "varchar(20)")
    private UserRole role;

    @Column(nullable = false)
    @ColumnDefault("true")
    private boolean active = true;

    /** Null for accounts created before this column existed. */
    @Column(name = "created_at", updatable = false)
    private LocalDateTime createdAt;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "governorate_id", nullable = false)
    private Governorate governorate;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "team_id")
    private MaintenanceTeam team;

    public boolean isInGovernorate(Governorate other) {
        return governorate.getId().equals(other.getId());
    }

    public boolean isInTeam(MaintenanceTeam other) {
        return team != null && team.getId().equals(other.getId());
    }

    // Not @CreationTimestamp: it makes the column NOT NULL, which fails for existing accounts.
    @PrePersist
    void setCreationTime() {
        createdAt = LocalDateTime.now();
    }
}
