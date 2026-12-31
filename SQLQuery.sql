/* House of Tutor: complete database for a new installation.
   Run the whole file once in SSMS. If HouseofTutorDb already has tables, nothing is changed. */

SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;      -- needed for filtered indexes and computed columns
SET NUMERIC_ROUNDABORT OFF;
SET NOCOUNT ON;
GO

IF DB_ID(N'HouseofTutorDb') IS NULL
    CREATE DATABASE [HouseofTutorDb];
GO

USE [HouseofTutorDb];
GO

/* Safety stop: the database could not be created or opened. */
IF DB_NAME() <> N'HouseofTutorDb'
BEGIN
    RAISERROR(N'HouseofTutorDb could not be opened. Nothing was changed.', 16, 1);
    SET NOEXEC ON;
END
GO

/* Safety stop: never run over an existing House of Tutor database. */
IF OBJECT_ID(N'dbo.Users', N'U') IS NOT NULL
BEGIN
    RAISERROR(N'HouseofTutorDb already has tables. Nothing was changed.', 16, 1);
    SET NOEXEC ON;
END
GO

/* ============================ TABLES ============================ */

-- 1. Announcement
CREATE TABLE dbo.[Announcement] (
    [announcement_id] int IDENTITY(1,1) NOT NULL,
    [title] nvarchar(100) NOT NULL,
    [message] nvarchar(1000) NOT NULL,
    [audience] varchar(10) NOT NULL,
    [created_date] datetime NOT NULL CONSTRAINT [DF_Announcement_Created] DEFAULT (getdate()),
    CONSTRAINT [PK_Announcement] PRIMARY KEY CLUSTERED ([announcement_id]),
    CONSTRAINT [CK_Announcement_Audience] CHECK ([audience]='Parent' OR [audience]='Tutor' OR [audience]='Student' OR [audience]='All')
);
GO

-- 2. Course
CREATE TABLE dbo.[Course] (
    [course_id] int IDENTITY(1,1) NOT NULL,
    [course_title] varchar(100) NOT NULL,
    [admin_set_min_hourly_rate] decimal(10,2) NULL,
    [admin_set_max_hourly_rate] decimal(10,2) NULL,
    [has_lab_component] bit NOT NULL CONSTRAINT [DF_Course_HasLab] DEFAULT ((0)),
    [standard_duration_weeks] int NOT NULL,
    [standard_classes_per_week] int NOT NULL,
    [total_standard_classes] AS ([standard_duration_weeks]*[standard_classes_per_week]) PERSISTED,
    [is_programming] bit NOT NULL CONSTRAINT [DF_Course_IsProgramming] DEFAULT ((0)),
    [programming_language] varchar(100) NULL,
    [visiting_admin_set_min_hourly_rate] decimal(10,2) NULL,
    [visiting_admin_set_max_hourly_rate] decimal(10,2) NULL,
    [non_visiting_admin_set_min_hourly_rate] decimal(10,2) NULL,
    [non_visiting_admin_set_max_hourly_rate] decimal(10,2) NULL,
    PRIMARY KEY CLUSTERED ([course_id]),
    CONSTRAINT [CK_Course_HourlyRate] CHECK ([admin_set_min_hourly_rate] IS NULL OR [admin_set_max_hourly_rate] IS NULL OR [admin_set_min_hourly_rate]<=[admin_set_max_hourly_rate]),
    CONSTRAINT [CK_Course_NonVisitingFeeRange] CHECK ([non_visiting_admin_set_min_hourly_rate] IS NULL AND [non_visiting_admin_set_max_hourly_rate] IS NULL OR [non_visiting_admin_set_min_hourly_rate] IS NOT NULL AND [non_visiting_admin_set_max_hourly_rate] IS NOT NULL AND [non_visiting_admin_set_min_hourly_rate]>(0) AND [non_visiting_admin_set_max_hourly_rate]>(0) AND [non_visiting_admin_set_min_hourly_rate]<=[non_visiting_admin_set_max_hourly_rate]),
    CONSTRAINT [CK_Course_ClassesPerWeek] CHECK ([standard_classes_per_week]>(0)),
    CONSTRAINT [CK_Course_Duration] CHECK ([standard_duration_weeks]>(0)),
    CONSTRAINT [CK_Course_VisitingFeeRange] CHECK ([visiting_admin_set_min_hourly_rate] IS NULL AND [visiting_admin_set_max_hourly_rate] IS NULL OR [visiting_admin_set_min_hourly_rate] IS NOT NULL AND [visiting_admin_set_max_hourly_rate] IS NOT NULL AND [visiting_admin_set_min_hourly_rate]>(0) AND [visiting_admin_set_max_hourly_rate]>(0) AND [visiting_admin_set_min_hourly_rate]<=[visiting_admin_set_max_hourly_rate]),
    CONSTRAINT [CK_Course_VisitingGteNonVisiting] CHECK ([visiting_admin_set_min_hourly_rate] IS NULL OR [visiting_admin_set_max_hourly_rate] IS NULL OR [non_visiting_admin_set_min_hourly_rate] IS NULL OR [non_visiting_admin_set_max_hourly_rate] IS NULL OR [visiting_admin_set_min_hourly_rate]>=[non_visiting_admin_set_min_hourly_rate] AND [visiting_admin_set_max_hourly_rate]>=[non_visiting_admin_set_max_hourly_rate])
);
GO

-- 3. LT_Room
CREATE TABLE dbo.[LT_Room] (
    [lt_room_id] int IDENTITY(1,1) NOT NULL,
    [room_name] varchar(50) NOT NULL,
    [capacity] int NOT NULL DEFAULT ((3)),
    [status] varchar(20) NOT NULL DEFAULT ('Active'),
    [created_date] datetime NULL DEFAULT (getdate()),
    PRIMARY KEY CLUSTERED ([lt_room_id]),
    UNIQUE NONCLUSTERED ([room_name]),
    CHECK ([status]='Inactive' OR [status]='Active')
);
GO

-- 4. Programming_Language
CREATE TABLE dbo.[Programming_Language] (
    [language_id] int IDENTITY(1,1) NOT NULL,
    [language_name] varchar(100) NOT NULL,
    [status] bit NOT NULL DEFAULT ((1)),
    PRIMARY KEY CLUSTERED ([language_id]),
    UNIQUE NONCLUSTERED ([language_name])
);
GO

-- 5. Users
CREATE TABLE dbo.[Users] (
    [user_id] int IDENTITY(1,1) NOT NULL,
    [full_name] varchar(100) NULL,
    [email] varchar(100) NULL,
    [phone] varchar(20) NULL,
    [cnic] varchar(20) NULL,
    [password] varchar(100) NULL,
    [role] varchar(20) NULL,
    [account_status] varchar(20) NOT NULL CONSTRAINT [DF_Users_AccountStatus] DEFAULT ('Active'),
    [account_status_changed_at] datetime2(0) NOT NULL CONSTRAINT [DF_Users_AccountStatusChangedAt] DEFAULT (sysutcdatetime()),
    [profile_image] nvarchar(260) NULL,
    PRIMARY KEY CLUSTERED ([user_id]),
    UNIQUE NONCLUSTERED ([email]),
    CONSTRAINT [CK_Users_AccountStatus] CHECK ([account_status]='Rejected' OR [account_status]='Blocked' OR [account_status]='Active' OR [account_status]='Pending'),
    CHECK ([role]='Parent' OR [role]='Admin' OR [role]='Tutor' OR [role]='Student')
);
GO

-- 6. Academic_Setting
CREATE TABLE dbo.[Academic_Setting] (
    [setting_id] tinyint NOT NULL,
    [weak_threshold] decimal(5,2) NOT NULL,
    [strong_threshold] decimal(5,2) NOT NULL,
    [trend_margin] decimal(5,2) NOT NULL,
    [deadline_reminder_hours] int NOT NULL,
    [retake_policy] varchar(10) NOT NULL,
    [updated_by_user_id] int NULL,
    [updated_at] datetime2(0) NULL,
    CONSTRAINT [PK_Academic_Setting] PRIMARY KEY CLUSTERED ([setting_id]),
    CONSTRAINT [CK_AcademicSetting_Retake] CHECK ([retake_policy]='Original' OR [retake_policy]='Best' OR [retake_policy]='Latest'),
    CONSTRAINT [CK_AcademicSetting_Single] CHECK ([setting_id]=(1)),
    CONSTRAINT [CK_AcademicSetting_Range] CHECK ([weak_threshold]>=(0) AND [weak_threshold]<=(100) AND ([strong_threshold]>=[weak_threshold] AND [strong_threshold]<=(100)) AND [trend_margin]>=(0) AND [deadline_reminder_hours]>(0)),
    CONSTRAINT [FK_AcademicSetting_User] FOREIGN KEY ([updated_by_user_id]) REFERENCES dbo.[Users] ([user_id])
);
GO

-- 7. Account_Restore_Request
CREATE TABLE dbo.[Account_Restore_Request] (
    [restore_request_id] int IDENTITY(1,1) NOT NULL,
    [user_id] int NOT NULL,
    [request_message] nvarchar(1000) NULL,
    [request_status] varchar(20) NOT NULL CONSTRAINT [DF_RestoreRequest_Status] DEFAULT ('Pending'),
    [requested_at] datetime2(0) NOT NULL CONSTRAINT [DF_RestoreRequest_RequestedAt] DEFAULT (sysutcdatetime()),
    [reviewed_by_user_id] int NULL,
    [reviewed_at] datetime2(0) NULL,
    [admin_remarks] nvarchar(1000) NULL,
    PRIMARY KEY CLUSTERED ([restore_request_id]),
    CONSTRAINT [CK_RestoreRequest_Status] CHECK ([request_status]='Rejected' OR [request_status]='Approved' OR [request_status]='Pending'),
    CONSTRAINT [FK_RestoreRequest_Reviewer] FOREIGN KEY ([reviewed_by_user_id]) REFERENCES dbo.[Users] ([user_id]),
    CONSTRAINT [FK_RestoreRequest_User] FOREIGN KEY ([user_id]) REFERENCES dbo.[Users] ([user_id])
);
GO

-- 8. Course_Code
CREATE TABLE dbo.[Course_Code] (
    [course_code_id] int IDENTITY(1,1) NOT NULL,
    [course_id] int NOT NULL,
    [institute] varchar(150) NOT NULL,
    [course_code] varchar(50) NOT NULL,
    [program] varchar(100) NULL,
    [description] varchar(500) NULL,
    PRIMARY KEY CLUSTERED ([course_code_id]),
    CONSTRAINT [UQ_Course_Code] UNIQUE NONCLUSTERED ([institute], [course_code], [program]),
    FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id])
);
GO

-- 9. Course_Level_Range
CREATE TABLE dbo.[Course_Level_Range] (
    [course_id] int NOT NULL,
    [level] varchar(10) NOT NULL,
    [visiting_min_hourly_rate] decimal(10,2) NULL,
    [visiting_max_hourly_rate] decimal(10,2) NULL,
    [non_visiting_min_hourly_rate] decimal(10,2) NULL,
    [non_visiting_max_hourly_rate] decimal(10,2) NULL,
    CONSTRAINT [PK_Course_Level_Range] PRIMARY KEY CLUSTERED ([course_id], [level]),
    CONSTRAINT [CK_CourseLevelRange_Level] CHECK ([level]='Advanced' OR [level]='Medium'),
    CONSTRAINT [FK_CourseLevelRange_Course] FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]) ON DELETE CASCADE
);
GO

-- 10. Course_Topic
CREATE TABLE dbo.[Course_Topic] (
    [topic_id] int IDENTITY(1,1) NOT NULL,
    [course_id] int NOT NULL,
    [topic_name] varchar(200) NOT NULL,
    [description] varchar(500) NULL,
    [topic_order] int NULL,
    [status] varchar(20) NOT NULL DEFAULT ('Active'),
    [created_date] datetime NULL DEFAULT (getdate()),
    PRIMARY KEY CLUSTERED ([topic_id]),
    CONSTRAINT [UQ_Course_Topic_Name] UNIQUE NONCLUSTERED ([course_id], [topic_name]),
    CHECK ([status]='Inactive' OR [status]='Active'),
    CONSTRAINT [FK_Course_Topic_Course] FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id])
);
GO

-- 11. LT_Room_Schedule
CREATE TABLE dbo.[LT_Room_Schedule] (
    [lt_schedule_id] int IDENTITY(1,1) NOT NULL,
    [lt_room_id] int NOT NULL,
    [day] varchar(20) NOT NULL,
    [time] varchar(100) NOT NULL,
    [start_date] date NULL,
    [end_date] date NULL,
    [status] varchar(20) NOT NULL DEFAULT ('Available'),
    [created_date] datetime NULL DEFAULT (getdate()),
    PRIMARY KEY CLUSTERED ([lt_schedule_id]),
    CHECK ([status]='Unavailable' OR [status]='Available'),
    FOREIGN KEY ([lt_room_id]) REFERENCES dbo.[LT_Room] ([lt_room_id])
);
GO

-- 12. Student
CREATE TABLE dbo.[Student] (
    [student_id] int IDENTITY(1,1) NOT NULL,
    [user_id] int NULL,
    [status] varchar(20) NULL,
    [location] varchar(max) NULL,
    [Latitude] float NULL,
    [Longitude] float NULL,
    [Father_Cnic] varchar(20) NULL,
    [fee_responsibility] varchar(20) NULL,
    PRIMARY KEY CLUSTERED ([student_id]),
    FOREIGN KEY ([user_id]) REFERENCES dbo.[Users] ([user_id])
);
GO

-- 13. Tutor
CREATE TABLE dbo.[Tutor] (
    [tutor_id] int IDENTITY(1,1) NOT NULL,
    [user_id] int NULL,
    [qualification] varchar(100) NULL,
    [experience] int NULL,
    [location] varchar(max) NULL,
    [radius] int NULL,
    [status] varchar(20) NULL,
    [Latitude] float NULL,
    [Longitude] float NULL,
    [teaching_mode] varchar(20) NULL,
    [teach_outside_radius] bit NOT NULL CONSTRAINT [DF_Tutor_TeachOutsideRadius] DEFAULT ((0)),
    [maximum_extended_radius] float NULL,
    PRIMARY KEY CLUSTERED ([tutor_id]),
    CONSTRAINT [CK_Tutor_ExtendedRadius] CHECK ([teach_outside_radius]=(0) AND [maximum_extended_radius] IS NULL OR [teach_outside_radius]=(1) AND [radius] IS NOT NULL AND [radius]>(0) AND [maximum_extended_radius] IS NOT NULL AND [maximum_extended_radius]>[radius]),
    FOREIGN KEY ([user_id]) REFERENCES dbo.[Users] ([user_id])
);
GO

-- 14. Feedback
CREATE TABLE dbo.[Feedback] (
    [feedback_id] int IDENTITY(1,1) NOT NULL,
    [student_id] int NULL,
    [tutor_id] int NULL,
    [course_id] int NULL,
    [rating] int NULL,
    [comment] varchar(255) NULL,
    [feedback_date] datetime NULL DEFAULT (getdate()),
    [feedback_by] nvarchar(20) NULL,
    [request_group_id] int NULL,
    PRIMARY KEY CLUSTERED ([feedback_id]),
    CHECK ([rating]>=(1) AND [rating]<=(5)),
    FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id]),
    FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id])
);
GO

-- 15. Parent_Student
CREATE TABLE dbo.[Parent_Student] (
    [parent_student_id] int IDENTITY(1,1) NOT NULL,
    [parent_user_id] int NOT NULL,
    [student_id] int NOT NULL,
    [status] varchar(20) NOT NULL CONSTRAINT [DF_ParentStudent_Status] DEFAULT ('Active'),
    [created_at] datetime2(0) NOT NULL CONSTRAINT [DF_ParentStudent_Created] DEFAULT (sysutcdatetime()),
    PRIMARY KEY CLUSTERED ([parent_student_id]),
    CONSTRAINT [UQ_ParentStudent] UNIQUE NONCLUSTERED ([parent_user_id], [student_id]),
    CONSTRAINT [CK_ParentStudent_Status] CHECK ([status]='Inactive' OR [status]='Active'),
    CONSTRAINT [FK_ParentStudent_Student] FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id]),
    CONSTRAINT [FK_ParentStudent_User] FOREIGN KEY ([parent_user_id]) REFERENCES dbo.[Users] ([user_id])
);
GO

-- 16. Request_Group
CREATE TABLE dbo.[Request_Group] (
    [request_group_id] int IDENTITY(1,1) NOT NULL,
    [student_id] int NOT NULL,
    [course_id] int NOT NULL,
    [created_date] datetime NULL DEFAULT (getdate()),
    [status] varchar(30) NOT NULL,
    [current_request_id] int NULL,
    [level] varchar(10) NULL,
    PRIMARY KEY CLUSTERED ([request_group_id]),
    FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id])
);
GO
ALTER TABLE dbo.[Feedback] ADD CONSTRAINT [FK_Feedback_RequestGroup] FOREIGN KEY ([request_group_id]) REFERENCES dbo.[Request_Group] ([request_group_id]);
GO

-- 17. Schedule
CREATE TABLE dbo.[Schedule] (
    [schedule_id] int IDENTITY(1,1) NOT NULL,
    [tutor_id] int NULL,
    [day] varchar(20) NULL,
    [time] varchar(100) NULL,
    [start_date] date NULL,
    [end_date] date NULL,
    [Type] varchar(50) NULL,
    PRIMARY KEY CLUSTERED ([schedule_id]),
    FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id])
);
GO

-- 18. Student_Course
CREATE TABLE dbo.[Student_Course] (
    [student_id] int NOT NULL,
    [course_id] int NOT NULL,
    [grade] varchar(10) NULL,
    [preferred_language_id] int NULL,
    [selected_plan_type] varchar(20) NULL,
    [selected_duration_weeks] int NULL,
    [selected_classes_per_week] int NULL,
    [selected_total_classes] int NULL,
    PRIMARY KEY CLUSTERED ([student_id], [course_id]),
    FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    FOREIGN KEY ([preferred_language_id]) REFERENCES dbo.[Programming_Language] ([language_id]),
    CONSTRAINT [FK_StudentCourse_Student] FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id])
);
GO

-- 19. Student_Course_Content
CREATE TABLE dbo.[Student_Course_Content] (
    [content_id] int IDENTITY(1,1) NOT NULL,
    [student_id] int NOT NULL,
    [course_id] int NOT NULL,
    [title] varchar(150) NOT NULL,
    [file_name] varchar(255) NULL,
    [file_path] varchar(500) NULL,
    [description] varchar(500) NULL,
    [uploaded_date] datetime NULL DEFAULT (getdate()),
    PRIMARY KEY CLUSTERED ([content_id]),
    FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id])
);
GO

-- 20. Student_Favourite_Tutor
CREATE TABLE dbo.[Student_Favourite_Tutor] (
    [favourite_id] int IDENTITY(1,1) NOT NULL,
    [student_id] int NOT NULL,
    [tutor_id] int NOT NULL,
    [created_date] datetime NOT NULL CONSTRAINT [DF_Student_Favourite_Tutor_CreatedDate] DEFAULT (getdate()),
    CONSTRAINT [PK_Student_Favourite_Tutor] PRIMARY KEY CLUSTERED ([favourite_id]),
    CONSTRAINT [UQ_Student_Favourite_Tutor_Student_Tutor] UNIQUE NONCLUSTERED ([student_id], [tutor_id]),
    CONSTRAINT [FK_Student_Favourite_Tutor_Student] FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id]),
    CONSTRAINT [FK_Student_Favourite_Tutor_Tutor] FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id])
);
GO

-- 21. Student_Friend
CREATE TABLE dbo.[Student_Friend] (
    [friendship_id] int IDENTITY(1,1) NOT NULL,
    [student_id] int NOT NULL,
    [friend_student_id] int NOT NULL,
    [status] varchar(20) NOT NULL DEFAULT ('Pending'),
    [requested_date] datetime NULL DEFAULT (getdate()),
    [accepted_date] datetime NULL,
    PRIMARY KEY CLUSTERED ([friendship_id]),
    CHECK ([status]='Blocked' OR [status]='Rejected' OR [status]='Accepted' OR [status]='Pending'),
    CHECK ([student_id]<>[friend_student_id]),
    FOREIGN KEY ([friend_student_id]) REFERENCES dbo.[Student] ([student_id]),
    FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id])
);
GO

-- 22. Student_Schedule
CREATE TABLE dbo.[Student_Schedule] (
    [schedule_id] int IDENTITY(1,1) NOT NULL,
    [student_id] int NULL,
    [day] varchar(20) NULL,
    [time] varchar(100) NULL,
    [start_date] date NULL,
    [end_date] date NULL,
    [Type] varchar(50) NULL,
    PRIMARY KEY CLUSTERED ([schedule_id]),
    FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id])
);
GO

-- 23. Study_Group
CREATE TABLE dbo.[Study_Group] (
    [study_group_id] int IDENTITY(1,1) NOT NULL,
    [group_name] varchar(100) NOT NULL,
    [created_by_student_id] int NOT NULL,
    [course_id] int NOT NULL,
    [tutor_id] int NULL,
    [max_students] int NOT NULL DEFAULT ((10)),
    [status] varchar(20) NOT NULL DEFAULT ('Open'),
    [created_date] datetime NULL DEFAULT (getdate()),
    [agreed_hourly_rate] decimal(10,2) NULL,
    PRIMARY KEY CLUSTERED ([study_group_id]),
    CONSTRAINT [CK_Study_Group_MaxStudents] CHECK ([max_students]>=(1) AND [max_students]<=(100)),
    CHECK ([status]='Cancelled' OR [status]='Completed' OR [status]='Active' OR [status]='Full' OR [status]='Open'),
    FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    FOREIGN KEY ([created_by_student_id]) REFERENCES dbo.[Student] ([student_id]),
    FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id])
);
GO

