package com.example.urban.entity;

import com.example.urban.enums.RepairCheck;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.hibernate.annotations.CreationTimestamp;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Entity
@Table(name = "resolution_submissions")
@Getter
@Setter
@NoArgsConstructor
public class ResolutionSubmission {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "assignment_id", nullable = false)
    private ReportAssignment assignment;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "submitted_by", nullable = false)
    private User submittedBy;

    @Column(name = "after_photo_url", length = 500, nullable = false)
    private String afterPhotoUrl;

    @Column(columnDefinition = "TEXT", nullable = false)
    private String note;

    @Column(name = "ai_change_score", precision = 4, scale = 1)
    private BigDecimal aiChangeScore;

    /** How much of the problem is gone, from 0 to 100. Null when the AI could not measure it. */
    @Column(name = "ai_repair_score", precision = 4, scale = 1)
    private BigDecimal aiRepairScore;

    /** Null when the AI service could not check the photos. */
    @Enumerated(EnumType.STRING)
    @Column(name = "ai_decision", length = 30)
    private RepairCheck aiDecision;

    @CreationTimestamp
    @Column(name = "submitted_at", nullable = false, updatable = false)
    private LocalDateTime submittedAt;
}
