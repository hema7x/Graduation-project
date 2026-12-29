package com.example.urban.entity;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.hibernate.annotations.Check;
import org.hibernate.annotations.CreationTimestamp;

import java.time.LocalDateTime;

@Entity
@Table(name = "citizen_confirmations")
@Getter
@Setter
@NoArgsConstructor
public class CitizenConfirmation {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @OneToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "resolution_submission_id", nullable = false, unique = true)
    private ResolutionSubmission resolutionSubmission;

    @Column(name = "is_confirmed", nullable = false)
    private boolean confirmed;

    @Check(constraints = "stars BETWEEN 1 AND 5")
    @Column(name = "stars")
    private Integer stars;

    @Column(length = 500)
    private String comment;

    @CreationTimestamp
    @Column(name = "confirmed_at", nullable = false, updatable = false)
    private LocalDateTime confirmedAt;
}