-- 24. Tutor_Course
CREATE TABLE dbo.[Tutor_Course] (
    [tutor_id] int NOT NULL,
    [course_id] int NOT NULL,
    [grade] varchar(10) NULL,
    [is_completed] bit NOT NULL DEFAULT ((0)),
    [completed_date] datetime NULL,
    [institute] varchar(150) NULL,
    [lab_completed] bit NULL,
    [grade_verification_status] varchar(20) NOT NULL CONSTRAINT [DF_TutorCourse_Verification] DEFAULT ('Pending'),
    [verified_by] int NULL,
    [verified_date] datetime NULL,
    [verification_remarks] varchar(500) NULL,
    PRIMARY KEY CLUSTERED ([tutor_id], [course_id]),
    CHECK ([grade_verification_status]='Rejected' OR [grade_verification_status]='Verified' OR [grade_verification_status]='Pending'),
    FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id]),
    FOREIGN KEY ([verified_by]) REFERENCES dbo.[Users] ([user_id])
);
GO

-- 25. Tutor_Course_Level
CREATE TABLE dbo.[Tutor_Course_Level] (
    [tutor_id] int NOT NULL,
    [course_id] int NOT NULL,
    [level] varchar(10) NOT NULL,
    [hourly_rate] decimal(10,2) NOT NULL,
    CONSTRAINT [PK_Tutor_Course_Level] PRIMARY KEY CLUSTERED ([tutor_id], [course_id], [level]),
    CONSTRAINT [CK_TutorCourseLevel_Level] CHECK ([level]='Advanced' OR [level]='Medium' OR [level]='Beginner'),
    CONSTRAINT [FK_TutorCourseLevel_Course] FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]) ON DELETE CASCADE,
    CONSTRAINT [FK_TutorCourseLevel_Tutor] FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id]) ON DELETE CASCADE
);
GO

-- 26. Tutor_Course_Rate
CREATE TABLE dbo.[Tutor_Course_Rate] (
    [rate_id] int IDENTITY(1,1) NOT NULL,
    [tutor_id] int NOT NULL,
    [course_id] int NOT NULL,
    [hourly_rate] decimal(10,2) NOT NULL,
    [admin_set_min_hourly_rate] decimal(10,2) NULL,
    [admin_set_max_hourly_rate] decimal(10,2) NULL,
    [visiting_admin_set_min_hourly_rate] decimal(10,2) NULL,
    [visiting_admin_set_max_hourly_rate] decimal(10,2) NULL,
    [non_visiting_admin_set_min_hourly_rate] decimal(10,2) NULL,
    [non_visiting_admin_set_max_hourly_rate] decimal(10,2) NULL,
    PRIMARY KEY CLUSTERED ([rate_id]),
    CONSTRAINT [CK_TutorCourseRate_NonVisitingFeeRange] CHECK ([non_visiting_admin_set_min_hourly_rate] IS NULL AND [non_visiting_admin_set_max_hourly_rate] IS NULL OR [non_visiting_admin_set_min_hourly_rate] IS NOT NULL AND [non_visiting_admin_set_max_hourly_rate] IS NOT NULL AND [non_visiting_admin_set_min_hourly_rate]>(0) AND [non_visiting_admin_set_max_hourly_rate]>(0) AND [non_visiting_admin_set_min_hourly_rate]<=[non_visiting_admin_set_max_hourly_rate]),
    CONSTRAINT [CK_TutorCourseRate_VisitingFeeRange] CHECK ([visiting_admin_set_min_hourly_rate] IS NULL AND [visiting_admin_set_max_hourly_rate] IS NULL OR [visiting_admin_set_min_hourly_rate] IS NOT NULL AND [visiting_admin_set_max_hourly_rate] IS NOT NULL AND [visiting_admin_set_min_hourly_rate]>(0) AND [visiting_admin_set_max_hourly_rate]>(0) AND [visiting_admin_set_min_hourly_rate]<=[visiting_admin_set_max_hourly_rate]),
    CONSTRAINT [CK_TutorCourseRate_VisitingGteNonVisiting] CHECK ([visiting_admin_set_min_hourly_rate] IS NULL OR [visiting_admin_set_max_hourly_rate] IS NULL OR [non_visiting_admin_set_min_hourly_rate] IS NULL OR [non_visiting_admin_set_max_hourly_rate] IS NULL OR [visiting_admin_set_min_hourly_rate]>=[non_visiting_admin_set_min_hourly_rate] AND [visiting_admin_set_max_hourly_rate]>=[non_visiting_admin_set_max_hourly_rate]),
    FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id])
);
GO

-- 27. Tutor_Payment_Account
CREATE TABLE dbo.[Tutor_Payment_Account] (
    [account_id] int IDENTITY(1,1) NOT NULL,
    [tutor_id] int NOT NULL,
    [bank_name] varchar(100) NOT NULL,
    [account_holder_name] varchar(150) NOT NULL,
    [account_number] varchar(50) NOT NULL,
    [account_type] varchar(20) NOT NULL CONSTRAINT [DF_TutorPaymentAccount_Type] DEFAULT ('Bank'),
    [is_active] bit NOT NULL CONSTRAINT [DF_TutorPaymentAccount_Active] DEFAULT ((1)),
    [created_at] datetime2(0) NOT NULL CONSTRAINT [DF_TutorPaymentAccount_Created] DEFAULT (sysutcdatetime()),
    [updated_at] datetime2(0) NULL,
    PRIMARY KEY CLUSTERED ([account_id]),
    CONSTRAINT [CK_TutorPaymentAccount_Type] CHECK ([account_type]='MobileWallet' OR [account_type]='Bank'),
    CONSTRAINT [FK_TutorPaymentAccount_Tutor] FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id])
);
GO

-- 28. Tutor_Previous_Teacher
CREATE TABLE dbo.[Tutor_Previous_Teacher] (
    [previous_teacher_id] int IDENTITY(1,1) NOT NULL,
    [tutor_id] int NOT NULL,
    [teacher_name] varchar(150) NOT NULL,
    [institute] varchar(150) NOT NULL,
    [course_id] int NULL,
    [study_year] int NULL,
    [description] varchar(500) NULL,
    [created_date] datetime NULL DEFAULT (getdate()),
    PRIMARY KEY CLUSTERED ([previous_teacher_id]),
    FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id])
);
GO

-- 29. Tutor_Recommendation
CREATE TABLE dbo.[Tutor_Recommendation] (
    [recommendation_id] int IDENTITY(1,1) NOT NULL,
    [receiver_student_id] int NOT NULL,
    [recommender_student_id] int NOT NULL,
    [course_id] int NOT NULL,
    [tutor_id] int NULL,
    [message] nvarchar(255) NULL,
    [status] varchar(12) NOT NULL,
    [asked_date] datetime2(0) NULL,
    [recommended_date] datetime2(0) NULL,
    CONSTRAINT [PK_Tutor_Recommendation] PRIMARY KEY CLUSTERED ([recommendation_id]),
    CONSTRAINT [CK_Tutor_Recommendation_Students] CHECK ([receiver_student_id]<>[recommender_student_id]),
    CONSTRAINT [CK_Tutor_Recommendation_Tutor] CHECK ([status]<>'Recommended' OR [tutor_id] IS NOT NULL),
    CONSTRAINT [CK_Tutor_Recommendation_Status] CHECK ([status]='Declined' OR [status]='Recommended' OR [status]='Asked'),
    CONSTRAINT [FK_Tutor_Recommendation_Course] FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]) ON DELETE CASCADE,
    CONSTRAINT [FK_Tutor_Recommendation_Receiver] FOREIGN KEY ([receiver_student_id]) REFERENCES dbo.[Student] ([student_id]),
    CONSTRAINT [FK_Tutor_Recommendation_Recommender] FOREIGN KEY ([recommender_student_id]) REFERENCES dbo.[Student] ([student_id]),
    CONSTRAINT [FK_Tutor_Recommendation_Tutor] FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id]) ON DELETE CASCADE
);
GO

-- 30. Tutor_Replacement_Request
CREATE TABLE dbo.[Tutor_Replacement_Request] (
    [replacement_request_id] int IDENTITY(1,1) NOT NULL,
    [student_id] int NOT NULL,
    [course_id] int NOT NULL,
    [request_group_id] int NULL,
    [current_tutor_id] int NOT NULL,
    [preferred_tutor_id] int NULL,
    [assigned_tutor_id] int NULL,
    [reason] varchar(60) NOT NULL,
    [description] nvarchar(1000) NULL,
    [status] varchar(30) NOT NULL CONSTRAINT [DF_TutorReplacement_Status] DEFAULT ('Pending'),
    [admin_remarks] nvarchar(1000) NULL,
    [reviewed_by_user_id] int NULL,
    [reviewed_at] datetime2(0) NULL,
    [tutor_response] varchar(20) NULL,
    [tutor_response_at] datetime2(0) NULL,
    [tutor_reject_reason] nvarchar(500) NULL,
    [total_classes] int NULL,
    [completed_classes] int NULL,
    [remaining_classes] int NULL,
    [transferred_classes] int NULL CONSTRAINT [DF_TutorReplacement_Transferred] DEFAULT ((0)),
    [previous_hourly_rate] decimal(10,2) NULL,
    [new_hourly_rate] decimal(10,2) NULL,
    [fee_difference] decimal(12,2) NULL,
    [financial_status] varchar(30) NULL,
    [financial_reviewed_by] int NULL,
    [financial_reviewed_at] datetime2(0) NULL,
    [financial_remarks] nvarchar(500) NULL,
    [request_date] datetime2(0) NOT NULL CONSTRAINT [DF_TutorReplacement_RequestDate] DEFAULT (sysutcdatetime()),
    [approval_date] datetime2(0) NULL,
    [transfer_date] datetime2(0) NULL,
    CONSTRAINT [PK_TutorReplacementRequest] PRIMARY KEY CLUSTERED ([replacement_request_id]),
    CONSTRAINT [CK_TutorReplacement_DifferentTutors] CHECK (([preferred_tutor_id] IS NULL OR [preferred_tutor_id]<>[current_tutor_id]) AND ([assigned_tutor_id] IS NULL OR [assigned_tutor_id]<>[current_tutor_id])),
    CONSTRAINT [CK_TutorReplacement_FinancialStatus] CHECK ([financial_status] IS NULL OR ([financial_status]='Rejected' OR [financial_status]='Approved' OR [financial_status]='Pending Approval' OR [financial_status]='None')),
    CONSTRAINT [CK_TutorReplacement_Status] CHECK ([status]='Cancelled' OR [status]='Completed' OR [status]='Tutor Assignment Pending' OR [status]='Rejected' OR [status]='Approved' OR [status]='Under Review' OR [status]='Pending'),
    CONSTRAINT [CK_TutorReplacement_TutorResponse] CHECK ([tutor_response] IS NULL OR ([tutor_response]='Rejected' OR [tutor_response]='Accepted')),
    CONSTRAINT [FK_TutorReplacement_AssignedTutor] FOREIGN KEY ([assigned_tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id]),
    CONSTRAINT [FK_TutorReplacement_Course] FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    CONSTRAINT [FK_TutorReplacement_CurrentTutor] FOREIGN KEY ([current_tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id]),
    CONSTRAINT [FK_TutorReplacement_PreferredTutor] FOREIGN KEY ([preferred_tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id]),
    CONSTRAINT [FK_TutorReplacement_Student] FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id])
);
GO

-- 31. Agreed_Rate
CREATE TABLE dbo.[Agreed_Rate] (
    [request_group_id] int NOT NULL,
    [tutor_id] int NOT NULL,
    [hourly_rate] decimal(10,2) NOT NULL,
    [fee_multiplier] decimal(4,2) NULL,
    [agreed_date] datetime NOT NULL CONSTRAINT [DF_AgreedRate_Date] DEFAULT (getdate()),
    CONSTRAINT [PK_Agreed_Rate] PRIMARY KEY CLUSTERED ([request_group_id], [tutor_id]),
    CONSTRAINT [FK_AgreedRate_RequestGroup] FOREIGN KEY ([request_group_id]) REFERENCES dbo.[Request_Group] ([request_group_id]),
    CONSTRAINT [FK_AgreedRate_Tutor] FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id])
);
GO

-- 32. Assessment
CREATE TABLE dbo.[Assessment] (
    [assessment_id] int IDENTITY(1,1) NOT NULL,
    [tutor_id] int NOT NULL,
    [course_id] int NOT NULL,
    [study_group_id] int NULL,
    [assessment_type] varchar(20) NOT NULL,
    [title] nvarchar(150) NOT NULL,
    [description] nvarchar(1000) NULL,
    [instructions] nvarchar(2000) NULL,
    [total_marks] decimal(7,2) NOT NULL,
    [passing_marks] decimal(7,2) NOT NULL,
    [assessment_date] date NOT NULL,
    [submission_deadline] datetime2(0) NULL,
    [status] varchar(10) NOT NULL CONSTRAINT [DF_Assessment_Status] DEFAULT ('Draft'),
    [retake_of_assessment_id] int NULL,
    [created_at] datetime2(0) NOT NULL CONSTRAINT [DF_Assessment_Created] DEFAULT (sysutcdatetime()),
    [updated_at] datetime2(0) NULL,
    [published_at] datetime2(0) NULL,
    [closed_at] datetime2(0) NULL,
    CONSTRAINT [PK_Assessment] PRIMARY KEY CLUSTERED ([assessment_id]),
    CONSTRAINT [CK_Assessment_Type] CHECK ([assessment_type]='CompletionQuiz' OR [assessment_type]='Final' OR [assessment_type]='MidTerm' OR [assessment_type]='MonthlyTest' OR [assessment_type]='Assignment' OR [assessment_type]='Quiz'),
    CONSTRAINT [CK_Assessment_Status] CHECK ([status]='Closed' OR [status]='Published' OR [status]='Draft'),
    CONSTRAINT [CK_Assessment_Marks] CHECK ([total_marks]>(0) AND [passing_marks]>=(0) AND [passing_marks]<=[total_marks]),
    CONSTRAINT [FK_Assessment_Course] FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    CONSTRAINT [FK_Assessment_Group] FOREIGN KEY ([study_group_id]) REFERENCES dbo.[Study_Group] ([study_group_id]),
    CONSTRAINT [FK_Assessment_Retake] FOREIGN KEY ([retake_of_assessment_id]) REFERENCES dbo.[Assessment] ([assessment_id]),
    CONSTRAINT [FK_Assessment_Tutor] FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id])
);
GO

-- 33. Group_Class
CREATE TABLE dbo.[Group_Class] (
    [group_class_id] int IDENTITY(1,1) NOT NULL,
    [study_group_id] int NOT NULL,
    [tutor_id] int NOT NULL,
    [course_id] int NOT NULL,
    [class_date] date NOT NULL,
    [start_time] time(7) NOT NULL,
    [end_time] time(7) NOT NULL,
    [status] varchar(20) NOT NULL DEFAULT ('Scheduled'),
    [remarks] varchar(500) NULL,
    [created_date] datetime NULL DEFAULT (getdate()),
    [charged_individually] bit NOT NULL CONSTRAINT [DF_GroupClass_ChargedIndividually] DEFAULT ((0)),
    [session_price] decimal(10,2) NULL,
    [tutor_status] varchar(10) NOT NULL CONSTRAINT [DF_GroupClass_Tutor] DEFAULT ('Present'),
    PRIMARY KEY CLUSTERED ([group_class_id]),
    CONSTRAINT [CK_Group_Class_Time] CHECK ([start_time]<[end_time]),
    CHECK ([status]='Cancelled' OR [status]='Completed' OR [status]='Scheduled'),
    CONSTRAINT [CK_GroupClass_Tutor] CHECK ([tutor_status]='Absent' OR [tutor_status]='Present'),
    CONSTRAINT [FK_Group_Class_Study_Group] FOREIGN KEY ([study_group_id]) REFERENCES dbo.[Study_Group] ([study_group_id])
);
GO

-- 34. LT_Room_Booking
CREATE TABLE dbo.[LT_Room_Booking] (
    [lt_booking_id] int IDENTITY(1,1) NOT NULL,
    [lt_room_id] int NOT NULL,
    [tutor_id] int NOT NULL,
    [course_id] int NOT NULL,
    [study_group_id] int NULL,
    [day] varchar(20) NOT NULL,
    [start_time] time(7) NOT NULL,
    [end_time] time(7) NOT NULL,
    [class_date] date NULL,
    [status] varchar(20) NOT NULL DEFAULT ('Booked'),
    [created_date] datetime NULL DEFAULT (getdate()),
    [student_id] int NULL,
    PRIMARY KEY CLUSTERED ([lt_booking_id]),
    CHECK ([start_time]<[end_time]),
    CHECK ([status]='Completed' OR [status]='Cancelled' OR [status]='Booked'),
    FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    FOREIGN KEY ([lt_room_id]) REFERENCES dbo.[LT_Room] ([lt_room_id]),
    FOREIGN KEY ([study_group_id]) REFERENCES dbo.[Study_Group] ([study_group_id]),
    FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id]),
    CONSTRAINT [FK_LT_Room_Booking_Student] FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id])
);
GO

-- 35. Makeup_Class
CREATE TABLE dbo.[Makeup_Class] (
    [makeup_class_id] int IDENTITY(1,1) NOT NULL,
    [tutor_id] int NOT NULL,
    [course_id] int NOT NULL,
    [study_group_id] int NOT NULL,
    [class_date] date NOT NULL,
    [start_time] time(7) NOT NULL,
    [end_time] time(7) NOT NULL,
    [status] varchar(20) NOT NULL DEFAULT ('Scheduled'),
    [remarks] varchar(500) NULL,
    [created_date] datetime NULL DEFAULT (getdate()),
    [session_price] decimal(10,2) NULL,
    [tutor_status] varchar(10) NOT NULL CONSTRAINT [DF_MakeupClass_Tutor] DEFAULT ('Present'),
    PRIMARY KEY CLUSTERED ([makeup_class_id]),
    CONSTRAINT [CK_Makeup_Class_Time] CHECK ([start_time]<[end_time]),
    CHECK ([status]='Cancelled' OR [status]='Completed' OR [status]='Scheduled'),
    CONSTRAINT [CK_MakeupClass_Tutor] CHECK ([tutor_status]='Absent' OR [tutor_status]='Present'),
    CONSTRAINT [FK_Makeup_Class_Study_Group] FOREIGN KEY ([study_group_id]) REFERENCES dbo.[Study_Group] ([study_group_id])
);
GO

-- 36. Request
CREATE TABLE dbo.[Request] (
    [request_id] int IDENTITY(1,1) NOT NULL,
    [student_id] int NULL,
    [tutor_id] int NULL,
    [course_id] int NULL,
    [request_date] datetime NULL DEFAULT (getdate()),
    [Status] varchar(50) NULL,
    [Time] varchar(100) NULL,
    [class_date] date NULL,
    [day] varchar(20) NULL,
    [request_type] varchar(50) NULL,
    [parent_request_id] int NULL,
    [learning_mode] varchar(20) NULL,
    [learning_duration] int NULL,
    [learning_duration_unit] varchar(20) NULL,
    [request_group_id] int NULL,
    [tutor_sequence] int NULL,
    [response_deadline] datetime NULL,
    [study_group_id] int NULL,
    [original_class_date] date NULL,
    [makeup_for_request_id] int NULL,
    [attendance_required] bit NOT NULL CONSTRAINT [DF_Request_AttendanceRequired] DEFAULT ((1)),
    [initiated_by] varchar(10) NULL,
    PRIMARY KEY CLUSTERED ([request_id]),
    FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id]),
    FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id]),
    CONSTRAINT [FK_Request_MakeupFor] FOREIGN KEY ([makeup_for_request_id]) REFERENCES dbo.[Request] ([request_id]),
    CONSTRAINT [FK_Request_RequestGroup] FOREIGN KEY ([request_group_id]) REFERENCES dbo.[Request_Group] ([request_group_id]),
    CONSTRAINT [FK_Request_Study_Group] FOREIGN KEY ([study_group_id]) REFERENCES dbo.[Study_Group] ([study_group_id])
);
GO

-- 37. Request_Course_Plan
CREATE TABLE dbo.[Request_Course_Plan] (
    [plan_id] int IDENTITY(1,1) NOT NULL,
    [request_group_id] int NOT NULL,
    [original_duration_weeks] int NOT NULL,
    [original_classes_per_week] int NOT NULL,
    [requested_duration_weeks] int NOT NULL,
    [requested_classes_per_week] int NOT NULL,
    [total_classes] int NOT NULL,
    [plan_type] varchar(20) NOT NULL,
    [start_date] date NULL,
    [target_end_date] date NULL,
    [status] varchar(20) NOT NULL DEFAULT ('Pending'),
    [created_date] datetime NULL DEFAULT (getdate()),
    [tutor_remarks] varchar(500) NULL,
    [approved_date] datetime NULL,
    [approved_by_tutor_id] int NULL,
    [class_duration_minutes] int NULL,
    PRIMARY KEY CLUSTERED ([plan_id]),
    UNIQUE NONCLUSTERED ([request_group_id]),
    CHECK ([original_classes_per_week]>(0)),
    CHECK ([original_duration_weeks]>(0)),
    CHECK ([plan_type]='Accelerated' OR [plan_type]='Normal'),
    CHECK ([requested_classes_per_week]>(0)),
    CHECK ([requested_duration_weeks]>(0)),
    CONSTRAINT [CK_Request_Course_Plan_Status] CHECK ([status]='Left' OR [status]='Completed' OR [status]='Active' OR [status]='Rejected' OR [status]='Approved' OR [status]='Pending'),
    CHECK ([total_classes]>(0)),
    FOREIGN KEY ([request_group_id]) REFERENCES dbo.[Request_Group] ([request_group_id]),
    CONSTRAINT [FK_RequestCoursePlan_Tutor] FOREIGN KEY ([approved_by_tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id])
);
GO

