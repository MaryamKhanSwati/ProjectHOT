-- Feedback per enrolment (Request_Group). Safe to run more than once.
-- Run it on HouseofTutorDb BEFORE starting the updated API.

IF COL_LENGTH('dbo.Feedback', 'request_group_id') IS NULL
    ALTER TABLE dbo.[Feedback] ADD [request_group_id] int NULL;
GO

IF OBJECT_ID('dbo.FK_Feedback_RequestGroup', 'F') IS NULL
    ALTER TABLE dbo.[Feedback] ADD CONSTRAINT [FK_Feedback_RequestGroup]
        FOREIGN KEY ([request_group_id]) REFERENCES dbo.[Request_Group] ([request_group_id]);
GO

-- One feedback per side per enrolment. Older rows have no group and are left out.
SET ANSI_NULLS, QUOTED_IDENTIFIER, ANSI_PADDING, ANSI_WARNINGS, ARITHABORT, CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE name = 'UX_Feedback_Enrolment' AND object_id = OBJECT_ID('dbo.Feedback'))
    CREATE UNIQUE NONCLUSTERED INDEX [UX_Feedback_Enrolment]
        ON dbo.[Feedback] ([student_id], [tutor_id], [course_id], [feedback_by], [request_group_id])
        WHERE [request_group_id] IS NOT NULL;
GO
