-- Run once on databases that use the prod profile (ddl-auto=validate).
-- The dev profile creates these by itself.
ALTER TABLE users ADD COLUMN created_at DATETIME(6) NULL;

CREATE TABLE report_supports (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    report_id BIGINT NOT NULL,
    citizen_id BIGINT NOT NULL,
    created_at DATETIME(6) NOT NULL,
    CONSTRAINT uk_report_supports_report_citizen UNIQUE (report_id, citizen_id),
    CONSTRAINT fk_report_supports_report FOREIGN KEY (report_id) REFERENCES reports (id),
    CONSTRAINT fk_report_supports_citizen FOREIGN KEY (citizen_id) REFERENCES users (id)
);

-- Older databases made this column required, which blocked submitting a repair.
ALTER TABLE resolution_submissions MODIFY ai_change_score DECIMAL(4, 1) NULL;