-- 38. Student_Course_Fee
CREATE TABLE dbo.[Student_Course_Fee] (
    [fee_id] int IDENTITY(1,1) NOT NULL,
    [student_id] int NOT NULL,
    [tutor_id] int NOT NULL,
    [course_id] int NOT NULL,
    [total_fee] decimal(10,2) NOT NULL,
    [created_date] datetime NULL DEFAULT (getdate()),
    [fee_responsibility] varchar(20) NOT NULL DEFAULT ('Parent'),
    [request_group_id] int NULL,
    [finalized_at] datetime NULL,
    [study_group_id] int NULL,
    [group_sessions] int NULL,
    PRIMARY KEY CLUSTERED ([fee_id]),
    FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id]),
    FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id]),
    CONSTRAINT [FK_StudentCourseFee_RequestGroup] FOREIGN KEY ([request_group_id]) REFERENCES dbo.[Request_Group] ([request_group_id]),
    CONSTRAINT [FK_StudentCourseFee_StudyGroup] FOREIGN KEY ([study_group_id]) REFERENCES dbo.[Study_Group] ([study_group_id])
);
GO

-- 39. Study_Group_Invitation
CREATE TABLE dbo.[Study_Group_Invitation] (
    [invitation_id] int IDENTITY(1,1) NOT NULL,
    [study_group_id] int NOT NULL,
    [invited_student_id] int NOT NULL,
    [invited_by_student_id] int NOT NULL,
    [invitation_date] datetime NULL DEFAULT (getdate()),
    [status] varchar(20) NOT NULL DEFAULT ('Pending'),
    PRIMARY KEY CLUSTERED ([invitation_id]),
    CHECK ([status]='Rejected' OR [status]='Accepted' OR [status]='Pending'),
    FOREIGN KEY ([invited_student_id]) REFERENCES dbo.[Student] ([student_id]),
    FOREIGN KEY ([invited_by_student_id]) REFERENCES dbo.[Student] ([student_id]),
    FOREIGN KEY ([study_group_id]) REFERENCES dbo.[Study_Group] ([study_group_id])
);
GO

-- 40. Study_Group_Member
CREATE TABLE dbo.[Study_Group_Member] (
    [group_member_id] int IDENTITY(1,1) NOT NULL,
    [study_group_id] int NOT NULL,
    [student_id] int NOT NULL,
    [joined_date] datetime NULL DEFAULT (getdate()),
    [status] varchar(20) NOT NULL DEFAULT ('Active'),
    PRIMARY KEY CLUSTERED ([group_member_id]),
    UNIQUE NONCLUSTERED ([study_group_id], [student_id]),
    CHECK ([status]='Removed' OR [status]='Left' OR [status]='Active'),
    FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id]),
    FOREIGN KEY ([study_group_id]) REFERENCES dbo.[Study_Group] ([study_group_id])
);
GO

-- 41. Tutor_Course_Evidence
CREATE TABLE dbo.[Tutor_Course_Evidence] (
    [evidence_id] int IDENTITY(1,1) NOT NULL,
    [tutor_id] int NOT NULL,
    [course_id] int NOT NULL,
    [evidence_type] varchar(30) NOT NULL,
    [file_name] varchar(255) NOT NULL,
    [file_path] varchar(500) NOT NULL,
    [uploaded_date] datetime NULL DEFAULT (getdate()),
    [verification_status] varchar(20) NOT NULL DEFAULT ('Pending'),
    [verified_by] int NULL,
    [verified_date] datetime NULL,
    [remarks] varchar(500) NULL,
    PRIMARY KEY CLUSTERED ([evidence_id]),
    CHECK ([evidence_type]='Other' OR [evidence_type]='Certificate' OR [evidence_type]='Transcript'),
    CHECK ([verification_status]='Rejected' OR [verification_status]='Verified' OR [verification_status]='Pending'),
    FOREIGN KEY ([verified_by]) REFERENCES dbo.[Users] ([user_id]),
    FOREIGN KEY ([tutor_id], [course_id]) REFERENCES dbo.[Tutor_Course] ([tutor_id], [course_id])
);
GO

-- 42. Tutor_Course_Programming_Language
CREATE TABLE dbo.[Tutor_Course_Programming_Language] (
    [tutor_id] int NOT NULL,
    [course_id] int NOT NULL,
    [language_id] int NOT NULL,
    PRIMARY KEY CLUSTERED ([tutor_id], [course_id], [language_id]),
    FOREIGN KEY ([language_id]) REFERENCES dbo.[Programming_Language] ([language_id]),
    FOREIGN KEY ([tutor_id], [course_id]) REFERENCES dbo.[Tutor_Course] ([tutor_id], [course_id])
);
GO

-- 43. Assessment_Student
CREATE TABLE dbo.[Assessment_Student] (
    [assessment_student_id] int IDENTITY(1,1) NOT NULL,
    [assessment_id] int NOT NULL,
    [student_id] int NOT NULL,
    [obtained_marks] decimal(7,2) NULL,
    [is_absent] bit NOT NULL CONSTRAINT [DF_AssessmentStudent_Absent] DEFAULT ((0)),
    [feedback] nvarchar(2000) NULL,
    [submitted_at] datetime2(0) NULL,
    [is_late] bit NOT NULL CONSTRAINT [DF_AssessmentStudent_Late] DEFAULT ((0)),
    [resubmission_until] datetime2(0) NULL,
    [reviewed_at] datetime2(0) NULL,
    [marked_at] datetime2(0) NULL,
    [result_published_at] datetime2(0) NULL,
    [row_version] rowversion NOT NULL,
    CONSTRAINT [PK_Assessment_Student] PRIMARY KEY CLUSTERED ([assessment_student_id]),
    CONSTRAINT [UQ_Assessment_Student] UNIQUE NONCLUSTERED ([assessment_id], [student_id]),
    CONSTRAINT [CK_AssessmentStudent_Absent] CHECK ([is_absent]=(0) OR [obtained_marks] IS NULL),
    CONSTRAINT [CK_AssessmentStudent_Marks] CHECK ([obtained_marks] IS NULL OR [obtained_marks]>=(0)),
    CONSTRAINT [FK_AssessmentStudent_Assessment] FOREIGN KEY ([assessment_id]) REFERENCES dbo.[Assessment] ([assessment_id]),
    CONSTRAINT [FK_AssessmentStudent_Student] FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id])
);
GO

-- 44. Assessment_Topic
CREATE TABLE dbo.[Assessment_Topic] (
    [assessment_id] int NOT NULL,
    [topic_id] int NOT NULL,
    CONSTRAINT [PK_Assessment_Topic] PRIMARY KEY CLUSTERED ([assessment_id], [topic_id]),
    CONSTRAINT [FK_Assessment_Topic_Assessment] FOREIGN KEY ([assessment_id]) REFERENCES dbo.[Assessment] ([assessment_id]) ON DELETE CASCADE,
    CONSTRAINT [FK_Assessment_Topic_Topic] FOREIGN KEY ([topic_id]) REFERENCES dbo.[Course_Topic] ([topic_id])
);
GO

-- 45. ChatMessage
CREATE TABLE dbo.[ChatMessage] (
    [message_id] bigint IDENTITY(1,1) NOT NULL,
    [student_id] int NOT NULL,
    [tutor_id] int NOT NULL,
    [sender_user_id] int NOT NULL,
    [receiver_user_id] int NOT NULL,
    [related_request_id] int NULL,
    [message_text] nvarchar(2000) NOT NULL,
    [sent_at] datetime2(0) NOT NULL DEFAULT (sysutcdatetime()),
    [is_read] bit NOT NULL DEFAULT ((0)),
    [read_at] datetime2(0) NULL,
    PRIMARY KEY CLUSTERED ([message_id]),
    CONSTRAINT [CK_ChatMessage_ReadAt] CHECK ([is_read]=(0) AND [read_at] IS NULL OR [is_read]=(1) AND [read_at] IS NOT NULL),
    CONSTRAINT [CK_ChatMessage_NotSelf] CHECK ([sender_user_id]<>[receiver_user_id]),
    CONSTRAINT [CK_ChatMessage_TextNotEmpty] CHECK (len(ltrim(rtrim([message_text])))>(0)),
    CONSTRAINT [FK_ChatMessage_Receiver] FOREIGN KEY ([receiver_user_id]) REFERENCES dbo.[Users] ([user_id]),
    CONSTRAINT [FK_ChatMessage_Request] FOREIGN KEY ([related_request_id]) REFERENCES dbo.[Request] ([request_id]),
    CONSTRAINT [FK_ChatMessage_Sender] FOREIGN KEY ([sender_user_id]) REFERENCES dbo.[Users] ([user_id]),
    CONSTRAINT [FK_ChatMessage_Student] FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id]),
    CONSTRAINT [FK_ChatMessage_Tutor] FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id])
);
GO

-- 46. Class_Cancellation_Request
CREATE TABLE dbo.[Class_Cancellation_Request] (
    [cancellation_id] int IDENTITY(1,1) NOT NULL,
    [request_id] int NOT NULL,
    [initiated_by_role] varchar(10) NOT NULL CONSTRAINT [DF_Class_Cancellation_Request_initiated_by] DEFAULT ('Student'),
    [reason] nvarchar(1000) NOT NULL,
    [status] varchar(20) NOT NULL CONSTRAINT [DF_Class_Cancellation_Request_status] DEFAULT ('Pending'),
    [cancellation_fee] decimal(10,2) NOT NULL CONSTRAINT [DF_Class_Cancellation_Request_fee] DEFAULT ((0)),
    [is_late] bit NOT NULL CONSTRAINT [DF_Class_Cancellation_Request_is_late] DEFAULT ((0)),
    [requested_at] datetime2(0) NOT NULL CONSTRAINT [DF_Class_Cancellation_Request_requested_at] DEFAULT (sysutcdatetime()),
    [decided_at] datetime2(0) NULL,
    [tutor_response] nvarchar(1000) NULL,
    CONSTRAINT [PK_Class_Cancellation_Request] PRIMARY KEY CLUSTERED ([cancellation_id]),
    CONSTRAINT [CK_Class_Cancellation_Request_Fee] CHECK ([cancellation_fee]>=(0)),
    CONSTRAINT [CK_Class_Cancellation_Request_Initiator] CHECK ([initiated_by_role]='Tutor' OR [initiated_by_role]='Student'),
    CONSTRAINT [CK_Class_Cancellation_Request_Status] CHECK ([status]='Rejected' OR [status]='Approved' OR [status]='Pending'),
    CONSTRAINT [FK_Class_Cancellation_Request_Request] FOREIGN KEY ([request_id]) REFERENCES dbo.[Request] ([request_id])
);
GO

-- 47. Class_Reminder
CREATE TABLE dbo.[Class_Reminder] (
    [reminder_id] int IDENTITY(1,1) NOT NULL,
    [request_id] int NOT NULL,
    [recipient_role] varchar(20) NOT NULL,
    [tutor_id] int NULL,
    [student_id] int NULL,
    [sent_count] int NOT NULL CONSTRAINT [DF_Class_Reminder_sent_count] DEFAULT ((0)),
    [last_sent_at] datetime NULL,
    [is_accepted] bit NOT NULL CONSTRAINT [DF_Class_Reminder_is_accepted] DEFAULT ((0)),
    [accepted_at] datetime NULL,
    [created_date] datetime NOT NULL CONSTRAINT [DF_Class_Reminder_created_date] DEFAULT (getdate()),
    CONSTRAINT [PK_Class_Reminder] PRIMARY KEY CLUSTERED ([reminder_id]),
    CONSTRAINT [UQ_Class_Reminder] UNIQUE NONCLUSTERED ([request_id], [recipient_role]),
    CONSTRAINT [FK_Class_Reminder_Request] FOREIGN KEY ([request_id]) REFERENCES dbo.[Request] ([request_id])
);
GO

-- 48. Complaint
CREATE TABLE dbo.[Complaint] (
    [complaint_id] int IDENTITY(1,1) NOT NULL,
    [complainant_user_id] int NOT NULL,
    [accused_user_id] int NOT NULL,
    [related_request_id] int NULL,
    [complaint_reason] varchar(80) NOT NULL,
    [other_reason] nvarchar(200) NULL,
    [complaint_description] nvarchar(4000) NOT NULL,
    [status] varchar(20) NOT NULL CONSTRAINT [DF_Complaint_Status] DEFAULT ('Pending'),
    [admin_response] nvarchar(4000) NULL,
    [reviewed_by_user_id] int NULL,
    [created_at] datetime2(0) NOT NULL CONSTRAINT [DF_Complaint_CreatedAt] DEFAULT (sysutcdatetime()),
    [updated_at] datetime2(0) NOT NULL CONSTRAINT [DF_Complaint_UpdatedAt] DEFAULT (sysutcdatetime()),
    [resolved_at] datetime2(0) NULL,
    [withdrawn_at] datetime2(0) NULL,
    [is_upheld] bit NOT NULL CONSTRAINT [DF_Complaint_is_upheld] DEFAULT ((0)),
    [is_serious] bit NOT NULL CONSTRAINT [DF_Complaint_is_serious] DEFAULT ((0)),
    CONSTRAINT [PK_Complaint] PRIMARY KEY CLUSTERED ([complaint_id]),
    CONSTRAINT [CK_Complaint_NoSelfComplaint] CHECK ([complainant_user_id]<>[accused_user_id]),
    CONSTRAINT [CK_Complaint_OtherReason] CHECK ([complaint_reason]<>'Other' AND [other_reason] IS NULL OR [complaint_reason]='Other' AND [other_reason] IS NOT NULL AND len(ltrim(rtrim([other_reason])))>(0)),
    CONSTRAINT [CK_Complaint_Reason] CHECK ([complaint_reason]='Other' OR [complaint_reason]='Communication Issues' OR [complaint_reason]='Violation of Terms and Conditions' OR [complaint_reason]='Harassment / Inappropriate Behavior' OR [complaint_reason]='Attendance Issues' OR [complaint_reason]='Payment Issues' OR [complaint_reason]='Unprofessional Behavior' OR [complaint_reason]='Misbehavior / Misconduct'),
    CONSTRAINT [CK_Complaint_Status] CHECK ([status]='Rejected' OR [status]='Resolved' OR [status]='UnderReview' OR [status]='Pending'),
    CONSTRAINT [FK_Complaint_Accused] FOREIGN KEY ([accused_user_id]) REFERENCES dbo.[Users] ([user_id]),
    CONSTRAINT [FK_Complaint_Complainant] FOREIGN KEY ([complainant_user_id]) REFERENCES dbo.[Users] ([user_id]),
    CONSTRAINT [FK_Complaint_Request] FOREIGN KEY ([related_request_id]) REFERENCES dbo.[Request] ([request_id]),
    CONSTRAINT [FK_Complaint_Reviewer] FOREIGN KEY ([reviewed_by_user_id]) REFERENCES dbo.[Users] ([user_id])
);
GO

-- 49. Course_Leave_Settlement
CREATE TABLE dbo.[Course_Leave_Settlement] (
    [settlement_id] int IDENTITY(1,1) NOT NULL,
    [request_group_id] int NOT NULL,
    [fee_id] int NOT NULL,
    [student_id] int NOT NULL,
    [tutor_id] int NOT NULL,
    [course_id] int NOT NULL,
    [initiated_by_user_id] int NOT NULL,
    [initiated_by_role] varchar(20) NOT NULL,
    [completed_class_count] int NOT NULL,
    [completed_hours] decimal(10,2) NOT NULL,
    [hourly_rate] decimal(10,2) NOT NULL,
    [payable_amount] decimal(10,2) NOT NULL,
    [created_date] datetime2(0) NOT NULL,
    CONSTRAINT [PK_Course_Leave_Settlement] PRIMARY KEY CLUSTERED ([settlement_id]),
    CONSTRAINT [UX_CourseLeave_RequestGroup] UNIQUE NONCLUSTERED ([request_group_id]),
    CONSTRAINT [CK_CourseLeave_NonNegative] CHECK ([completed_class_count]>=(0) AND [completed_hours]>=(0) AND [hourly_rate]>=(0) AND [payable_amount]>=(0)),
    CONSTRAINT [CK_CourseLeave_Role] CHECK ([initiated_by_role]='Tutor' OR [initiated_by_role]='Student'),
    CONSTRAINT [FK_CourseLeave_Course] FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    CONSTRAINT [FK_CourseLeave_Fee] FOREIGN KEY ([fee_id]) REFERENCES dbo.[Student_Course_Fee] ([fee_id]),
    CONSTRAINT [FK_CourseLeave_RequestGroup] FOREIGN KEY ([request_group_id]) REFERENCES dbo.[Request_Group] ([request_group_id]),
    CONSTRAINT [FK_CourseLeave_Student] FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id]),
    CONSTRAINT [FK_CourseLeave_Tutor] FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id]),
    CONSTRAINT [FK_CourseLeave_User] FOREIGN KEY ([initiated_by_user_id]) REFERENCES dbo.[Users] ([user_id])
);
GO

-- 50. Course_Plan_Session
CREATE TABLE dbo.[Course_Plan_Session] (
    [session_id] int IDENTITY(1,1) NOT NULL,
    [plan_id] int NOT NULL,
    [class_number] int NOT NULL,
    [week_number] int NOT NULL,
    [class_date] date NOT NULL,
    [start_time] time(7) NOT NULL,
    [end_time] time(7) NOT NULL,
    [status] varchar(20) NOT NULL DEFAULT ('Scheduled'),
    [created_date] datetime NULL DEFAULT (getdate()),
    PRIMARY KEY CLUSTERED ([session_id]),
    UNIQUE NONCLUSTERED ([plan_id], [class_number]),
    CHECK ([start_time]<[end_time]),
    CHECK ([status]='Missed' OR [status]='Cancelled' OR [status]='Completed' OR [status]='Scheduled'),
    FOREIGN KEY ([plan_id]) REFERENCES dbo.[Request_Course_Plan] ([plan_id])
);
GO

-- 51. Group_Class_Attendance
CREATE TABLE dbo.[Group_Class_Attendance] (
    [attendance_id] int IDENTITY(1,1) NOT NULL,
    [group_class_id] int NOT NULL,
    [student_id] int NOT NULL,
    [attendance_status] varchar(20) NOT NULL,
    [marked_by_tutor_id] int NOT NULL,
    [marked_date] datetime NULL DEFAULT (getdate()),
    [remarks] varchar(300) NULL,
    [verification_status] varchar(20) NOT NULL CONSTRAINT [DF_Group_Class_Attendance_VerificationStatus] DEFAULT ('Accepted'),
    [rejection_reason] varchar(500) NULL,
    [submitted_date] datetime NULL,
    [verified_date] datetime NULL,
    [group_fee_id] int NULL,
    [admin_user_id] int NULL,
    [admin_note] nvarchar(500) NULL,
    [admin_date] datetime2(0) NULL,
    PRIMARY KEY CLUSTERED ([attendance_id]),
    CONSTRAINT [UQ_Group_Class_Attendance_Student] UNIQUE NONCLUSTERED ([group_class_id], [student_id]),
    CHECK ([attendance_status]='Excused' OR [attendance_status]='Late' OR [attendance_status]='Absent' OR [attendance_status]='Present'),
    CONSTRAINT [CK_Group_Class_Attendance_Verification] CHECK ([verification_status]='Rejected' OR [verification_status]='Accepted' OR [verification_status]='Pending'),
    CONSTRAINT [FK_Group_Class_Attendance_Class] FOREIGN KEY ([group_class_id]) REFERENCES dbo.[Group_Class] ([group_class_id]) ON DELETE CASCADE
);
GO

-- 52. Group_Class_Topic
CREATE TABLE dbo.[Group_Class_Topic] (
    [group_class_topic_id] int IDENTITY(1,1) NOT NULL,
    [group_class_id] int NOT NULL,
    [topic_id] int NOT NULL,
    [created_date] datetime NULL DEFAULT (getdate()),
    PRIMARY KEY CLUSTERED ([group_class_topic_id]),
    CONSTRAINT [UQ_Group_Class_Topic] UNIQUE NONCLUSTERED ([group_class_id], [topic_id]),
    CONSTRAINT [FK_Group_Class_Topic_Class] FOREIGN KEY ([group_class_id]) REFERENCES dbo.[Group_Class] ([group_class_id]) ON DELETE CASCADE,
    CONSTRAINT [FK_Group_Class_Topic_Topic] FOREIGN KEY ([topic_id]) REFERENCES dbo.[Course_Topic] ([topic_id])
);
GO

-- 53. Individual_Class_Attendance
CREATE TABLE dbo.[Individual_Class_Attendance] (
    [individual_attendance_id] int IDENTITY(1,1) NOT NULL,
    [request_id] int NOT NULL,
    [tutor_id] int NOT NULL,
    [student_id] int NOT NULL,
    [course_id] int NOT NULL,
    [class_date] date NOT NULL,
    [start_time] time(7) NOT NULL,
    [end_time] time(7) NOT NULL,
    [attendance_status] varchar(20) NOT NULL,
    [verification_status] varchar(20) NOT NULL CONSTRAINT [DF_ICA_VerificationStatus] DEFAULT ('Pending'),
    [rejection_reason] varchar(500) NULL,
    [remarks] varchar(300) NULL,
    [marked_by_tutor_id] int NOT NULL,
    [submitted_date] datetime NULL,
    [verified_date] datetime NULL,
    [updated_date] datetime NULL,
    [tutor_status] varchar(10) NOT NULL CONSTRAINT [DF_IndividualAttendance_Tutor] DEFAULT ('Present'),
    [admin_user_id] int NULL,
    [admin_note] nvarchar(500) NULL,
    [admin_date] datetime2(0) NULL,
    CONSTRAINT [PK_Individual_Class_Attendance] PRIMARY KEY CLUSTERED ([individual_attendance_id]),
    CONSTRAINT [UQ_ICA_Request] UNIQUE NONCLUSTERED ([request_id]),
    CONSTRAINT [CK_ICA_AttendanceStatus] CHECK ([attendance_status]='Excused' OR [attendance_status]='Late' OR [attendance_status]='Absent' OR [attendance_status]='Present'),
    CONSTRAINT [CK_ICA_Time] CHECK ([start_time]<[end_time]),
    CONSTRAINT [CK_IndividualAttendance_Tutor] CHECK ([tutor_status]='Absent' OR [tutor_status]='Present'),
    CONSTRAINT [CK_ICA_VerificationStatus] CHECK ([verification_status]='Rejected' OR [verification_status]='Accepted' OR [verification_status]='Pending'),
    CONSTRAINT [FK_ICA_Course] FOREIGN KEY ([course_id]) REFERENCES dbo.[Course] ([course_id]),
    CONSTRAINT [FK_ICA_Request] FOREIGN KEY ([request_id]) REFERENCES dbo.[Request] ([request_id]) ON DELETE CASCADE,
    CONSTRAINT [FK_ICA_Student] FOREIGN KEY ([student_id]) REFERENCES dbo.[Student] ([student_id]),
    CONSTRAINT [FK_ICA_Tutor] FOREIGN KEY ([tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id])
);
GO

