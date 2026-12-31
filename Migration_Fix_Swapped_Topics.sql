/* Puts the seeded Math and Software engineering topics back under the right course.
   The old SQLQuery.sql had these two course IDs the wrong way round.
   Back up HouseofTutorDb first. Topics you typed yourself are not moved. Safe to run more than once.
   Nothing is changed if any of these topics is already used, for example by a class or a quiz. */
USE HouseofTutorDb;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
BEGIN TRANSACTION;

DECLARE @seed TABLE (topic_name varchar(200) PRIMARY KEY, right_course varchar(100), wrong_course varchar(100));
INSERT INTO @seed (topic_name, right_course, wrong_course) VALUES
    ('Introduction to Software Engineering', 'Software engineering', 'Math'),
    ('Software Development Life Cycle (SDLC)', 'Software engineering', 'Math'),
    ('Software Process Models', 'Software engineering', 'Math'),
    ('Requirements Engineering', 'Software engineering', 'Math'),
    ('Software Requirement Specification (SRS)', 'Software engineering', 'Math'),
    ('Software Design Principles', 'Software engineering', 'Math'),
    ('Unified Modeling Language (UML)', 'Software engineering', 'Math'),
    ('Software Architecture', 'Software engineering', 'Math'),
    ('Object-Oriented Software Engineering', 'Software engineering', 'Math'),
    ('Software Testing Fundamentals', 'Software engineering', 'Math'),
    ('Unit Testing and Integration Testing', 'Software engineering', 'Math'),
    ('System Testing and Acceptance Testing', 'Software engineering', 'Math'),
    ('Software Quality Assurance', 'Software engineering', 'Math'),
    ('Software Project Management', 'Software engineering', 'Math'),
    ('Agile Software Development', 'Software engineering', 'Math'),
    ('Software Maintenance and Evolution', 'Software engineering', 'Math'),
    ('Software Configuration Management', 'Software engineering', 'Math'),
    ('Software Risk Management', 'Software engineering', 'Math'),
    ('Software Metrics and Estimation', 'Software engineering', 'Math'),
    ('DevOps and Software Deployment', 'Software engineering', 'Math'),
    ('Introduction to Mathematics', 'Math', 'Software engineering'),
    ('Set Theory and Operations', 'Math', 'Software engineering'),
    ('Relations and Functions', 'Math', 'Software engineering'),
    ('Logic and Propositions', 'Math', 'Software engineering'),
    ('Matrices and Matrix Operations', 'Math', 'Software engineering'),
    ('Determinants and Linear Equations', 'Math', 'Software engineering'),
    ('Vectors and Vector Operations', 'Math', 'Software engineering'),
    ('Limits and Continuity', 'Math', 'Software engineering'),
    ('Differentiation', 'Math', 'Software engineering'),
    ('Applications of Derivatives', 'Math', 'Software engineering'),
    ('Integration', 'Math', 'Software engineering'),
    ('Applications of Integration', 'Math', 'Software engineering'),
    ('Differential Equations', 'Math', 'Software engineering'),
    ('Probability Theory', 'Math', 'Software engineering'),
    ('Statistics and Data Analysis', 'Math', 'Software engineering'),
    ('Permutations and Combinations', 'Math', 'Software engineering'),
    ('Discrete Mathematics', 'Math', 'Software engineering'),
    ('Graph Theory', 'Math', 'Software engineering'),
    ('Boolean Algebra', 'Math', 'Software engineering'),
    ('Numerical Methods', 'Math', 'Software engineering');

DROP TABLE IF EXISTS #move;
SELECT t.topic_id, t.topic_name, w.course_title AS wrong_course, r.course_title AS right_course, r.course_id AS right_course_id
INTO #move
FROM @seed s
JOIN dbo.Course w ON w.course_title = s.wrong_course
JOIN dbo.Course r ON r.course_title = s.right_course
JOIN dbo.Course_Topic t WITH (UPDLOCK, HOLDLOCK) ON t.course_id = w.course_id AND t.topic_name = s.topic_name;

-- Look in every table that points to a topic, and in Study_Material, which has no foreign key.
DROP TABLE IF EXISTS #used;
CREATE TABLE #used (topic_id int, used_in sysname);
DECLARE @sql nvarchar(max) = N'';
SELECT @sql += N'INSERT INTO #used SELECT DISTINCT x.' + QUOTENAME(COL_NAME(k.parent_object_id, k.parent_column_id))
    + N', ''' + OBJECT_NAME(k.parent_object_id) + N''' FROM dbo.' + QUOTENAME(OBJECT_NAME(k.parent_object_id))
    + N' x JOIN #move m ON m.topic_id = x.' + QUOTENAME(COL_NAME(k.parent_object_id, k.parent_column_id)) + N';'
FROM sys.foreign_key_columns k
WHERE k.referenced_object_id = OBJECT_ID('dbo.Course_Topic');
IF OBJECT_ID('dbo.Study_Material') IS NOT NULL
    SET @sql += N'INSERT INTO #used SELECT DISTINCT x.topic_id, ''Study_Material'' FROM dbo.Study_Material x JOIN #move m ON m.topic_id = x.topic_id;';
EXEC sys.sp_executesql @sql;

-- The right course may already have a topic with the same name.
INSERT INTO #used
SELECT m.topic_id, 'Course_Topic (same name)'
FROM #move m JOIN dbo.Course_Topic t ON t.course_id = m.right_course_id AND t.topic_name = m.topic_name;

IF NOT EXISTS (SELECT 1 FROM #move)
BEGIN
    ROLLBACK TRANSACTION;
    PRINT N'No topic is under the wrong course. Nothing was changed.';
END
ELSE IF EXISTS (SELECT 1 FROM #used)
BEGIN
    SELECT m.topic_id, m.topic_name, m.wrong_course, u.used_in
    FROM #used u JOIN #move m ON m.topic_id = u.topic_id
    ORDER BY m.wrong_course, m.topic_id;
    ROLLBACK TRANSACTION;
    RAISERROR(N'Nothing was changed: the topics listed above are already in use.', 16, 1);
END
ELSE
BEGIN
    UPDATE t SET course_id = m.right_course_id
    FROM dbo.Course_Topic t JOIN #move m ON m.topic_id = t.topic_id;
    DECLARE @moved int = @@ROWCOUNT;
    COMMIT TRANSACTION;
    PRINT CONCAT(@moved, N' topics were moved to the right course.');
END;
GO
