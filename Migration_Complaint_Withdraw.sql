-- A user can withdraw (delete) their own complaint; Admin still sees it. Safe to run more than once.
-- Run it on HouseofTutorDb BEFORE starting the updated API.

IF COL_LENGTH('dbo.Complaint', 'withdrawn_at') IS NULL
    ALTER TABLE dbo.[Complaint] ADD [withdrawn_at] datetime2(0) NULL;
GO