-- 54. Makeup_Class_Student
CREATE TABLE dbo.[Makeup_Class_Student] (
    [makeup_student_id] int IDENTITY(1,1) NOT NULL,
    [makeup_class_id] int NOT NULL,
    [student_id] int NOT NULL,
    [invitation_status] varchar(20) NOT NULL DEFAULT ('Invited'),
    [attendance_status] varchar(20) NULL,
    [selected_date] datetime2(7) NULL,
    [remarks] varchar(300) NULL,
    [group_fee_id] int NULL,
    [verification_status] varchar(20) NULL,
    [rejection_reason] nvarchar(500) NULL,
    [submitted_date] datetime2(7) NULL,
    [verified_date] datetime2(7) NULL,
    [admin_user_id] int NULL,
    [admin_note] nvarchar(500) NULL,
    [admin_date] datetime2(0) NULL,
    PRIMARY KEY CLUSTERED ([makeup_student_id]),
    CONSTRAINT [UQ_Makeup_Class_Student] UNIQUE NONCLUSTERED ([makeup_class_id], [student_id]),
    CHECK ([attendance_status]='Excused' OR [attendance_status]='Late' OR [attendance_status]='Absent' OR [attendance_status]='Present'),
    CHECK ([invitation_status]='Rejected' OR [invitation_status]='Invited'),
    CONSTRAINT [CK_MakeupStudent_Verification] CHECK ([verification_status]='Rejected' OR [verification_status]='Accepted' OR [verification_status]='Pending'),
    CONSTRAINT [FK_Makeup_Class_Student_Class] FOREIGN KEY ([makeup_class_id]) REFERENCES dbo.[Makeup_Class] ([makeup_class_id]) ON DELETE CASCADE
);
GO

-- 55. Makeup_Class_Topic
CREATE TABLE dbo.[Makeup_Class_Topic] (
    [makeup_topic_id] int IDENTITY(1,1) NOT NULL,
    [makeup_class_id] int NOT NULL,
    [topic_id] int NOT NULL,
    PRIMARY KEY CLUSTERED ([makeup_topic_id]),
    CONSTRAINT [UQ_Makeup_Class_Topic] UNIQUE NONCLUSTERED ([makeup_class_id], [topic_id]),
    CONSTRAINT [FK_Makeup_Class_Topic_Class] FOREIGN KEY ([makeup_class_id]) REFERENCES dbo.[Makeup_Class] ([makeup_class_id]) ON DELETE CASCADE,
    CONSTRAINT [FK_Makeup_Class_Topic_Topic] FOREIGN KEY ([topic_id]) REFERENCES dbo.[Course_Topic] ([topic_id])
);
GO

-- 56. Payment
CREATE TABLE dbo.[Payment] (
    [payment_id] int IDENTITY(1,1) NOT NULL,
    [fee_id] int NULL,
    [amount] decimal(10,2) NULL,
    [payment_type] varchar(20) NULL,
    [payment_date] datetime NULL DEFAULT (getdate()),
    [parent_status] varchar(20) NULL,
    [tutor_status] varchar(20) NULL,
    [remarks] varchar(200) NULL,
    [submitted_by_user_id] int NULL,
    [transaction_reference] varchar(100) NULL,
    [payment_proof_path] varchar(500) NULL,
    [payment_status] varchar(20) NOT NULL CONSTRAINT [DF_Payment_PaymentStatus] DEFAULT ('Pending'),
    [rejection_reason] nvarchar(500) NULL,
    [reviewed_at] datetime2(0) NULL,
    [reviewed_by_tutor_id] int NULL,
    [account_id] int NULL,
    [paid_to_bank_name] varchar(100) NULL,
    [paid_to_account_holder] varchar(150) NULL,
    [paid_to_account_number] varchar(50) NULL,
    PRIMARY KEY CLUSTERED ([payment_id]),
    CONSTRAINT [CK_Payment_PaymentStatus] CHECK ([payment_status]='Rejected' OR [payment_status]='Accepted' OR [payment_status]='Pending'),
    FOREIGN KEY ([fee_id]) REFERENCES dbo.[Student_Course_Fee] ([fee_id]),
    CONSTRAINT [FK_Payment_ReviewedByTutor] FOREIGN KEY ([reviewed_by_tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id]),
    CONSTRAINT [FK_Payment_SubmittedByUser] FOREIGN KEY ([submitted_by_user_id]) REFERENCES dbo.[Users] ([user_id]),
    CONSTRAINT [FK_Payment_TutorPaymentAccount] FOREIGN KEY ([account_id]) REFERENCES dbo.[Tutor_Payment_Account] ([account_id])
);
GO

-- 57. Request_Slot
CREATE TABLE dbo.[Request_Slot] (
    [request_slot_id] int IDENTITY(1,1) NOT NULL,
    [request_id] int NOT NULL,
    [day] varchar(20) NOT NULL,
    [start_time] time(7) NOT NULL,
    [end_time] time(7) NOT NULL,
    [created_date] datetime NULL DEFAULT (getdate()),
    PRIMARY KEY CLUSTERED ([request_slot_id]),
    CHECK ([start_time]<[end_time]),
    FOREIGN KEY ([request_id]) REFERENCES dbo.[Request] ([request_id])
);
GO

-- 58. Tutor_Replacement_Class_Transfer
CREATE TABLE dbo.[Tutor_Replacement_Class_Transfer] (
    [class_transfer_id] int IDENTITY(1,1) NOT NULL,
    [replacement_request_id] int NOT NULL,
    [class_request_id] int NOT NULL,
    [from_tutor_id] int NOT NULL,
    [to_tutor_id] int NOT NULL,
    [transferred_at] datetime2(0) NOT NULL CONSTRAINT [DF_ClassTransfer_TransferredAt] DEFAULT (sysutcdatetime()),
    CONSTRAINT [PK_TutorReplacementClassTransfer] PRIMARY KEY CLUSTERED ([class_transfer_id]),
    CONSTRAINT [UQ_ClassTransfer_OncePerClass] UNIQUE NONCLUSTERED ([class_request_id]),
    CONSTRAINT [FK_ClassTransfer_Class] FOREIGN KEY ([class_request_id]) REFERENCES dbo.[Request] ([request_id]),
    CONSTRAINT [FK_ClassTransfer_FromTutor] FOREIGN KEY ([from_tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id]),
    CONSTRAINT [FK_ClassTransfer_Replacement] FOREIGN KEY ([replacement_request_id]) REFERENCES dbo.[Tutor_Replacement_Request] ([replacement_request_id]),
    CONSTRAINT [FK_ClassTransfer_ToTutor] FOREIGN KEY ([to_tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id])
);
GO

-- 59. Assessment_Mark_Correction
CREATE TABLE dbo.[Assessment_Mark_Correction] (
    [correction_id] int IDENTITY(1,1) NOT NULL,
    [assessment_student_id] int NOT NULL,
    [old_marks] decimal(7,2) NULL,
    [old_is_absent] bit NOT NULL,
    [new_marks] decimal(7,2) NULL,
    [new_is_absent] bit NOT NULL,
    [reason] nvarchar(500) NOT NULL,
    [corrected_by_tutor_id] int NOT NULL,
    [corrected_at] datetime2(0) NOT NULL CONSTRAINT [DF_MarkCorrection_At] DEFAULT (sysutcdatetime()),
    CONSTRAINT [PK_Assessment_Mark_Correction] PRIMARY KEY CLUSTERED ([correction_id]),
    CONSTRAINT [FK_MarkCorrection_Student] FOREIGN KEY ([assessment_student_id]) REFERENCES dbo.[Assessment_Student] ([assessment_student_id]),
    CONSTRAINT [FK_MarkCorrection_Tutor] FOREIGN KEY ([corrected_by_tutor_id]) REFERENCES dbo.[Tutor] ([tutor_id])
);
GO

-- 60. Assessment_Submission_File
CREATE TABLE dbo.[Assessment_Submission_File] (
    [file_id] int IDENTITY(1,1) NOT NULL,
    [assessment_student_id] int NOT NULL,
    [original_name] nvarchar(255) NOT NULL,
    [stored_name] varchar(100) NOT NULL,
    [content_type] varchar(100) NOT NULL,
    [size_bytes] bigint NOT NULL,
    [uploaded_at] datetime2(0) NOT NULL CONSTRAINT [DF_SubmissionFile_Uploaded] DEFAULT (sysutcdatetime()),
    [is_current] bit NOT NULL CONSTRAINT [DF_SubmissionFile_Current] DEFAULT ((1)),
    CONSTRAINT [PK_Assessment_Submission_File] PRIMARY KEY CLUSTERED ([file_id]),
    CONSTRAINT [FK_SubmissionFile_Student] FOREIGN KEY ([assessment_student_id]) REFERENCES dbo.[Assessment_Student] ([assessment_student_id])
);
GO

-- 61. Complaint_Status_History
CREATE TABLE dbo.[Complaint_Status_History] (
    [complaint_status_history_id] int IDENTITY(1,1) NOT NULL,
    [complaint_id] int NOT NULL,
    [previous_status] varchar(20) NULL,
    [new_status] varchar(20) NOT NULL,
    [admin_response] nvarchar(4000) NULL,
    [changed_by_user_id] int NOT NULL,
    [changed_by_role] varchar(20) NOT NULL,
    [created_at] datetime2(0) NOT NULL CONSTRAINT [DF_ComplaintHistory_CreatedAt] DEFAULT (sysutcdatetime()),
    CONSTRAINT [PK_Complaint_Status_History] PRIMARY KEY CLUSTERED ([complaint_status_history_id]),
    CONSTRAINT [CK_ComplaintHistory_ActorRole] CHECK ([changed_by_role]='Admin' OR [changed_by_role]='Parent' OR [changed_by_role]='Tutor' OR [changed_by_role]='Student'),
    CONSTRAINT [CK_ComplaintHistory_NewStatus] CHECK ([new_status]='Rejected' OR [new_status]='Resolved' OR [new_status]='UnderReview' OR [new_status]='Pending'),
    CONSTRAINT [CK_ComplaintHistory_PreviousStatus] CHECK ([previous_status] IS NULL OR ([previous_status]='Rejected' OR [previous_status]='Resolved' OR [previous_status]='UnderReview' OR [previous_status]='Pending')),
    CONSTRAINT [FK_ComplaintHistory_Complaint] FOREIGN KEY ([complaint_id]) REFERENCES dbo.[Complaint] ([complaint_id]),
    CONSTRAINT [FK_ComplaintHistory_User] FOREIGN KEY ([changed_by_user_id]) REFERENCES dbo.[Users] ([user_id])
);
GO

-- 62. Individual_Class_Topic
CREATE TABLE dbo.[Individual_Class_Topic] (
    [individual_class_topic_id] int IDENTITY(1,1) NOT NULL,
    [individual_attendance_id] int NOT NULL,
    [topic_id] int NOT NULL,
    [created_date] datetime NULL CONSTRAINT [DF_ICT_CreatedDate] DEFAULT (getdate()),
    CONSTRAINT [PK_Individual_Class_Topic] PRIMARY KEY CLUSTERED ([individual_class_topic_id]),
    CONSTRAINT [UQ_ICT] UNIQUE NONCLUSTERED ([individual_attendance_id], [topic_id]),
    CONSTRAINT [FK_ICT_Attendance] FOREIGN KEY ([individual_attendance_id]) REFERENCES dbo.[Individual_Class_Attendance] ([individual_attendance_id]) ON DELETE CASCADE,
    CONSTRAINT [FK_ICT_Topic] FOREIGN KEY ([topic_id]) REFERENCES dbo.[Course_Topic] ([topic_id])
);
GO

-- 63. Notification
CREATE TABLE dbo.[Notification] (
    [notification_id] bigint IDENTITY(1,1) NOT NULL,
    [user_id] int NOT NULL,
    [notification_type] varchar(40) NOT NULL,
    [title] nvarchar(160) NOT NULL,
    [message] nvarchar(1000) NOT NULL,
    [related_request_id] int NULL,
    [related_payment_id] int NULL,
    [related_class_id] int NULL,
    [is_read] bit NOT NULL CONSTRAINT [DF_Notification_IsRead] DEFAULT ((0)),
    [created_at] datetime2(0) NOT NULL CONSTRAINT [DF_Notification_CreatedAt] DEFAULT (sysutcdatetime()),
    [read_at] datetime2(0) NULL,
    [dedupe_key] varchar(200) NOT NULL,
    [action_route] varchar(80) NULL,
    [action_id] int NULL,
    CONSTRAINT [PK_Notification] PRIMARY KEY CLUSTERED ([notification_id]),
    CONSTRAINT [CK_Notification_ReadAt] CHECK ([is_read]=(0) AND [read_at] IS NULL OR [is_read]=(1) AND [read_at] IS NOT NULL),
    CONSTRAINT [CK_Notification_Type] CHECK ([notification_type]='TutorRecommendation' OR [notification_type]='GroupFee' OR [notification_type]='TutorReplacement' OR [notification_type]='AttendanceRejected' OR [notification_type]='AttendanceAccepted' OR [notification_type]='AttendanceSubmitted' OR [notification_type]='MonthlyReportAvailable' OR [notification_type]='PerformanceBelowThreshold' OR [notification_type]='MarksCorrected' OR [notification_type]='ResultPublished' OR [notification_type]='AssignmentReviewed' OR [notification_type]='AssignmentSubmitted' OR [notification_type]='AssignmentDeadline' OR [notification_type]='AssignmentPublished' OR [notification_type]='AssessmentFailed' OR [notification_type]='AssessmentCreated' OR [notification_type]='ClassCancellationRejected' OR [notification_type]='ClassCancellationApproved' OR [notification_type]='ClassCancellationRequested' OR [notification_type]='MakeupCancelled' OR [notification_type]='MakeupScheduled' OR [notification_type]='PaymentRejected' OR [notification_type]='PaymentConfirmed' OR [notification_type]='PaymentRecorded' OR [notification_type]='ClassRescheduled' OR [notification_type]='UpcomingClassReminder' OR [notification_type]='RequestRejected' OR [notification_type]='RequestAccepted' OR [notification_type]='NewTutorRequest' OR [notification_type]='TutorLeave' OR [notification_type]='StudyReminder' OR [notification_type]='StudyRecommendation' OR [notification_type]='TutorMonitoring' OR [notification_type]='Announcement' OR [notification_type]='LessonPlan' OR [notification_type]='ClassFeedback' OR [notification_type]='GoalReminder' OR [notification_type]='PasswordReset' OR [notification_type]='SupportReply' OR [notification_type]='ParentMessage' OR [notification_type]='StudyMaterial' OR [notification_type]='FeedbackReply' OR [notification_type]='CourseRestriction' OR [notification_type]='TopicFeedback' OR [notification_type]='TopicStudy' OR [notification_type]='TutorWarning' OR [notification_type]='ClassArrival' OR [notification_type]='FeeChoice'),
    CONSTRAINT [FK_Notification_ClassRequest] FOREIGN KEY ([related_class_id]) REFERENCES dbo.[Request] ([request_id]),
    CONSTRAINT [FK_Notification_Payment] FOREIGN KEY ([related_payment_id]) REFERENCES dbo.[Payment] ([payment_id]),
    CONSTRAINT [FK_Notification_Request] FOREIGN KEY ([related_request_id]) REFERENCES dbo.[Request] ([request_id]),
    CONSTRAINT [FK_Notification_User] FOREIGN KEY ([user_id]) REFERENCES dbo.[Users] ([user_id])
);
GO

-- 64. Payment_Admin_Audit
CREATE TABLE dbo.[Payment_Admin_Audit] (
    [audit_id] int IDENTITY(1,1) NOT NULL,
    [payment_id] int NOT NULL,
    [admin_user_id] int NOT NULL,
    [action] varchar(30) NOT NULL,
    [previous_status] varchar(20) NOT NULL,
    [new_status] varchar(20) NOT NULL,
    [confirmation_reference] nvarchar(100) NOT NULL,
    [note] nvarchar(500) NULL,
    [created_at] datetime2(0) NOT NULL CONSTRAINT [DF_PaymentAdminAudit_Created] DEFAULT (sysutcdatetime()),
    CONSTRAINT [PK_Payment_Admin_Audit] PRIMARY KEY CLUSTERED ([audit_id]),
    CONSTRAINT [UQ_PaymentAdminAudit_Action] UNIQUE NONCLUSTERED ([payment_id], [action]),
    CONSTRAINT [FK_PaymentAdminAudit_Admin] FOREIGN KEY ([admin_user_id]) REFERENCES dbo.[Users] ([user_id]),
    CONSTRAINT [FK_PaymentAdminAudit_Payment] FOREIGN KEY ([payment_id]) REFERENCES dbo.[Payment] ([payment_id])
);
GO

/* ============================ LATER FEATURES ============================ */

/* ---------- Personalized study plan ---------- */

-- One row per student: study time, goals and reminder choices.
CREATE TABLE dbo.Study_Preference
(
    student_id           int NOT NULL CONSTRAINT PK_Study_Preference PRIMARY KEY
                             CONSTRAINT FK_Study_Preference_Student REFERENCES dbo.Student(student_id),
    daily_minutes        int NOT NULL,
    study_days           varchar(30) NOT NULL,   -- for example Mon,Tue,Wed
    preferred_time       time(0) NULL,
    weekly_goal_minutes  int NOT NULL,
    target_date          date NULL,
    remind_daily         bit NOT NULL CONSTRAINT DF_Study_Preference_daily DEFAULT (1),
    remind_weekly        bit NOT NULL CONSTRAINT DF_Study_Preference_weekly DEFAULT (1),
    remind_assessments   bit NOT NULL CONSTRAINT DF_Study_Preference_assessments DEFAULT (1),
    remind_revision      bit NOT NULL CONSTRAINT DF_Study_Preference_revision DEFAULT (1),
    created_at           datetime2(0) NOT NULL CONSTRAINT DF_Study_Preference_created DEFAULT (SYSUTCDATETIME()),
    updated_at           datetime2(0) NOT NULL CONSTRAINT DF_Study_Preference_updated DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT CK_Study_Preference_daily CHECK (daily_minutes BETWEEN 20 AND 480),
    CONSTRAINT CK_Study_Preference_goal CHECK (weekly_goal_minutes BETWEEN 0 AND 3360)
);
GO

-- Advice from a tutor. The student adds it to the plan or dismisses it.
CREATE TABLE dbo.Study_Recommendation
(
    recommendation_id  int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Study_Recommendation PRIMARY KEY,
    student_id         int NOT NULL CONSTRAINT FK_Study_Recommendation_Student REFERENCES dbo.Student(student_id),
    tutor_id           int NOT NULL CONSTRAINT FK_Study_Recommendation_Tutor REFERENCES dbo.Tutor(tutor_id),
    course_id          int NOT NULL CONSTRAINT FK_Study_Recommendation_Course REFERENCES dbo.Course(course_id),
    topic_id           int NULL CONSTRAINT FK_Study_Recommendation_Topic REFERENCES dbo.Course_Topic(topic_id),
    kind               varchar(20) NOT NULL,
    message            nvarchar(1000) NULL,
    status             varchar(20) NOT NULL CONSTRAINT DF_Study_Recommendation_status DEFAULT ('Pending'),
    created_at         datetime2(0) NOT NULL CONSTRAINT DF_Study_Recommendation_created DEFAULT (SYSUTCDATETIME()),
    responded_at       datetime2(0) NULL,
    CONSTRAINT CK_Study_Recommendation_kind CHECK (kind IN ('Practice','Revision','PlanChange','Feedback')),
    CONSTRAINT CK_Study_Recommendation_status CHECK (status IN ('Pending','Accepted','Dismissed')),
    CONSTRAINT CK_Study_Recommendation_content CHECK
        ((kind IN ('Practice','Revision') AND topic_id IS NOT NULL)
         OR (kind IN ('PlanChange','Feedback') AND message IS NOT NULL))
);
CREATE INDEX IX_Study_Recommendation_student ON dbo.Study_Recommendation(student_id, status);
GO

