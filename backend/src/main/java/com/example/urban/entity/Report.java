package com.example.urban.entity;

import com.example.urban.enums.AiVerdict;
import com.example.urban.enums.IssueType;
import com.example.urban.enums.Priority;
import com.example.urban.enums.ReportStatus;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.hibernate.annotations.Check;
import org.hibernate.annotations.CreationTimestamp;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Entity
@Table(name = "reports", indexes = {
        @Index(name = "idx_reports_status", columnList = "status"),
        @Index(name = "idx_reports_governorate_status_created",
                columnList = "governorate_id,status,created_at"),
        @Index(name = "idx_reports_citizen_created", columnList = "citizen_id,created_at")
})
@Getter
@Setter
@NoArgsConstructor
public class Report {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Version
    @Column(nullable = false)
    private Long version;

    @Column(length = 20, nullable = false, unique = true)
    private String code;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "citizen_id", nullable = false)
    private User citizen;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "governorate_id", nullable = false)
    private Governorate governorate;

    @Enumerated(EnumType.STRING)
    @Column(name = "issue_type", nullable = false)
    private IssueType issueType;

    @Column(length = 100, nullable = false)
    private String district;

    @Column(name = "street_or_landmark", nullable = false)
    private String streetOrLandmark;

    @Column(nullable = false)
    private Double latitude;

    @Column(nullable = false)
    private Double longitude;

    @Column(length = 150)
    private String title;

    @Column(columnDefinition = "TEXT")
    private String description;

    @Column(name = "photo_url", length = 500, nullable = false)
    private String photoUrl;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private ReportStatus status = ReportStatus.UNDER_REVIEW;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private Priority priority;

    @Column(name = "priority_score", precision = 4, scale = 1, nullable = false)
    private BigDecimal priorityScore;

    @Column(nullable = false)
    private Integer supporters = 1;

    @Column(name = "ai_detected_class", length = 50, nullable = false)
    private String aiDetectedClass;

    @Column(name = "ai_confidence", precision = 5, scale = 4, nullable = false)
    private BigDecimal aiConfidence;

    @Check(constraints = "ai_severity_score BETWEEN 0 AND 100")
    @Column(name = "ai_severity_score", nullable = false)
    private Integer aiSeverityScore;

    @Enumerated(EnumType.STRING)
    @Column(name = "ai_verdict", nullable = false)
    private AiVerdict aiVerdict;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private LocalDateTime createdAt;
}
