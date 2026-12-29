-- Run once on databases that use the prod profile. The dev profile adds this by itself.
ALTER TABLE resolution_submissions ADD COLUMN ai_repair_score DECIMAL(4, 1) NULL;