-- Self-study only. This is never attendance and never marks a topic as taught.
CREATE TABLE dbo.Study_Task
(
    study_task_id             int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Study_Task PRIMARY KEY,
    student_id                int NOT NULL CONSTRAINT FK_Study_Task_Student REFERENCES dbo.Student(student_id),
    course_id                 int NOT NULL CONSTRAINT FK_Study_Task_Course REFERENCES dbo.Course(course_id),
    topic_id                  int NOT NULL CONSTRAINT FK_Study_Task_Topic REFERENCES dbo.Course_Topic(topic_id),
    activity                  varchar(20) NOT NULL,
    task_date                 date NOT NULL,
    minutes                   int NOT NULL,
    priority                  varchar(10) NOT NULL,
    status                    varchar(20) NOT NULL CONSTRAINT DF_Study_Task_status DEFAULT ('Pending'),
    reason                    nvarchar(300) NOT NULL,
    is_fixed                  bit NOT NULL CONSTRAINT DF_Study_Task_fixed DEFAULT (0),
    rescheduled_from_task_id  int NULL CONSTRAINT FK_Study_Task_Previous REFERENCES dbo.Study_Task(study_task_id),
    recommendation_id         int NULL CONSTRAINT FK_Study_Task_Recommendation
                                  REFERENCES dbo.Study_Recommendation(recommendation_id),
    created_at                datetime2(0) NOT NULL CONSTRAINT DF_Study_Task_created DEFAULT (SYSUTCDATETIME()),
    completed_at              datetime2(0) NULL,
    updated_at                datetime2(0) NOT NULL CONSTRAINT DF_Study_Task_updated DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT CK_Study_Task_activity CHECK (activity IN ('Study','Practice','Revision')),
    CONSTRAINT CK_Study_Task_priority CHECK (priority IN ('High','Medium','Low')),
    CONSTRAINT CK_Study_Task_minutes CHECK (minutes BETWEEN 1 AND 480),
    CONSTRAINT CK_Study_Task_status CHECK (status IN ('Pending','Completed','Rescheduled','Removed')),
    CONSTRAINT CK_Study_Task_completed CHECK
        ((status = 'Completed' AND completed_at IS NOT NULL) OR (status <> 'Completed' AND completed_at IS NULL))
);
CREATE INDEX IX_Study_Task_student ON dbo.Study_Task(student_id, task_date);
-- The same topic cannot be planned twice on one day.
CREATE UNIQUE INDEX UX_Study_Task_live ON dbo.Study_Task(student_id, topic_id, task_date)
    WHERE status IN ('Pending','Completed');
GO

/* ---------- Tutor monitoring ---------- */

CREATE TABLE dbo.Tutor_Monitoring
(
    monitoring_id       int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Tutor_Monitoring PRIMARY KEY,
    tutor_id            int NOT NULL CONSTRAINT FK_Tutor_Monitoring_Tutor REFERENCES dbo.Tutor(tutor_id),
    started_by_user_id  int NOT NULL CONSTRAINT FK_Tutor_Monitoring_Admin REFERENCES dbo.Users(user_id),
    reason              varchar(80) NOT NULL,
    description         nvarchar(2000) NOT NULL,
    priority            varchar(10) NOT NULL CONSTRAINT DF_Tutor_Monitoring_priority DEFAULT ('Medium'),
    start_date          date NOT NULL,
    end_date            date NULL,
    status              varchar(20) NOT NULL CONSTRAINT DF_Tutor_Monitoring_status DEFAULT ('Active'),
    resolution          nvarchar(2000) NULL,
    resolved_at         datetime2(0) NULL,
    created_at          datetime2(0) NOT NULL CONSTRAINT DF_Tutor_Monitoring_created DEFAULT (SYSUTCDATETIME()),
    updated_at          datetime2(0) NOT NULL CONSTRAINT DF_Tutor_Monitoring_updated DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT CK_Tutor_Monitoring_status CHECK (status IN ('Active','UnderReview','Cleared','Suspended')),
    CONSTRAINT CK_Tutor_Monitoring_priority CHECK (priority IN ('Low','Medium','High')),
    CONSTRAINT CK_Tutor_Monitoring_dates CHECK (end_date IS NULL OR end_date >= start_date),
    CONSTRAINT CK_Tutor_Monitoring_resolved CHECK
        ((status = 'Cleared' AND resolved_at IS NOT NULL AND resolution IS NOT NULL)
         OR (status <> 'Cleared' AND resolved_at IS NULL AND resolution IS NULL))
);
CREATE INDEX IX_Tutor_Monitoring_tutor ON dbo.Tutor_Monitoring(tutor_id, created_at);
-- One open case per tutor; cleared cases stay as history.
CREATE UNIQUE INDEX UX_Tutor_Monitoring_open ON dbo.Tutor_Monitoring(tutor_id) WHERE status <> 'Cleared';
GO

CREATE TABLE dbo.Tutor_Monitoring_History
(
    history_id          int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Tutor_Monitoring_History PRIMARY KEY,
    monitoring_id       int NOT NULL CONSTRAINT FK_Tutor_Monitoring_History_Case REFERENCES dbo.Tutor_Monitoring(monitoring_id),
    entry_type          varchar(20) NOT NULL,
    previous_status     varchar(20) NULL,
    new_status          varchar(20) NULL,
    details             nvarchar(2500) NOT NULL,
    changed_by_user_id  int NOT NULL CONSTRAINT FK_Tutor_Monitoring_History_User REFERENCES dbo.Users(user_id),
    created_at          datetime2(0) NOT NULL CONSTRAINT DF_Tutor_Monitoring_History_created DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT CK_Tutor_Monitoring_History_type CHECK
        (entry_type IN ('Started','StatusChange','Note','Edited','ProfileChange'))
);
CREATE INDEX IX_Tutor_Monitoring_History_case ON dbo.Tutor_Monitoring_History(monitoring_id, created_at);
GO

/* ---------- Requests to study one topic ---------- */

CREATE TABLE dbo.Topic_Study_Request (
    topic_request_id int IDENTITY(1,1) PRIMARY KEY,
    student_id       int NOT NULL REFERENCES dbo.Student(student_id),
    tutor_id         int NOT NULL REFERENCES dbo.Tutor(tutor_id),
    course_id        int NOT NULL REFERENCES dbo.Course(course_id),
    topic_id         int NOT NULL REFERENCES dbo.Course_Topic(topic_id),
    level            varchar(20) NOT NULL,
    problem          nvarchar(1000) NULL,
    sessions         int NOT NULL CHECK (sessions BETWEEN 1 AND 8),   -- one hour each
    hourly_rate      decimal(10,2) NOT NULL,                          -- fixed when sent
    fee_multiplier   decimal(4,2) NOT NULL,
    estimated_fee    decimal(10,2) NOT NULL,
    status           varchar(10) NOT NULL
        CHECK (status IN ('Pending','Suggested','Accepted','Rejected','Cancelled','Expired')),
    reason           nvarchar(500) NULL,                              -- rejection or tutor's note
    request_group_id int NULL REFERENCES dbo.Request_Group(request_group_id),  -- the booked classes
    created_at       datetime2(0) NOT NULL,                           -- UTC
    responded_at     datetime2(0) NULL
);

CREATE UNIQUE INDEX UX_Topic_Study_Request_Open ON dbo.Topic_Study_Request(student_id, topic_id)
    WHERE status IN ('Pending','Suggested');
GO

CREATE TABLE dbo.Topic_Study_Session (
    session_id       int IDENTITY(1,1) PRIMARY KEY,
    topic_request_id int NOT NULL REFERENCES dbo.Topic_Study_Request(topic_request_id) ON DELETE CASCADE,
    class_date       date NOT NULL,
    time             varchar(20) NOT NULL,
    is_suggestion    bit NOT NULL DEFAULT 0                           -- 1: offered by the tutor
);
GO

/* ---------- Topic feedback and one-to-one make-up topics ---------- */

CREATE TABLE dbo.Topic_Feedback (
    topic_feedback_id int IDENTITY(1,1) PRIMARY KEY,
    student_id  int NOT NULL REFERENCES dbo.Student(student_id),
    tutor_id    int NOT NULL REFERENCES dbo.Tutor(tutor_id),
    course_id   int NOT NULL REFERENCES dbo.Course(course_id),
    topic_id    int NOT NULL REFERENCES dbo.Course_Topic(topic_id),
    class_kind  varchar(10) NOT NULL CHECK (class_kind IN ('Individual','Group','Makeup')),
    class_id    int NOT NULL,          -- attendance / group class / make-up class id, by kind
    class_date  date NOT NULL,
    feedback_by varchar(10) NOT NULL CHECK (feedback_by IN ('Student','Tutor')),
    rating      int NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment     varchar(255) NOT NULL,
    feedback_date datetime NOT NULL,   -- UTC, as in Feedback
    CONSTRAINT UX_Topic_Feedback UNIQUE (class_kind, class_id, topic_id, student_id, feedback_by)
);
GO

CREATE TABLE dbo.Request_Makeup_Topic (
    request_id int NOT NULL REFERENCES dbo.Request(request_id) ON DELETE CASCADE,  -- the make-up class
    topic_id   int NOT NULL REFERENCES dbo.Course_Topic(topic_id),
    PRIMARY KEY (request_id, topic_id)
);
GO

/* ---------- Restricting one course of a tutor ---------- */

CREATE TABLE dbo.Course_Restriction (
    restriction_id     int IDENTITY(1,1) PRIMARY KEY,
    tutor_id           int NOT NULL REFERENCES dbo.Tutor(tutor_id),
    course_id          int NOT NULL REFERENCES dbo.Course(course_id),
    source             varchar(10) NOT NULL CHECK (source IN ('Automatic','Manual')),
    reason             nvarchar(1000) NOT NULL,
    start_at           datetime2(0) NOT NULL,      -- all times here are UTC
    end_at             datetime2(0) NULL,          -- NULL: until the Admin restores it
    ended_at           datetime2(0) NULL,          -- NULL: still in force
    end_type           varchar(10) NULL CHECK (end_type IN ('Restored','Expired')),
    ended_by_user_id   int NULL,
    end_note           nvarchar(1000) NULL,
    created_by_user_id int NULL,                   -- NULL: the system
    average_rating     decimal(3,2) NULL,          -- figures when it was applied
    rating_count       int NOT NULL DEFAULT 0,
    complaint_count    int NOT NULL DEFAULT 0,
    request_status     varchar(10) NULL CHECK (request_status IN ('Pending','MoreInfo','Rejected','Approved')),
    request_message    nvarchar(1000) NULL,        -- the tutor's restoration request
    request_reply      nvarchar(1000) NULL,        -- the Admin's answer
    requested_at       datetime2(0) NULL
);

CREATE UNIQUE INDEX UX_Course_Restriction_Open ON dbo.Course_Restriction(tutor_id, course_id) WHERE ended_at IS NULL;
GO

CREATE TABLE dbo.Course_Restriction_History (
    history_id         int IDENTITY(1,1) PRIMARY KEY,
    restriction_id     int NOT NULL REFERENCES dbo.Course_Restriction(restriction_id),
    action             varchar(30) NOT NULL,
    details            nvarchar(2000) NOT NULL,
    changed_by_user_id int NULL,
    created_at         datetime2(0) NOT NULL
);
GO

CREATE TABLE dbo.Course_Restriction_Setting (
    setting_id         tinyint NOT NULL PRIMARY KEY CHECK (setting_id = 1),
    auto_enabled       bit NOT NULL,
    min_feedback       int NOT NULL,
    min_rating         decimal(3,2) NOT NULL,
    feedback_days      int NOT NULL,
    failures_needed    int NOT NULL,
    days_between       int NOT NULL,
    min_complaints     int NOT NULL,
    complaint_days     int NOT NULL,
    restriction_days   int NULL,                   -- NULL: until the Admin restores it
    updated_by_user_id int NULL,
    updated_at         datetime2(0) NULL
);
GO

CREATE TABLE dbo.Course_Performance_Check (
    tutor_id           int NOT NULL REFERENCES dbo.Tutor(tutor_id),
    course_id          int NOT NULL REFERENCES dbo.Course(course_id),
    fail_count         int NOT NULL,
    last_failed_at     datetime2(0) NULL,
    evidence_since     datetime2(0) NULL,          -- older evidence is not counted again
    PRIMARY KEY (tutor_id, course_id)
);
GO

CREATE TABLE dbo.Course_Restriction_Stay (
    restriction_id     int NOT NULL REFERENCES dbo.Course_Restriction(restriction_id),
    student_id         int NOT NULL REFERENCES dbo.Student(student_id),
    created_at         datetime2(0) NOT NULL,
    PRIMARY KEY (restriction_id, student_id)
);
GO

/* ---------- Admin settings ---------- */

CREATE TABLE dbo.App_Setting (
    setting_id                  INT          NOT NULL CONSTRAINT PK_App_Setting PRIMARY KEY CONSTRAINT CK_App_Setting_One CHECK (setting_id = 1),
    tutors_per_lt_room          INT          NOT NULL CONSTRAINT CK_App_Setting_Tutors CHECK (tutors_per_lt_room BETWEEN 1 AND 50),
    students_per_group          INT          NOT NULL CONSTRAINT CK_App_Setting_Students CHECK (students_per_group BETWEEN 2 AND 100),
    attendance_auto_accept_days INT          NOT NULL CONSTRAINT CK_App_Setting_Days CHECK (attendance_auto_accept_days BETWEEN 1 AND 30),
    max_radius_km               DECIMAL(6,2) NOT NULL CONSTRAINT CK_App_Setting_Radius CHECK (max_radius_km BETWEEN 1 AND 500),
    extended_fee_multiplier     DECIMAL(4,2) NOT NULL CONSTRAINT CK_App_Setting_Multiplier CHECK (extended_fee_multiplier BETWEEN 1 AND 10),
    quiz_pass_percentage        DECIMAL(5,2) NOT NULL CONSTRAINT CK_App_Setting_Pass CHECK (quiz_pass_percentage BETWEEN 1 AND 100),
    reminder_lead_minutes       INT          NOT NULL CONSTRAINT CK_App_Setting_Lead CHECK (reminder_lead_minutes BETWEEN 5 AND 120)
);
GO

/* ---------- Tutor performance: arrival, lateness, late-class fees and warnings ---------- */

CREATE TABLE dbo.Tutor_Performance_Setting
(
    setting_id        int NOT NULL CONSTRAINT PK_Tutor_Performance_Setting PRIMARY KEY
                      CONSTRAINT CK_Tutor_Performance_Setting_one CHECK (setting_id = 1),
    started_on        date NOT NULL,   -- classes before this date are never counted
    grace_minutes     int NOT NULL,
    window_days       int NOT NULL,
    response_days     int NOT NULL,
    absence_warning   int NOT NULL,
    absence_official  int NOT NULL,
    absence_review    int NOT NULL,
    late_warning      int NOT NULL,
    late_official     int NOT NULL,
    min_feedback      int NOT NULL,
    min_rating        decimal(3,2) NOT NULL,
    min_complaints    int NOT NULL,
    improvement_days  int NOT NULL
);
GO

-- One row per session the tutor held, so a group arrival is stored once. Pakistan local time.
CREATE TABLE dbo.Class_Session_Timing
(
    timing_id   int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Class_Session_Timing PRIMARY KEY,
    tutor_id    int NOT NULL CONSTRAINT FK_Class_Session_Timing_Tutor REFERENCES dbo.Tutor(tutor_id),
    class_date  date NOT NULL,
    start_time  time(0) NOT NULL,
    end_time    time(0) NOT NULL,
    arrived_at  datetime2(0) NULL,
    ended_at    datetime2(0) NULL,
    CONSTRAINT UX_Class_Session_Timing UNIQUE (tutor_id, class_date, start_time)
);
GO

CREATE TABLE dbo.Tutor_Incident
(
    incident_id          int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Tutor_Incident PRIMARY KEY,
    tutor_id             int NOT NULL CONSTRAINT FK_Tutor_Incident_Tutor REFERENCES dbo.Tutor(tutor_id),
    class_date           date NOT NULL,
    start_time           time(0) NOT NULL,
    end_time             time(0) NOT NULL,
    class_kind           varchar(10) NOT NULL,
    incident_type        varchar(10) NOT NULL,
    minutes              int NOT NULL,
    status               varchar(10) NOT NULL,
    reported_by_user_id  int NULL CONSTRAINT FK_Tutor_Incident_Reporter REFERENCES dbo.Users(user_id),
    report_note          nvarchar(500) NULL,
    tutor_reply          nvarchar(500) NULL,
    admin_user_id        int NULL CONSTRAINT FK_Tutor_Incident_Admin REFERENCES dbo.Users(user_id),
    admin_note           nvarchar(500) NULL,
    created_at           datetime2(0) NOT NULL,
    verified_at          datetime2(0) NULL,
    CONSTRAINT CK_Tutor_Incident_type CHECK (incident_type IN ('Absent','Late','LeftEarly')),
    CONSTRAINT CK_Tutor_Incident_status CHECK (status IN ('Reported','Disputed','Verified','Dismissed')),
    CONSTRAINT UX_Tutor_Incident UNIQUE (tutor_id, class_date, start_time, incident_type)
);
CREATE INDEX IX_Tutor_Incident_status ON dbo.Tutor_Incident(status, created_at);
GO

-- The fee of one student for one class the tutor was late for. choice NULL = not charged yet.
CREATE TABLE dbo.Class_Fee_Choice
(
    choice_id           int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Class_Fee_Choice PRIMARY KEY,
    class_kind          varchar(10) NOT NULL,
    attendance_id       int NOT NULL,
    student_id          int NOT NULL CONSTRAINT FK_Class_Fee_Choice_Student REFERENCES dbo.Student(student_id),
    tutor_id            int NOT NULL CONSTRAINT FK_Class_Fee_Choice_Tutor REFERENCES dbo.Tutor(tutor_id),
    class_date          date NOT NULL,
    start_time          time(0) NOT NULL,
    scheduled_minutes   int NOT NULL,
    taught_minutes      int NOT NULL,
    full_amount         decimal(10,2) NOT NULL,
    adjusted_amount     decimal(10,2) NOT NULL,
    satisfied           bit NULL,
    choice              varchar(10) NULL,
    settled_by          varchar(10) NULL,
    chosen_by_user_id   int NULL,
    chosen_at           datetime2(0) NULL,
    due_by              datetime2(0) NULL,
    created_at          datetime2(0) NOT NULL,
    CONSTRAINT CK_Class_Fee_Choice_kind CHECK (class_kind IN ('individual','group','makeup')),
    CONSTRAINT CK_Class_Fee_Choice_choice CHECK (choice IS NULL OR choice IN ('Full','Adjustment')),
    CONSTRAINT UX_Class_Fee_Choice UNIQUE (class_kind, attendance_id)
);
CREATE INDEX IX_Class_Fee_Choice_student ON dbo.Class_Fee_Choice(student_id, choice);
GO

CREATE TABLE dbo.Tutor_Warning
(
    warning_id        int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Tutor_Warning PRIMARY KEY,
    tutor_id          int NOT NULL CONSTRAINT FK_Tutor_Warning_Tutor REFERENCES dbo.Tutor(tutor_id),
    category          varchar(15) NOT NULL,
    stage             int NOT NULL,
    reason            nvarchar(500) NOT NULL,
    trigger_key       varchar(80) NOT NULL,
    monitoring_id     int NULL CONSTRAINT FK_Tutor_Warning_Case REFERENCES dbo.Tutor_Monitoring(monitoring_id),
    monitoring_until  date NOT NULL,
    status            varchar(10) NOT NULL,
    created_at        datetime2(0) NOT NULL,
    CONSTRAINT CK_Tutor_Warning_category CHECK (category IN ('Attendance','Punctuality','Teaching','Safety')),
    CONSTRAINT CK_Tutor_Warning_status CHECK (status IN ('Open','Improved','Escalated')),
    CONSTRAINT UX_Tutor_Warning UNIQUE (tutor_id, trigger_key)
);
GO

/* ---------- Tutor leave and extra skills ---------- */

CREATE TABLE dbo.Tutor_Leave (
    leave_id    int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Tutor_Leave PRIMARY KEY,
    tutor_id    int NOT NULL CONSTRAINT FK_Tutor_Leave_Tutor REFERENCES dbo.Tutor(tutor_id),
    start_date  date NOT NULL,
    end_date    date NULL,
    start_time  time(0) NULL,
    end_time    time(0) NULL,
    week_day    varchar(3) NULL,          -- set for a leave that repeats every week
    reason      varchar(30) NOT NULL,
    note        nvarchar(300) NULL,
    created_at  datetime2(7) NOT NULL DEFAULT (SYSDATETIME()),
    CONSTRAINT CK_Tutor_Leave_dates CHECK
        ((week_day IS NULL AND end_date IS NOT NULL AND end_date >= start_date) OR (week_day IS NOT NULL AND end_date IS NULL)),
    CONSTRAINT CK_Tutor_Leave_times CHECK
        ((start_time IS NULL AND end_time IS NULL) OR (start_time IS NOT NULL AND end_time IS NOT NULL AND end_time > start_time)),
    CONSTRAINT CK_Tutor_Leave_weekday CHECK (week_day IS NULL OR week_day IN ('Mon','Tue','Wed','Thu','Fri','Sat','Sun'))
);
CREATE INDEX IX_Tutor_Leave_tutor ON dbo.Tutor_Leave(tutor_id, start_date);
GO

CREATE TABLE dbo.Tutor_Extra_Skill (
    skill_id               int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Tutor_Extra_Skill PRIMARY KEY,
    tutor_id               int NOT NULL,
    course_id              int NOT NULL,
    skill_name             nvarchar(150) NOT NULL,
    certificate_done       bit NOT NULL DEFAULT (0),
    certificate_file_name  nvarchar(255) NULL,
    certificate_file_path  varchar(500) NULL,
    diploma_done           bit NOT NULL DEFAULT (0),
    diploma_file_name      nvarchar(255) NULL,
    diploma_file_path      varchar(500) NULL,
    created_date           datetime2(0) NOT NULL,
    CONSTRAINT FK_Tutor_Extra_Skill_Tutor_Course FOREIGN KEY (tutor_id, course_id)
        REFERENCES dbo.Tutor_Course(tutor_id, course_id) ON DELETE CASCADE,
    CONSTRAINT CK_Tutor_Extra_Skill_certificate CHECK (certificate_done = 0 OR certificate_file_path IS NOT NULL),
    CONSTRAINT CK_Tutor_Extra_Skill_diploma CHECK (diploma_done = 0 OR diploma_file_path IS NOT NULL)
);
CREATE INDEX IX_Tutor_Extra_Skill_subject ON dbo.Tutor_Extra_Skill(tutor_id, course_id);
GO

