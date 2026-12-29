-- Run once on databases that use the prod profile. The dev profile adds this by itself.
ALTER TABLE resolution_submissions ADD COLUMN ai_decision
    ENUM ('LOOKS_FIXED', 'NEEDS_REVIEW', 'PROBLEM_STILL_VISIBLE', 'SAME_PHOTO') NULL;
