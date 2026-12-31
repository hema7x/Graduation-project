-- Whether a team is for workers or for maintenance staff. The teams that exist already are for maintenance.
ALTER TABLE maintenance_teams
    ADD COLUMN member_role ENUM ('ADMIN', 'CITIZEN', 'MAINTENANCE', 'WORKER') NOT NULL DEFAULT 'MAINTENANCE';