/* ---------- Lesson plans ---------- */

CREATE TABLE dbo.Lesson_Plan (
    lesson_plan_id       int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Lesson_Plan PRIMARY KEY,
    request_id           int NOT NULL CONSTRAINT FK_Lesson_Plan_Request REFERENCES dbo.Request(request_id),
    study_group_id       int NULL CONSTRAINT FK_Lesson_Plan_Group REFERENCES dbo.Study_Group(study_group_id),
    topic_id             int NOT NULL CONSTRAINT FK_Lesson_Plan_Topic REFERENCES dbo.Course_Topic(topic_id),
    title                nvarchar(200) NOT NULL,
    description          nvarchar(1000) NULL,
    planned_minutes      int NOT NULL,
    actual_minutes       int NULL,
    fully_covered        bit NULL,
    remarks              nvarchar(1000) NULL,
    created_at           datetime2(0) NOT NULL,
    updated_at           datetime2(0) NOT NULL,
    progress_updated_at  datetime2(0) NULL,
    CONSTRAINT UQ_Lesson_Plan_class UNIQUE (request_id, study_group_id),
    CONSTRAINT CK_Lesson_Plan_planned CHECK (planned_minutes BETWEEN 1 AND 600),
    CONSTRAINT CK_Lesson_Plan_progress CHECK
        ((progress_updated_at IS NULL AND actual_minutes IS NULL AND fully_covered IS NULL AND remarks IS NULL)
         OR (progress_updated_at IS NOT NULL AND actual_minutes BETWEEN 0 AND 600 AND fully_covered IS NOT NULL))
);
GO

CREATE TABLE dbo.Lesson_Objective (
    objective_id        int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Lesson_Objective PRIMARY KEY,
    original_lesson_id  int NOT NULL CONSTRAINT FK_Lesson_Objective_Lesson REFERENCES dbo.Lesson_Plan(lesson_plan_id),
    objective_text      nvarchar(300) NOT NULL
);
CREATE INDEX IX_Lesson_Objective_lesson ON dbo.Lesson_Objective(original_lesson_id);
GO

CREATE TABLE dbo.Lesson_Plan_Objective (
    lesson_plan_id     int NOT NULL CONSTRAINT FK_Lesson_Plan_Objective_Lesson REFERENCES dbo.Lesson_Plan(lesson_plan_id),
    objective_id       int NOT NULL CONSTRAINT FK_Lesson_Plan_Objective_Objective REFERENCES dbo.Lesson_Objective(objective_id),
    objective_order    int NOT NULL,
    status             varchar(20) NOT NULL DEFAULT ('Pending'),
    status_updated_at  datetime2(0) NULL,
    CONSTRAINT PK_Lesson_Plan_Objective PRIMARY KEY (lesson_plan_id, objective_id),
    CONSTRAINT CK_Lesson_Plan_Objective_status CHECK (status IN ('Pending','Partially Completed','Completed'))
);
CREATE INDEX IX_Lesson_Plan_Objective_objective ON dbo.Lesson_Plan_Objective(objective_id);
GO

CREATE TABLE dbo.Lesson_Progress_Log (
    log_id          int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Lesson_Progress_Log PRIMARY KEY,
    lesson_plan_id  int NOT NULL CONSTRAINT FK_Lesson_Progress_Log_Lesson REFERENCES dbo.Lesson_Plan(lesson_plan_id),
    objective_id    int NULL CONSTRAINT FK_Lesson_Progress_Log_Objective REFERENCES dbo.Lesson_Objective(objective_id),
    tutor_id        int NOT NULL CONSTRAINT FK_Lesson_Progress_Log_Tutor REFERENCES dbo.Tutor(tutor_id),
    old_status      varchar(20) NULL,
    new_status      varchar(20) NULL,
    note            nvarchar(300) NULL,
    changed_at      datetime2(0) NOT NULL
);
CREATE INDEX IX_Lesson_Progress_Log_lesson ON dbo.Lesson_Progress_Log(lesson_plan_id);
GO

/* ---------- Class feedback from the tutor ---------- */

CREATE TABLE dbo.Class_Feedback (
    class_feedback_id      int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Class_Feedback PRIMARY KEY,
    student_id             int NOT NULL CONSTRAINT FK_Class_Feedback_Student REFERENCES dbo.Student(student_id),
    tutor_id               int NOT NULL CONSTRAINT FK_Class_Feedback_Tutor REFERENCES dbo.Tutor(tutor_id),
    course_id              int NOT NULL CONSTRAINT FK_Class_Feedback_Course REFERENCES dbo.Course(course_id),
    request_id             int NOT NULL,
    study_group_id         int NULL,
    class_date             date NOT NULL,
    start_time             time(0) NOT NULL,
    topic_id               int NULL CONSTRAINT FK_Class_Feedback_Topic REFERENCES dbo.Course_Topic(topic_id),
    understanding          varchar(20) NOT NULL,
    homework               varchar(20) NULL,
    participation          varchar(20) NOT NULL,
    homework_comment       nvarchar(500) NULL,
    participation_comment  nvarchar(500) NULL,
    suggestions            nvarchar(1000) NULL,
    created_at             datetime2(0) NOT NULL,
    updated_at             datetime2(0) NOT NULL,
    CONSTRAINT UQ_Class_Feedback_class UNIQUE (student_id, tutor_id, course_id, class_date, start_time),
    CONSTRAINT CK_Class_Feedback_understanding CHECK (understanding IN ('Excellent','Good','Average','Needs Improvement')),
    CONSTRAINT CK_Class_Feedback_homework CHECK (homework IN ('Excellent','Good','Average','Poor','Not Submitted')),
    CONSTRAINT CK_Class_Feedback_participation CHECK (participation IN ('Highly Active','Active','Average','Less Active'))
);
CREATE INDEX IX_Class_Feedback_tutor ON dbo.Class_Feedback(tutor_id, student_id);
GO

CREATE TABLE dbo.Class_Feedback_Weak_Area (
    class_feedback_id  int NOT NULL CONSTRAINT FK_Class_Feedback_Weak_Area_Feedback
                           REFERENCES dbo.Class_Feedback(class_feedback_id) ON DELETE CASCADE,
    topic_id           int NOT NULL CONSTRAINT FK_Class_Feedback_Weak_Area_Topic REFERENCES dbo.Course_Topic(topic_id),
    note               nvarchar(500) NOT NULL,
    CONSTRAINT PK_Class_Feedback_Weak_Area PRIMARY KEY (class_feedback_id, topic_id)
);
GO

/* ---------- Learning goals and badges ---------- */

CREATE TABLE dbo.Learning_Goal (
    goal_id       int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Learning_Goal PRIMARY KEY,
    student_id    int NOT NULL CONSTRAINT FK_Learning_Goal_Student REFERENCES dbo.Student(student_id),
    course_id     int NOT NULL CONSTRAINT FK_Learning_Goal_Course REFERENCES dbo.Course(course_id),
    title         nvarchar(150) NOT NULL,
    description   nvarchar(1000) NULL,
    period        varchar(10) NOT NULL,
    activity      varchar(20) NOT NULL,
    target_value  int NOT NULL,
    manual_value  int NOT NULL DEFAULT (0),
    start_date    date NOT NULL,
    end_date      date NOT NULL,
    completed_at  datetime2(0) NULL,
    created_at    datetime2(0) NOT NULL DEFAULT (SYSUTCDATETIME()),
    updated_at    datetime2(0) NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT CK_Learning_Goal_period CHECK (period IN ('Weekly','Monthly')),
    CONSTRAINT CK_Learning_Goal_activity CHECK (activity IN ('Classes','StudyHours','StudyTasks','Topics','Assignments','Other')),
    CONSTRAINT CK_Learning_Goal_target CHECK (target_value BETWEEN 1 AND 1000),
    CONSTRAINT CK_Learning_Goal_manual CHECK (manual_value >= 0),
    CONSTRAINT CK_Learning_Goal_dates CHECK (end_date >= start_date)
);
CREATE INDEX IX_Learning_Goal_student ON dbo.Learning_Goal(student_id, end_date);
GO

CREATE TABLE dbo.Student_Badge (
    student_id  int NOT NULL CONSTRAINT FK_Student_Badge_Student REFERENCES dbo.Student(student_id),
    badge_code  varchar(30) NOT NULL,
    earned_at   datetime2(0) NOT NULL,
    CONSTRAINT PK_Student_Badge PRIMARY KEY (student_id, badge_code)
);
GO

/* ---------- Course completion quiz and certificate ---------- */

CREATE TABLE dbo.Quiz_Question (
    question_id     int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Quiz_Question PRIMARY KEY,
    assessment_id   int NOT NULL CONSTRAINT FK_Quiz_Question_Assessment REFERENCES dbo.Assessment(assessment_id) ON DELETE CASCADE,
    topic_id        int NOT NULL CONSTRAINT FK_Quiz_Question_Topic REFERENCES dbo.Course_Topic(topic_id),
    question_order  int NOT NULL,
    question_text   nvarchar(1000) NOT NULL,
    option_a        nvarchar(300) NOT NULL,
    option_b        nvarchar(300) NOT NULL,
    option_c        nvarchar(300) NOT NULL,
    option_d        nvarchar(300) NOT NULL,
    correct_option  char(1) NOT NULL,
    CONSTRAINT CK_Quiz_Question_correct CHECK (correct_option IN ('A','B','C','D'))
);
CREATE INDEX IX_Quiz_Question_assessment ON dbo.Quiz_Question(assessment_id, question_order);
GO

CREATE TABLE dbo.Quiz_Answer (
    answer_id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Quiz_Answer PRIMARY KEY,
    assessment_student_id  int NOT NULL CONSTRAINT FK_Quiz_Answer_Attempt REFERENCES dbo.Assessment_Student(assessment_student_id),
    question_id            int NOT NULL CONSTRAINT FK_Quiz_Answer_Question REFERENCES dbo.Quiz_Question(question_id),
    selected_option        char(1) NOT NULL,
    is_correct             bit NOT NULL,
    CONSTRAINT UQ_Quiz_Answer UNIQUE (assessment_student_id, question_id),
    CONSTRAINT CK_Quiz_Answer_option CHECK (selected_option IN ('A','B','C','D'))
);
GO

CREATE TABLE dbo.Course_Certificate (
    certificate_id         int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Course_Certificate PRIMARY KEY,
    certificate_number     varchar(20) NOT NULL CONSTRAINT UQ_Course_Certificate_number UNIQUE,
    student_id             int NOT NULL CONSTRAINT FK_Course_Certificate_Student REFERENCES dbo.Student(student_id),
    course_id              int NOT NULL CONSTRAINT FK_Course_Certificate_Course REFERENCES dbo.Course(course_id),
    tutor_id               int NOT NULL CONSTRAINT FK_Course_Certificate_Tutor REFERENCES dbo.Tutor(tutor_id),
    assessment_student_id  int NOT NULL CONSTRAINT FK_Course_Certificate_Attempt REFERENCES dbo.Assessment_Student(assessment_student_id)
                               CONSTRAINT UQ_Course_Certificate_attempt UNIQUE,
    student_name           nvarchar(200) NOT NULL,
    course_name            nvarchar(200) NOT NULL,
    tutor_name             nvarchar(200) NOT NULL,
    obtained_marks         decimal(7,2) NOT NULL,
    total_marks            decimal(7,2) NOT NULL,
    percentage             decimal(5,2) NOT NULL,
    issued_at              datetime2(0) NOT NULL,
    CONSTRAINT UQ_Course_Certificate_student_course UNIQUE (student_id, course_id),
    CONSTRAINT CK_Course_Certificate_marks CHECK
        (total_marks > 0 AND obtained_marks BETWEEN 0 AND total_marks AND percentage BETWEEN 0 AND 100)
);
GO

/* ---------- Password reset, help center, parent chat, notification choices,
              study material and feedback replies ---------- */

CREATE TABLE dbo.Password_Reset_Request (
    reset_id            int IDENTITY(1,1) PRIMARY KEY,
    user_id             int NULL,
    call_code           varchar(10) NULL,
    secret_hash         varchar(64) NULL,
    status              varchar(20) NULL,
    created_at          datetime NULL,
    decided_at          datetime NULL,
    decided_by_user_id  int NULL,
    remarks             nvarchar(500) NULL
);
GO

CREATE TABLE dbo.Faq (
    faq_id      int IDENTITY(1,1) PRIMARY KEY,
    question    nvarchar(300) NULL,
    answer      nvarchar(2000) NULL,
    audience    varchar(20) NULL,
    created_at  datetime NULL
);
GO

CREATE TABLE dbo.Support_Ticket (
    ticket_id   int IDENTITY(1,1) PRIMARY KEY,
    user_id     int NULL,
    category    varchar(30) NULL,
    subject     nvarchar(150) NULL,
    status      varchar(20) NULL,
    created_at  datetime NULL,
    updated_at  datetime NULL
);
GO

CREATE TABLE dbo.Support_Ticket_Reply (
    reply_id        int IDENTITY(1,1) PRIMARY KEY,
    ticket_id       int NULL,
    sender_user_id  int NULL,
    is_admin        bit NULL,
    message         nvarchar(2000) NULL,
    created_at      datetime NULL
);
GO

CREATE TABLE dbo.Parent_Tutor_Message (
    message_id      int IDENTITY(1,1) PRIMARY KEY,
    parent_user_id  int NULL,
    tutor_user_id   int NULL,
    sender_user_id  int NULL,
    message_text    nvarchar(1000) NULL,
    is_read         bit NULL,
    sent_at         datetime NULL
);
GO

CREATE TABLE dbo.Notification_Preference (
    preference_id  int IDENTITY(1,1) PRIMARY KEY,
    user_id        int NULL,
    category       varchar(40) NULL,
    is_enabled     bit NULL
);
GO

CREATE TABLE dbo.Study_Material (
    material_id    int IDENTITY(1,1) PRIMARY KEY,
    tutor_id       int NULL,
    course_id      int NULL,
    topic_id       int NULL,
    title          nvarchar(150) NULL,
    description    nvarchar(500) NULL,
    original_name  nvarchar(200) NULL,
    stored_name    varchar(100) NULL,
    content_type   varchar(50) NULL,
    size_bytes     int NULL,
    uploaded_at    datetime NULL
);
GO

CREATE TABLE dbo.Feedback_Reply (
    reply_id     int IDENTITY(1,1) PRIMARY KEY,
    feedback_id  int NULL,
    tutor_id     int NULL,
    reply_text   nvarchar(500) NULL,
    created_at   datetime NULL
);
GO

/* ============================ INDEXES ============================ */

CREATE UNIQUE NONCLUSTERED INDEX [UX_RestoreRequest_OnePendingPerUser] ON dbo.[Account_Restore_Request] ([user_id]) WHERE ([request_status]='Pending');
GO
CREATE NONCLUSTERED INDEX [IX_Assessment_Tutor_Course] ON dbo.[Assessment] ([tutor_id], [course_id], [status]);
GO
CREATE NONCLUSTERED INDEX [IX_AssessmentStudent_Student] ON dbo.[Assessment_Student] ([student_id], [result_published_at]);
GO
CREATE NONCLUSTERED INDEX [IX_ChatMessage_Conversation] ON dbo.[ChatMessage] ([student_id], [tutor_id], [sent_at], [message_id]);
GO
CREATE NONCLUSTERED INDEX [IX_ChatMessage_Receiver_Unread] ON dbo.[ChatMessage] ([receiver_user_id], [is_read], [sent_at]);
GO
CREATE NONCLUSTERED INDEX [IX_ChatMessage_Sender] ON dbo.[ChatMessage] ([sender_user_id], [sent_at]);
GO
CREATE NONCLUSTERED INDEX [IX_Class_Cancellation_Request_Request] ON dbo.[Class_Cancellation_Request] ([request_id], [requested_at] DESC);
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Class_Cancellation_Request_OnePendingPerBooking] ON dbo.[Class_Cancellation_Request] ([request_id]) WHERE ([status]='Pending');
GO
CREATE NONCLUSTERED INDEX [IX_Class_Reminder_IsAccepted] ON dbo.[Class_Reminder] ([is_accepted]) INCLUDE ([request_id], [recipient_role], [tutor_id], [student_id]);
GO
CREATE NONCLUSTERED INDEX [IX_Complaint_Accused_CreatedAt] ON dbo.[Complaint] ([accused_user_id], [created_at] DESC);
GO
CREATE NONCLUSTERED INDEX [IX_Complaint_Complainant_CreatedAt] ON dbo.[Complaint] ([complainant_user_id], [created_at] DESC);
GO
CREATE NONCLUSTERED INDEX [IX_Complaint_DuplicateCheck] ON dbo.[Complaint] ([complainant_user_id], [accused_user_id], [related_request_id], [created_at] DESC);
GO
CREATE NONCLUSTERED INDEX [IX_Complaint_RelatedRequestId] ON dbo.[Complaint] ([related_request_id]);
GO
CREATE NONCLUSTERED INDEX [IX_Complaint_reviewed_by_user_id] ON dbo.[Complaint] ([reviewed_by_user_id]);
GO
CREATE NONCLUSTERED INDEX [IX_Complaint_Status_CreatedAt] ON dbo.[Complaint] ([status], [created_at] DESC);
GO
CREATE NONCLUSTERED INDEX [IX_Complaint_Status_History_changed_by_user_id] ON dbo.[Complaint_Status_History] ([changed_by_user_id]);
GO
CREATE NONCLUSTERED INDEX [IX_Complaint_Status_History_Complaint_CreatedAt] ON dbo.[Complaint_Status_History] ([complaint_id], [created_at]);
GO
CREATE NONCLUSTERED INDEX [IX_CourseCode_Code] ON dbo.[Course_Code] ([course_code]);
GO
CREATE NONCLUSTERED INDEX [IX_Feedback_CourseTutorStudentRating] ON dbo.[Feedback] ([course_id], [tutor_id], [feedback_by]) INCLUDE ([student_id], [rating]);
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Feedback_Enrolment] ON dbo.[Feedback] ([student_id], [tutor_id], [course_id], [feedback_by], [request_group_id]) WHERE ([request_group_id] IS NOT NULL);
GO
CREATE NONCLUSTERED INDEX [IX_Group_Class_study_group_id] ON dbo.[Group_Class] ([study_group_id]);
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Group_Class_Group_Date_Time] ON dbo.[Group_Class] ([study_group_id], [class_date], [start_time]) WHERE ([status]='Completed');
GO
CREATE NONCLUSTERED INDEX [IX_Group_Class_Attendance_Student_Verification] ON dbo.[Group_Class_Attendance] ([student_id], [verification_status]);
GO
CREATE NONCLUSTERED INDEX [IX_Group_Class_Attendance_VerificationStatus] ON dbo.[Group_Class_Attendance] ([verification_status]);
GO
CREATE NONCLUSTERED INDEX [IX_Individual_Class_Attendance_StudentId_ClassDate] ON dbo.[Individual_Class_Attendance] ([student_id], [class_date]);
GO
CREATE NONCLUSTERED INDEX [IX_Individual_Class_Attendance_TutorId_ClassDate] ON dbo.[Individual_Class_Attendance] ([tutor_id], [class_date]);
GO
CREATE NONCLUSTERED INDEX [IX_Individual_Class_Attendance_VerificationStatus] ON dbo.[Individual_Class_Attendance] ([verification_status]);
GO
CREATE NONCLUSTERED INDEX [IX_LT_Room_Booking_student_id] ON dbo.[LT_Room_Booking] ([student_id]);
GO
CREATE NONCLUSTERED INDEX [IX_LT_Room_Booking_tutor_course_day_status] ON dbo.[LT_Room_Booking] ([tutor_id], [course_id], [day], [status]);
GO
CREATE NONCLUSTERED INDEX [IX_Makeup_Class_study_group_id] ON dbo.[Makeup_Class] ([study_group_id]);
GO
CREATE NONCLUSTERED INDEX [IX_Notification_CreatedAt] ON dbo.[Notification] ([created_at] DESC);
GO
CREATE NONCLUSTERED INDEX [IX_Notification_User_Read_Created] ON dbo.[Notification] ([user_id], [is_read], [created_at] DESC) INCLUDE ([notification_type], [title]);
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Notification_User_Dedupe] ON dbo.[Notification] ([user_id], [dedupe_key]);
GO
CREATE NONCLUSTERED INDEX [IX_Payment_Fee_Accepted] ON dbo.[Payment] ([fee_id], [payment_status]) INCLUDE ([amount], [tutor_status]);
GO
CREATE NONCLUSTERED INDEX [IX_Payment_Fee_Status] ON dbo.[Payment] ([fee_id], [payment_status]);
GO
CREATE NONCLUSTERED INDEX [IX_Payment_Reviewer_Status] ON dbo.[Payment] ([reviewed_by_tutor_id], [payment_status]);
GO
CREATE NONCLUSTERED INDEX [IX_Payment_SubmittedBy] ON dbo.[Payment] ([submitted_by_user_id]) INCLUDE ([fee_id], [amount], [payment_status], [payment_date]);
GO
CREATE NONCLUSTERED INDEX [IX_StudentCourseFee_Student_Tutor_Course] ON dbo.[Student_Course_Fee] ([student_id], [tutor_id], [course_id]);
GO
CREATE NONCLUSTERED INDEX [IX_StudentCourseFee_StudyGroup] ON dbo.[Student_Course_Fee] ([study_group_id], [student_id], [tutor_id]) WHERE ([study_group_id] IS NOT NULL);
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_StudentCourseFee_Enrolment] ON dbo.[Student_Course_Fee] ([request_group_id], [tutor_id]) WHERE ([request_group_id] IS NOT NULL);
GO
CREATE NONCLUSTERED INDEX [IX_Student_Favourite_Tutor_Student] ON dbo.[Student_Favourite_Tutor] ([student_id]) INCLUDE ([tutor_id], [created_date]);
GO
CREATE NONCLUSTERED INDEX [IX_TutorCourse_Verification] ON dbo.[Tutor_Course] ([grade_verification_status]);
GO
CREATE NONCLUSTERED INDEX [IX_CourseEvidence_Status] ON dbo.[Tutor_Course_Evidence] ([verification_status]);
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_TutorPaymentAccount_Active] ON dbo.[Tutor_Payment_Account] ([tutor_id]) WHERE ([is_active]=(1));
GO
CREATE NONCLUSTERED INDEX [IX_PreviousTeacher_Name] ON dbo.[Tutor_Previous_Teacher] ([teacher_name]);
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Tutor_Recommendation_Once] ON dbo.[Tutor_Recommendation] ([receiver_student_id], [recommender_student_id], [course_id], [tutor_id]) WHERE ([status]='Recommended');
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Tutor_Recommendation_OpenAsk] ON dbo.[Tutor_Recommendation] ([receiver_student_id], [recommender_student_id], [course_id]) WHERE ([status]='Asked');
GO
CREATE NONCLUSTERED INDEX [IX_TutorReplacement_AssignedTutor] ON dbo.[Tutor_Replacement_Request] ([assigned_tutor_id]);
GO
CREATE NONCLUSTERED INDEX [IX_TutorReplacement_Status] ON dbo.[Tutor_Replacement_Request] ([status]);
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_TutorReplacement_OneActivePerAssignment] ON dbo.[Tutor_Replacement_Request] ([student_id], [course_id], [current_tutor_id]) WHERE ([status] IN ('Pending', 'Under Review', 'Approved', 'Tutor Assignment Pending'));
GO

/* ============================ STARTING DATA ============================ */

SET XACT_ABORT ON;
GO

-- Settings the API needs before it can start.
INSERT INTO dbo.Academic_Setting (setting_id, weak_threshold, strong_threshold, trend_margin, deadline_reminder_hours, retake_policy)
VALUES (1, 50, 75, 5, 24, 'Best');

INSERT INTO dbo.App_Setting (setting_id, tutors_per_lt_room, students_per_group, attendance_auto_accept_days, max_radius_km,
    extended_fee_multiplier, quiz_pass_percentage, reminder_lead_minutes)
VALUES (1, 3, 10, 3, 50, 2, 50, 15);

INSERT INTO dbo.Course_Restriction_Setting (setting_id, auto_enabled, min_feedback, min_rating, feedback_days,
    failures_needed, days_between, min_complaints, complaint_days, restriction_days)
VALUES (1, 0, 5, 2.5, 90, 2, 7, 2, 90, 30);

INSERT INTO dbo.Tutor_Performance_Setting (setting_id, started_on, grace_minutes, window_days, response_days,
    absence_warning, absence_official, absence_review, late_warning, late_official,
    min_feedback, min_rating, min_complaints, improvement_days)
VALUES (1, CAST(GETDATE() AS date), 10, 30, 3, 2, 3, 4, 3, 5, 5, 2.50, 2, 30);
GO

-- First Admin account. Change this password after the first login.
INSERT INTO dbo.Users (full_name, email, phone, cnic, password, role, account_status)
VALUES ('Admin', 'admin@gmail.com', 'Admin', 'Admin', 'Admin@123', 'Admin', 'Active');
GO

-- Courses. The last three have no fee range until the Admin sets one.
INSERT INTO dbo.Course (course_title, standard_duration_weeks, standard_classes_per_week, is_programming,
    visiting_admin_set_min_hourly_rate, visiting_admin_set_max_hourly_rate,
    non_visiting_admin_set_min_hourly_rate, non_visiting_admin_set_max_hourly_rate)
VALUES
    ('Math',                         16, 1, 0, 700, 900, 600, 800),
    ('Software engineering',         16, 1, 0, 750, 950, 600, 800),
    ('Physic',                       16, 1, 0, 600, 750, 450, 650),
    ('OOP',                          16, 1, 1, 800, 950, 750, 900),
    ('Programming fundamental',      16, 1, 1, 750, 950, 650, 850),
    ('COAL',                         16, 1, 1, 650, 850, 550, 700),
    ('Data structure and algorithm', 16, 1, 1, 650, 800, 550, 700),
    ('Web engineering',              16, 1, 1, 700, 900, 600, 800),
    ('Linear Algebra',               16, 1, 0, 550, 700, 450, 650),
    ('English',                      16, 1, 0, NULL, NULL, NULL, NULL),
    ('Computer Architecture',        16, 1, 0, NULL, NULL, NULL, NULL),
    ('Artificial Intelligence',      16, 1, 0, NULL, NULL, NULL, NULL);
GO

-- Topics find their course by title, so they do not depend on course IDs.
INSERT INTO dbo.Course_Topic (course_id, topic_name, description, topic_order)
SELECT c.course_id, v.topic_name, v.description, v.topic_order
FROM dbo.Course c CROSS JOIN (VALUES
    ('Introduction to Software Engineering', 'Understanding the fundamentals, principles, objectives, and importance of software engineering.', 1),
    ('Software Development Life Cycle (SDLC)', 'Study of different phases of software development including planning, analysis, design, implementation, testing, and maintenance.', 2),
    ('Software Process Models', 'Understanding Waterfall, Incremental, Spiral, Prototype, V-Model, and Agile development models.', 3),
    ('Requirements Engineering', 'Learning requirement gathering, analysis, documentation, validation, and management techniques.', 4),
    ('Software Requirement Specification (SRS)', 'Understanding the structure, components, functional requirements, and non-functional requirements of SRS documents.', 5),
    ('Software Design Principles', 'Study of abstraction, modularity, cohesion, coupling, encapsulation, and other software design principles.', 6),
    ('Unified Modeling Language (UML)', 'Learning UML diagrams including use case, class, sequence, activity, and state diagrams.', 7),
    ('Software Architecture', 'Understanding software architecture styles, architectural patterns, layered architecture, and client-server architecture.', 8),
    ('Object-Oriented Software Engineering', 'Study of object-oriented concepts including classes, objects, inheritance, polymorphism, abstraction, and encapsulation.', 9),
    ('Software Testing Fundamentals', 'Understanding software testing principles, testing levels, test cases, and testing techniques.', 10),
    ('Unit Testing and Integration Testing', 'Learning unit testing, integration testing, test-driven development, and testing individual software components.', 11),
    ('System Testing and Acceptance Testing', 'Study of system testing, acceptance testing, regression testing, and validation techniques.', 12),
    ('Software Quality Assurance', 'Understanding software quality standards, quality control, quality assurance, and software reliability.', 13),
    ('Software Project Management', 'Learning project planning, scheduling, cost estimation, resource allocation, and project monitoring.', 14),
    ('Agile Software Development', 'Understanding Agile principles, Scrum framework, sprints, product backlog, and team collaboration.', 15),
    ('Software Maintenance and Evolution', 'Study of corrective, adaptive, perfective, and preventive software maintenance.', 16),
    ('Software Configuration Management', 'Understanding version control, Git, change management, configuration identification, and release management.', 17),
    ('Software Risk Management', 'Identifying, analyzing, prioritizing, and managing risks during software development projects.', 18),
    ('Software Metrics and Estimation', 'Learning software measurement, function points, LOC, productivity metrics, and effort estimation techniques.', 19),
    ('DevOps and Software Deployment', 'Understanding continuous integration, continuous delivery, deployment pipelines, and software release processes.', 20)
) AS v (topic_name, description, topic_order)
WHERE c.course_title = 'Software engineering';
GO

INSERT INTO dbo.Course_Topic (course_id, topic_name, description, topic_order)
SELECT c.course_id, v.topic_name, v.description, v.topic_order
FROM dbo.Course c CROSS JOIN (VALUES
    ('Introduction to Mathematics', 'Understanding fundamental mathematical concepts, principles, and their applications in engineering and computing.', 1),
    ('Set Theory and Operations', 'Study of sets, subsets, union, intersection, complement, Cartesian products, and set operations.', 2),
    ('Relations and Functions', 'Understanding relations, types of functions, domain, range, composition, and inverse functions.', 3),
    ('Logic and Propositions', 'Study of propositional logic, logical operators, truth tables, tautologies, contradictions, and logical equivalence.', 4),
    ('Matrices and Matrix Operations', 'Learning matrix types, addition, subtraction, multiplication, transpose, and inverse of matrices.', 5),
    ('Determinants and Linear Equations', 'Understanding determinants, properties of determinants, and solving systems of linear equations.', 6),
    ('Vectors and Vector Operations', 'Study of vectors, vector addition, scalar multiplication, dot product, and cross product.', 7),
    ('Limits and Continuity', 'Understanding limits, one-sided limits, continuity, discontinuity, and their mathematical applications.', 8),
    ('Differentiation', 'Learning derivatives, differentiation rules, chain rule, product rule, quotient rule, and applications.', 9),
    ('Applications of Derivatives', 'Study of maxima, minima, rate of change, optimization, and curve analysis using derivatives.', 10),
    ('Integration', 'Understanding indefinite and definite integration, integration rules, substitution, and integration by parts.', 11),
    ('Applications of Integration', 'Learning applications of integration including area under curves and evaluation of mathematical problems.', 12),
    ('Differential Equations', 'Study of ordinary differential equations, order, degree, and methods for solving first-order differential equations.', 13),
    ('Probability Theory', 'Understanding probability rules, conditional probability, independent events, and Bayes theorem.', 14),
    ('Statistics and Data Analysis', 'Learning mean, median, mode, variance, standard deviation, and interpretation of statistical data.', 15),
    ('Permutations and Combinations', 'Study of counting principles, factorials, permutations, combinations, and their applications.', 16),
    ('Discrete Mathematics', 'Understanding discrete structures, mathematical reasoning, sequences, and mathematical applications in computing.', 17),
    ('Graph Theory', 'Study of graphs, vertices, edges, paths, cycles, trees, and graph applications in computer science.', 18),
    ('Boolean Algebra', 'Understanding Boolean expressions, Boolean laws, logical simplification, and applications in digital systems.', 19),
    ('Numerical Methods', 'Learning numerical solutions, approximation techniques, error analysis, and numerical methods for mathematical problems.', 20)
) AS v (topic_name, description, topic_order)
WHERE c.course_title = 'Math';
GO

INSERT INTO dbo.Course_Topic (course_id, topic_name, description, topic_order)
SELECT c.course_id, v.topic_name, v.description, v.topic_order
FROM dbo.Course c CROSS JOIN (VALUES
    ('Introduction to Physics', 'Understanding fundamental concepts, branches, and applications of physics.', 1),
    ('Physical Quantities and Measurements', 'Study of physical quantities, SI units, dimensions, and measurement systems.', 2),
    ('Vectors and Scalars', 'Understanding scalar and vector quantities, vector addition, and resolution.', 3),
    ('Motion and Kinematics', 'Study of displacement, velocity, acceleration, and equations of motion.', 4),
    ('Newton Laws of Motion', 'Understanding Newton first, second, and third laws of motion.', 5),
    ('Work, Energy and Power', 'Study of work, kinetic energy, potential energy, and power.', 6),
    ('Momentum and Collisions', 'Understanding linear momentum, impulse, and elastic and inelastic collisions.', 7),
    ('Circular Motion', 'Study of angular velocity, centripetal force, and circular motion.', 8),
    ('Gravitation', 'Understanding gravitational force, gravitational field, and planetary motion.', 9),
    ('Simple Harmonic Motion', 'Study of oscillations, frequency, time period, and amplitude.', 10),
    ('Waves and Sound', 'Understanding wave motion, wave properties, sound waves, and Doppler effect.', 11),
    ('Heat and Thermodynamics', 'Study of temperature, heat transfer, laws of thermodynamics, and thermal energy.', 12),
    ('Electrostatics', 'Understanding electric charges, electric fields, electric potential, and Coulombs law.', 13),
    ('Current Electricity', 'Study of electric current, resistance, voltage, power, and Ohms law.', 14),
    ('Magnetism', 'Understanding magnetic fields, magnetic forces, and electromagnetic effects.', 15),
    ('Electromagnetic Induction', 'Study of Faradays law, Lenz law, and induced electromotive force.', 16),
    ('Optics and Light', 'Understanding reflection, refraction, lenses, mirrors, and optical instruments.', 17),
    ('Modern Physics', 'Introduction to quantum physics, atomic structure, and photoelectric effect.', 18),
    ('Nuclear Physics', 'Study of radioactivity, nuclear reactions, fission, and fusion.', 19),
    ('Semiconductor Physics', 'Understanding conductors, insulators, semiconductors, diodes, and transistors.', 20)
) AS v (topic_name, description, topic_order)
WHERE c.course_title = 'Physic';
GO

INSERT INTO dbo.Course_Topic (course_id, topic_name, description, topic_order)
SELECT c.course_id, v.topic_name, v.description, v.topic_order
FROM dbo.Course c CROSS JOIN (VALUES
    ('Introduction to Object-Oriented Programming', 'Understanding OOP concepts, programming approaches, and object-oriented principles.', 1),
    ('Classes and Objects', 'Learning class creation, object initialization, attributes, and methods.', 2),
    ('Constructors and Destructors', 'Understanding default constructors, parameterized constructors, copy constructors, and destructors.', 3),
    ('Encapsulation and Data Hiding', 'Study of encapsulation, access modifiers, and protecting class data.', 4),
    ('Inheritance', 'Understanding single, multiple, multilevel, hierarchical, and hybrid inheritance.', 5),
    ('Polymorphism', 'Learning compile-time and runtime polymorphism and method overriding.', 6),
    ('Abstraction', 'Understanding abstract classes, interfaces, and abstraction techniques.', 7),
    ('Function and Operator Overloading', 'Study of function overloading and operator overloading.', 8),
    ('Static Members', 'Understanding static variables, static methods, and class-level members.', 9),
    ('Friend Functions and Classes', 'Learning friend functions and friend classes with practical examples.', 10),
    ('Association, Aggregation and Composition', 'Understanding relationships between objects and classes.', 11),
    ('Virtual Functions', 'Study of virtual functions, pure virtual functions, and dynamic binding.', 12),
    ('Exception Handling', 'Learning try, catch, throw, and handling runtime errors.', 13),
    ('File Handling', 'Understanding file reading, writing, opening, and closing operations.', 14),
    ('Templates and Generic Programming', 'Study of function templates and class templates.', 15),
    ('Pointers and Dynamic Memory Allocation', 'Understanding pointers, memory management, and dynamic allocation.', 16),
    ('Object-Oriented Design Principles', 'Learning SOLID principles and reusable object-oriented design.', 17),
    ('UML Class Diagrams', 'Understanding class diagrams, relationships, and object-oriented modeling.', 18),
    ('Design Patterns', 'Introduction to Singleton, Factory, Observer, and other common design patterns.', 19),
    ('OOP Practical Projects', 'Applying OOP concepts to develop real-world object-oriented applications.', 20)
) AS v (topic_name, description, topic_order)
WHERE c.course_title = 'OOP';
GO

INSERT INTO dbo.Course_Topic (course_id, topic_name, description, topic_order)
SELECT c.course_id, v.topic_name, v.description, v.topic_order
FROM dbo.Course c CROSS JOIN (VALUES
    ('Introduction to Programming', 'Understanding programming languages, algorithms, and problem-solving fundamentals.', 1),
    ('Introduction to Algorithms and Flowcharts', 'Learning algorithms, pseudocode, and flowchart symbols.', 2),
    ('Variables and Data Types', 'Understanding variables, constants, primitive data types, and type conversion.', 3),
    ('Input and Output Operations', 'Learning how to accept user input and display program output.', 4),
    ('Operators and Expressions', 'Study of arithmetic, relational, logical, assignment, and bitwise operators.', 5),
    ('Conditional Statements', 'Understanding if, if-else, nested if, and switch statements.', 6),
    ('Loops and Iteration', 'Learning for, while, and do-while loops.', 7),
    ('Nested Loops and Patterns', 'Understanding nested loops and generating different programming patterns.', 8),
    ('Functions and Modular Programming', 'Learning function declaration, definition, calling, and modular programming.', 9),
    ('Function Parameters and Return Values', 'Understanding arguments, parameters, return types, and passing values.', 10),
    ('Arrays', 'Study of one-dimensional and multidimensional arrays.', 11),
    ('Strings and String Operations', 'Understanding string manipulation, searching, and common string functions.', 12),
    ('Pointers and References', 'Introduction to memory addresses, pointers, and references.', 13),
    ('Structures and Enumerations', 'Learning user-defined data types, structures, and enumerations.', 14),
    ('Recursion', 'Understanding recursive functions and solving problems using recursion.', 15),
    ('File Input and Output', 'Learning basic file handling and data storage operations.', 16),
    ('Debugging and Error Handling', 'Understanding syntax, logical, and runtime errors and debugging techniques.', 17),
    ('Searching and Sorting Basics', 'Learning linear search, binary search, and basic sorting techniques.', 18),
    ('Problem Solving Techniques', 'Applying logical thinking and programming concepts to solve computational problems.', 19),
    ('Programming Practical Projects', 'Developing small programming applications using fundamental programming concepts.', 20)
) AS v (topic_name, description, topic_order)
WHERE c.course_title = 'Programming fundamental';
GO

INSERT INTO dbo.Course_Topic (course_id, topic_name, description, topic_order)
SELECT c.course_id, v.topic_name, v.description, v.topic_order
FROM dbo.Course c CROSS JOIN (VALUES
    ('Introduction to Computer Organization and Assembly Language', 'Understanding computer organization, architecture, and assembly language fundamentals.', 1),
    ('Computer Number Systems', 'Study of binary, decimal, octal, hexadecimal systems, and conversions.', 2),
    ('Binary Arithmetic and Logic Operations', 'Understanding binary addition, subtraction, multiplication, division, and logical operations.', 3),
    ('Data Representation and Storage', 'Learning signed numbers, unsigned numbers, character representation, and data storage.', 4),
    ('Boolean Algebra and Logic Gates', 'Study of Boolean expressions, logic gates, and digital logic operations.', 5),
    ('Basic Computer Organization', 'Understanding CPU, memory, input devices, output devices, and system buses.', 6),
    ('CPU Registers and Instruction Cycle', 'Learning processor registers, fetch, decode, and execute cycles.', 7),
    ('Introduction to Assembly Language', 'Understanding assembly language syntax, instructions, and programming structure.', 8),
    ('Assembly Language Instructions', 'Study of data movement, arithmetic, logical, and control instructions.', 9),
    ('Addressing Modes', 'Understanding immediate, direct, indirect, register, and indexed addressing modes.', 10),
    ('Memory Organization', 'Study of memory hierarchy, RAM, ROM, cache, and memory addressing.', 11),
    ('Stack and Stack Operations', 'Understanding stack memory, PUSH, POP, and stack-based operations.', 12),
    ('Procedures and Subroutines', 'Learning procedure declaration, calling conventions, and returning from procedures.', 13),
    ('Conditional and Unconditional Jumps', 'Understanding jump instructions, branching, and decision-making in assembly language.', 14),
    ('Loops in Assembly Language', 'Learning loop instructions and implementing iterative operations.', 15),
    ('Interrupts and Input Output Operations', 'Understanding hardware interrupts, software interrupts, and I/O communication.', 16),
    ('Assembly Language Arrays and Strings', 'Learning array processing and string manipulation in assembly language.', 17),
    ('Macros and Modular Assembly Programming', 'Understanding macros, reusable code, and modular assembly programming.', 18),
    ('Processor Architecture and Instruction Formats', 'Study of instruction formats, processor components, and execution mechanisms.', 19),
    ('Assembly Language Practical Projects', 'Applying assembly language concepts to develop practical low-level programs.', 20)
) AS v (topic_name, description, topic_order)
WHERE c.course_title = 'COAL';
GO

INSERT INTO dbo.Course_Topic (course_id, topic_name, description, topic_order)
SELECT c.course_id, v.topic_name, v.description, v.topic_order
FROM dbo.Course c CROSS JOIN (VALUES
    ('Introduction to Data Structures and Algorithms', 'Understanding data structures, algorithms, and their importance in programming.', 1),
    ('Algorithm Analysis and Complexity', 'Learning time complexity, space complexity, Big O, Big Omega, and Big Theta notation.', 2),
    ('Arrays and Array Operations', 'Study of array traversal, insertion, deletion, searching, and updating.', 3),
    ('Linked Lists', 'Understanding singly linked lists, doubly linked lists, and circular linked lists.', 4),
    ('Stacks and Stack Applications', 'Learning stack implementation using arrays and linked lists and its applications.', 5),
    ('Queues and Queue Applications', 'Study of simple queues, circular queues, priority queues, and dequeues.', 6),
    ('Recursion and Backtracking', 'Understanding recursive algorithms and backtracking problem-solving techniques.', 7),
    ('Searching Algorithms', 'Learning linear search, binary search, and other searching techniques.', 8),
    ('Sorting Algorithms', 'Study of bubble sort, selection sort, insertion sort, merge sort, and quick sort.', 9),
    ('Trees and Binary Trees', 'Understanding tree terminology, binary trees, and tree traversal techniques.', 10),
    ('Binary Search Trees', 'Learning BST insertion, deletion, searching, and traversal operations.', 11),
    ('AVL Trees and Balanced Trees', 'Understanding tree balancing, rotations, and AVL tree operations.', 12),
    ('Heaps and Priority Queues', 'Study of min heaps, max heaps, heap operations, and heap sort.', 13),
    ('Hashing and Hash Tables', 'Understanding hash functions, collision resolution, and hash table implementation.', 14),
    ('Graphs and Graph Representation', 'Learning directed, undirected, weighted graphs, adjacency matrices, and adjacency lists.', 15),
    ('Graph Traversal Algorithms', 'Study of breadth-first search and depth-first search algorithms.', 16),
    ('Shortest Path Algorithms', 'Understanding Dijkstra algorithm, Bellman-Ford algorithm, and shortest path problems.', 17),
    ('Minimum Spanning Trees', 'Learning Prim and Kruskal algorithms for minimum spanning trees.', 18),
    ('Greedy and Dynamic Programming', 'Understanding greedy strategies, memoization, and dynamic programming techniques.', 19),
    ('DSA Practical Problem Solving', 'Applying data structures and algorithms to solve real-world computational problems.', 20)
) AS v (topic_name, description, topic_order)
WHERE c.course_title = 'Data structure and algorithm';
GO

INSERT INTO dbo.Course_Topic (course_id, topic_name, description, topic_order)
SELECT c.course_id, v.topic_name, v.description, v.topic_order
FROM dbo.Course c CROSS JOIN (VALUES
    ('Introduction to Web Engineering', 'Understanding web engineering concepts, web applications, and development processes.', 1),
    ('Internet and World Wide Web', 'Learning internet architecture, web protocols, browsers, servers, and web communication.', 2),
    ('HTML Fundamentals', 'Understanding HTML structure, elements, tags, attributes, and document organization.', 3),
    ('HTML Forms and Semantic Elements', 'Learning forms, input controls, validation, and semantic HTML elements.', 4),
    ('CSS Fundamentals', 'Understanding selectors, properties, colors, backgrounds, borders, and styling.', 5),
    ('CSS Layout and Responsive Design', 'Learning Flexbox, Grid, media queries, and responsive web layouts.', 6),
    ('JavaScript Fundamentals', 'Understanding variables, data types, operators, conditions, loops, and functions.', 7),
    ('DOM Manipulation', 'Learning DOM selection, modification, event handling, and dynamic page updates.', 8),
    ('JavaScript Events and Validation', 'Understanding event handling, form validation, and interactive web applications.', 9),
    ('Introduction to Frontend Frameworks', 'Understanding frontend frameworks, components, and reusable user interface development.', 10),
    ('Backend Web Development', 'Learning server-side programming, request handling, and backend application architecture.', 11),
    ('HTTP and Web Communication', 'Understanding HTTP methods, status codes, headers, requests, and responses.', 12),
    ('Database Integration', 'Learning database connectivity, CRUD operations, and data management in web applications.', 13),
    ('RESTful API Development', 'Understanding REST architecture, API endpoints, JSON, and HTTP methods.', 14),
    ('Authentication and Authorization', 'Learning login systems, sessions, cookies, JWT, and access control.', 15),
    ('Web Security Fundamentals', 'Understanding SQL injection, XSS, CSRF, HTTPS, and secure web development.', 16),
    ('Web Application Testing', 'Learning functional testing, usability testing, compatibility testing, and debugging.', 17),
    ('Version Control with Git and GitHub', 'Understanding repositories, commits, branches, merging, and collaboration.', 18),
    ('Web Hosting and Deployment', 'Learning domain configuration, hosting, deployment, and web server management.', 19),
    ('Web Engineering Practical Project', 'Developing a complete responsive web application using frontend and backend technologies.', 20)
) AS v (topic_name, description, topic_order)
WHERE c.course_title = 'Web engineering';
GO

INSERT INTO dbo.Course_Topic (course_id, topic_name, description, topic_order)
SELECT c.course_id, v.topic_name, v.description, v.topic_order
FROM dbo.Course c CROSS JOIN (VALUES
    ('Introduction to English Language', 'Understanding the importance, structure, and basic elements of the English language.', 1),
    ('Parts of Speech', 'Study of nouns, pronouns, verbs, adjectives, adverbs, prepositions, conjunctions, and interjections.', 2),
    ('Sentence Structure', 'Learning sentence formation, subject, predicate, phrases, and clauses.', 3),
    ('Types of Sentences', 'Understanding declarative, interrogative, imperative, and exclamatory sentences.', 4),
    ('Tenses and Their Usage', 'Learning present, past, and future tenses and their different forms.', 5),
    ('Active and Passive Voice', 'Understanding transformation of sentences between active and passive voice.', 6),
    ('Direct and Indirect Speech', 'Learning reported speech and conversion of direct speech into indirect speech.', 7),
    ('Articles and Determiners', 'Study of definite articles, indefinite articles, and determiners.', 8),
    ('Prepositions and Conjunctions', 'Understanding correct usage of prepositions and conjunctions in sentences.', 9),
    ('Vocabulary Building', 'Learning synonyms, antonyms, idioms, phrases, and commonly used English words.', 10),
    ('Reading Comprehension', 'Developing reading skills, identifying main ideas, and understanding written passages.', 11),
    ('Paragraph Writing', 'Learning paragraph organization, topic sentences, supporting details, and conclusions.', 12),
    ('Essay Writing', 'Understanding essay structure, introduction, body paragraphs, and conclusion.', 13),
    ('Letter and Application Writing', 'Learning formal and informal letters, applications, and professional correspondence.', 14),
    ('Email and Report Writing', 'Understanding professional email formats and formal report writing.', 15),
    ('Communication Skills', 'Developing verbal, non-verbal, interpersonal, and professional communication skills.', 16),
    ('Listening Skills', 'Improving listening comprehension, understanding conversations, and identifying key information.', 17),
    ('Speaking and Presentation Skills', 'Learning public speaking, presentation techniques, fluency, and pronunciation.', 18),
    ('English Grammar and Punctuation', 'Understanding grammar rules, sentence correction, and punctuation marks.', 19),
    ('Professional English Communication', 'Developing interview skills, workplace communication, and professional English writing.', 20)
) AS v (topic_name, description, topic_order)
WHERE c.course_title = 'English';
GO

INSERT INTO dbo.Course_Topic (course_id, topic_name, description, topic_order)
SELECT c.course_id, v.topic_name, v.description, v.topic_order
FROM dbo.Course c CROSS JOIN (VALUES
    ('Introduction to Computer Architecture', 'Understanding computer architecture, organization, and basic computer system components.', 1),
    ('Computer System Components', 'Study of CPU, memory, input devices, output devices, and system interconnections.', 2),
    ('Instruction Set Architecture', 'Understanding instruction sets, instruction formats, and processor operations.', 3),
    ('CPU Organization and Design', 'Learning CPU components, control unit, registers, and arithmetic logic unit.', 4),
    ('Data Representation', 'Understanding binary numbers, signed numbers, floating-point representation, and character encoding.', 5),
    ('Computer Arithmetic', 'Study of arithmetic operations, binary addition, subtraction, multiplication, and division.', 6),
    ('Memory Hierarchy', 'Understanding registers, cache, main memory, and secondary storage.', 7),
    ('Cache Memory Organization', 'Learning cache mapping, cache replacement policies, and cache performance.', 8),
    ('Main Memory Organization', 'Understanding RAM, ROM, memory addressing, and memory modules.', 9),
    ('Virtual Memory', 'Study of paging, segmentation, address translation, and virtual memory management.', 10),
    ('Control Unit Design', 'Understanding hardwired control and microprogrammed control units.', 11),
    ('Pipelining', 'Learning instruction pipelining, pipeline stages, hazards, and performance improvement.', 12),
    ('Input and Output Organization', 'Understanding I/O devices, interfaces, and communication mechanisms.', 13),
    ('Interrupts and DMA', 'Study of interrupts, direct memory access, and data transfer mechanisms.', 14),
    ('Bus Architecture', 'Understanding data buses, address buses, control buses, and bus arbitration.', 15),
    ('RISC and CISC Architectures', 'Comparing reduced instruction set and complex instruction set architectures.', 16),
    ('Multiprocessor Systems', 'Understanding multiple processors, parallel processing, and system coordination.', 17),
    ('Parallel Computer Architecture', 'Study of parallel computing, multicore processors, and parallel execution.', 18),
    ('Performance Evaluation', 'Learning CPU performance metrics, execution time, throughput, and speedup.', 19),
    ('Modern Computer Architecture', 'Exploring modern processor architectures, multicore systems, and hardware advancements.', 20)
) AS v (topic_name, description, topic_order)
WHERE c.course_title = 'Computer Architecture';
GO

INSERT INTO dbo.Course_Topic (course_id, topic_name, description, topic_order)
SELECT c.course_id, v.topic_name, v.description, v.topic_order
FROM dbo.Course c CROSS JOIN (VALUES
    ('Introduction to Artificial Intelligence', 'Understanding AI concepts, history, applications, and intelligent systems.', 1),
    ('Intelligent Agents', 'Learning agent architecture, rational agents, environments, and agent types.', 2),
    ('Problem Solving and Search Algorithms', 'Understanding problem formulation and search-based problem-solving techniques.', 3),
    ('Uninformed Search Algorithms', 'Study of breadth-first search, depth-first search, uniform-cost search, and depth-limited search.', 4),
    ('Informed Search Algorithms', 'Learning heuristic search, greedy best-first search, and A-star algorithm.', 5),
    ('Game Playing and Adversarial Search', 'Understanding minimax algorithm, game trees, and alpha-beta pruning.', 6),
    ('Knowledge Representation', 'Learning propositional logic, predicate logic, semantic networks, and knowledge bases.', 7),
    ('Reasoning and Inference', 'Understanding logical reasoning, inference rules, and knowledge-based reasoning.', 8),
    ('Expert Systems', 'Study of expert system architecture, knowledge bases, inference engines, and applications.', 9),
    ('Introduction to Machine Learning', 'Understanding supervised, unsupervised, and reinforcement learning.', 10),
    ('Supervised Learning Algorithms', 'Learning linear regression, logistic regression, decision trees, and classification techniques.', 11),
    ('Unsupervised Learning Algorithms', 'Understanding clustering, K-means, hierarchical clustering, and dimensionality reduction.', 12),
    ('Neural Networks', 'Learning artificial neurons, network structures, activation functions, and training.', 13),
    ('Deep Learning', 'Understanding deep neural networks, convolutional neural networks, and recurrent neural networks.', 14),
    ('Natural Language Processing', 'Study of text processing, tokenization, language models, and text classification.', 15),
    ('Computer Vision', 'Understanding image processing, object detection, image classification, and recognition.', 16),
    ('Fuzzy Logic', 'Learning fuzzy sets, membership functions, fuzzy rules, and fuzzy inference systems.', 17),
    ('Genetic Algorithms', 'Understanding evolutionary computation, selection, crossover, mutation, and optimization.', 18),
    ('Reinforcement Learning', 'Study of agents, rewards, policies, value functions, and learning through interaction.', 19),
    ('AI Applications and Practical Projects', 'Applying artificial intelligence techniques to develop intelligent real-world applications.', 20)
) AS v (topic_name, description, topic_order)
WHERE c.course_title = 'Artificial Intelligence';
GO

/* ============================ FINAL CHECK ============================ */

DECLARE @missing nvarchar(2000);
SELECT @missing = STRING_AGG(v.name, ', ') FROM (VALUES
    ('Announcement'), ('Course'), ('LT_Room'), ('Programming_Language'),
    ('Users'), ('Academic_Setting'), ('Account_Restore_Request'), ('Course_Code'),
    ('Course_Level_Range'), ('Course_Topic'), ('LT_Room_Schedule'), ('Student'),
    ('Tutor'), ('Feedback'), ('Parent_Student'), ('Request_Group'),
    ('Schedule'), ('Student_Course'), ('Student_Course_Content'), ('Student_Favourite_Tutor'),
    ('Student_Friend'), ('Student_Schedule'), ('Study_Group'), ('Tutor_Course'),
    ('Tutor_Course_Level'), ('Tutor_Course_Rate'), ('Tutor_Payment_Account'), ('Tutor_Previous_Teacher'),
    ('Tutor_Recommendation'), ('Tutor_Replacement_Request'), ('Agreed_Rate'), ('Assessment'),
    ('Group_Class'), ('LT_Room_Booking'), ('Makeup_Class'), ('Request'),
    ('Request_Course_Plan'), ('Student_Course_Fee'), ('Study_Group_Invitation'), ('Study_Group_Member'),
    ('Tutor_Course_Evidence'), ('Tutor_Course_Programming_Language'), ('Assessment_Student'), ('Assessment_Topic'),
    ('ChatMessage'), ('Class_Cancellation_Request'), ('Class_Reminder'), ('Complaint'),
    ('Course_Leave_Settlement'), ('Course_Plan_Session'), ('Group_Class_Attendance'), ('Group_Class_Topic'),
    ('Individual_Class_Attendance'), ('Makeup_Class_Student'), ('Makeup_Class_Topic'), ('Payment'),
    ('Request_Slot'), ('Tutor_Replacement_Class_Transfer'), ('Assessment_Mark_Correction'), ('Assessment_Submission_File'),
    ('Complaint_Status_History'), ('Individual_Class_Topic'), ('Notification'), ('Payment_Admin_Audit'),
    ('Study_Preference'), ('Study_Recommendation'), ('Study_Task'), ('Tutor_Monitoring'),
    ('Tutor_Monitoring_History'), ('Topic_Study_Request'), ('Topic_Study_Session'), ('Topic_Feedback'),
    ('Request_Makeup_Topic'), ('Course_Restriction'), ('Course_Restriction_History'), ('Course_Restriction_Setting'),
    ('Course_Performance_Check'), ('Course_Restriction_Stay'), ('App_Setting'), ('Tutor_Performance_Setting'),
    ('Class_Session_Timing'), ('Tutor_Incident'), ('Class_Fee_Choice'), ('Tutor_Warning'),
    ('Tutor_Leave'), ('Tutor_Extra_Skill'), ('Lesson_Plan'), ('Lesson_Objective'),
    ('Lesson_Plan_Objective'), ('Lesson_Progress_Log'), ('Class_Feedback'), ('Class_Feedback_Weak_Area'),
    ('Learning_Goal'), ('Student_Badge'), ('Quiz_Question'), ('Quiz_Answer'),
    ('Course_Certificate'), ('Password_Reset_Request'), ('Faq'), ('Support_Ticket'),
    ('Support_Ticket_Reply'), ('Parent_Tutor_Message'), ('Notification_Preference'), ('Study_Material'),
    ('Feedback_Reply')
) AS v (name)
WHERE OBJECT_ID('dbo.' + v.name, 'U') IS NULL;

IF @missing IS NOT NULL
    RAISERROR(N'The database is not complete. Missing tables: %s', 16, 1, @missing);
ELSE IF (SELECT COUNT(*) FROM dbo.Course_Topic) <> 220 OR NOT EXISTS (SELECT 1 FROM dbo.Users WHERE role = 'Admin')
    RAISERROR(N'The tables are ready, but some starting data is missing. Check the errors above.', 16, 1);
ELSE
    PRINT N'House of Tutor database is ready.';
GO
SET NOEXEC OFF;


/*  Special topics of a student and experience per subject.
    Run after AdminSettings.sql. Safe to run again. */

IF COL_LENGTH('dbo.Course_Topic', 'student_id') IS NULL
    ALTER TABLE dbo.Course_Topic ADD student_id INT NULL
        CONSTRAINT FK_Course_Topic_Student REFERENCES dbo.Student(student_id);
GO
/*  A special topic has status 'Special', so lists of Active topics never show it. */
DECLARE @check sysname = (SELECT name FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID('dbo.Course_Topic') AND definition LIKE '%status%' AND name <> 'CK_Course_Topic_Status');
IF @check IS NOT NULL EXEC('ALTER TABLE dbo.Course_Topic DROP CONSTRAINT [' + @check + ']');
IF OBJECT_ID('dbo.CK_Course_Topic_Status') IS NULL
    ALTER TABLE dbo.Course_Topic ADD CONSTRAINT CK_Course_Topic_Status
        CHECK (status IN ('Active', 'Inactive', 'Special') AND (status <> 'Special' OR student_id IS NOT NULL));
GO
/*  One name per subject for subject topics; one per student and subject for special ones. */
IF EXISTS (SELECT 1 FROM sys.key_constraints WHERE name = 'UQ_Course_Topic_Name')
    ALTER TABLE dbo.Course_Topic DROP CONSTRAINT UQ_Course_Topic_Name;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_Course_Topic_Subject')
    CREATE UNIQUE INDEX UX_Course_Topic_Subject ON dbo.Course_Topic (course_id, topic_name) WHERE student_id IS NULL;
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_Course_Topic_Special')
    CREATE UNIQUE INDEX UX_Course_Topic_Special ON dbo.Course_Topic (student_id, course_id, topic_name) WHERE student_id IS NOT NULL;
GO
IF COL_LENGTH('dbo.Tutor_Course', 'experience_years') IS NULL
    ALTER TABLE dbo.Tutor_Course ADD experience_years INT NULL
        CONSTRAINT CK_Tutor_Course_Experience CHECK (experience_years BETWEEN 0 AND 60);
GO














/*  Four more Admin settings: tutor reply time, class feedback edit days and password reset limits.
    Run after AdminSettings.sql. Safe to run again: saved values are kept.
    The defaults are the numbers that were fixed in the API before. */

GO
IF COL_LENGTH('dbo.App_Setting', 'tutor_reply_minutes') IS NULL
    ALTER TABLE dbo.App_Setting ADD tutor_reply_minutes INT NOT NULL
        CONSTRAINT DF_App_Setting_Reply DEFAULT 2 CONSTRAINT CK_App_Setting_Reply CHECK (tutor_reply_minutes BETWEEN 1 AND 1440);
GO
IF COL_LENGTH('dbo.App_Setting', 'feedback_edit_days') IS NULL
    ALTER TABLE dbo.App_Setting ADD feedback_edit_days INT NOT NULL
        CONSTRAINT DF_App_Setting_EditDays DEFAULT 7 CONSTRAINT CK_App_Setting_EditDays CHECK (feedback_edit_days BETWEEN 1 AND 60);
GO
IF COL_LENGTH('dbo.App_Setting', 'reset_requests_per_day') IS NULL
    ALTER TABLE dbo.App_Setting ADD reset_requests_per_day INT NOT NULL
        CONSTRAINT DF_App_Setting_Resets DEFAULT 3 CONSTRAINT CK_App_Setting_Resets CHECK (reset_requests_per_day BETWEEN 1 AND 20);
GO
IF COL_LENGTH('dbo.App_Setting', 'reset_approved_hours') IS NULL
    ALTER TABLE dbo.App_Setting ADD reset_approved_hours INT NOT NULL
        CONSTRAINT DF_App_Setting_ResetHours DEFAULT 24 CONSTRAINT CK_App_Setting_ResetHours CHECK (reset_approved_hours BETWEEN 1 AND 168);
GO






/*  Admin Settings and profile photos.
    Run after TutorPerformance.sql. Safe to run again.
    Changes existing data: every LT room gets the tutors-per-room number from the settings. */
USE HouseofTutorDb;
GO
IF OBJECT_ID('dbo.App_Setting') IS NULL
    CREATE TABLE dbo.App_Setting (
        setting_id                  INT          NOT NULL CONSTRAINT PK_App_Setting PRIMARY KEY CONSTRAINT CK_App_Setting_One CHECK (setting_id = 1),
        tutors_per_lt_room          INT          NOT NULL CONSTRAINT CK_App_Setting_Tutors CHECK (tutors_per_lt_room BETWEEN 1 AND 50),
        students_per_group          INT          NOT NULL CONSTRAINT CK_App_Setting_Students CHECK (students_per_group BETWEEN 2 AND 100),
        attendance_auto_accept_days INT          NOT NULL CONSTRAINT CK_App_Setting_Days CHECK (attendance_auto_accept_days BETWEEN 1 AND 30),
        max_radius_km               DECIMAL(6,2) NOT NULL CONSTRAINT CK_App_Setting_Radius CHECK (max_radius_km BETWEEN 1 AND 500),
        extended_fee_multiplier     DECIMAL(4,2) NOT NULL CONSTRAINT CK_App_Setting_Multiplier CHECK (extended_fee_multiplier BETWEEN 1 AND 10),
        quiz_pass_percentage        DECIMAL(5,2) NOT NULL CONSTRAINT CK_App_Setting_Pass CHECK (quiz_pass_percentage BETWEEN 1 AND 100),
        reminder_lead_minutes       INT          NOT NULL CONSTRAINT CK_App_Setting_Lead CHECK (reminder_lead_minutes BETWEEN 5 AND 120)
    );
GO
IF NOT EXISTS (SELECT 1 FROM dbo.App_Setting)
    INSERT INTO dbo.App_Setting (setting_id, tutors_per_lt_room, students_per_group, attendance_auto_accept_days,
        max_radius_km, extended_fee_multiplier, quiz_pass_percentage, reminder_lead_minutes)
    VALUES (1, 3, 10, 3, 50, 2, 50, 15);
GO
IF COL_LENGTH('dbo.Users', 'profile_image') IS NULL
    ALTER TABLE dbo.Users ADD profile_image NVARCHAR(260) NULL;
GO
UPDATE dbo.LT_Room SET capacity = (SELECT tutors_per_lt_room FROM dbo.App_Setting);
GO
/*  Group size was capped at 10 by a constraint; the Admin now decides it. */
DECLARE @check sysname = (SELECT name FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID('dbo.Study_Group') AND definition LIKE '%max_students%' AND name <> 'CK_Study_Group_MaxStudents');
IF @check IS NOT NULL EXEC('ALTER TABLE dbo.Study_Group DROP CONSTRAINT [' + @check + ']');
IF OBJECT_ID('dbo.CK_Study_Group_MaxStudents') IS NULL
    ALTER TABLE dbo.Study_Group ADD CONSTRAINT CK_Study_Group_MaxStudents CHECK (max_students BETWEEN 1 AND 100);
GO
/*  Study groups that are not over take the group size. Nobody is removed. */
UPDATE g SET
    max_students = s.students_per_group,
    status = CASE WHEN g.status NOT IN ('Open', 'Full') THEN g.status
                  WHEN (SELECT COUNT(*) FROM dbo.Study_Group_Member m
                        WHERE m.study_group_id = g.study_group_id AND m.status = 'Active') >= s.students_per_group THEN 'Full'
                  ELSE 'Open' END
FROM dbo.Study_Group g CROSS JOIN dbo.App_Setting s
WHERE g.status NOT IN ('Completed', 'Cancelled');
GO