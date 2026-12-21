-- Run once in an existing automation database, in a session with no open transaction.
-- Creates configuration, job/rule history, indexes and a latest-run view.
-- Never creates or drops a database, login or scheduled job.
-- SQL Server 2012+ T-SQL syntax (the bundled driver targets supported SQL Server versions).
IF @@TRANCOUNT <> 0
BEGIN
    RAISERROR (N'Run the schema installation outside an existing transaction.', 16, 1);
    RETURN;
END;

SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF OBJECT_ID(N'dbo.CleanupRules') IS NOT NULL
        OR OBJECT_ID(N'dbo.CleanupJobRuns') IS NOT NULL
        OR OBJECT_ID(N'dbo.CleanupRuleRuns') IS NOT NULL
        OR OBJECT_ID(N'dbo.vw_CleanupRulesLastRun') IS NOT NULL
    BEGIN
        ;THROW 50001, N'A cleanup schema object already exists; installation will not overwrite it.', 1;
    END;

    CREATE TABLE dbo.CleanupRules
    (
        RuleId uniqueidentifier NOT NULL
            CONSTRAINT DF_CleanupRules_RuleId DEFAULT NEWID(),
        JobName nvarchar(128) NOT NULL,
        CleanupPath nvarchar(2048) NOT NULL,
        FileExtension nvarchar(64) NOT NULL,
        RetentionDays int NOT NULL,
        IncludeSubfolders bit NOT NULL
            CONSTRAINT DF_CleanupRules_IncludeSubfolders DEFAULT (0),
        Enabled bit NOT NULL
            CONSTRAINT DF_CleanupRules_Enabled DEFAULT (1),
        CONSTRAINT PK_CleanupRules PRIMARY KEY (RuleId),
        CONSTRAINT CK_CleanupRules_JobName CHECK (LEN(LTRIM(RTRIM(JobName))) > 0),
        CONSTRAINT CK_CleanupRules_CleanupPath CHECK (LEN(LTRIM(RTRIM(CleanupPath))) > 0),
        CONSTRAINT CK_CleanupRules_RetentionDays CHECK (RetentionDays BETWEEN 1 AND 36500)
    );

    CREATE INDEX IX_CleanupRules_JobName ON dbo.CleanupRules (JobName) INCLUDE (Enabled);

    CREATE TABLE dbo.CleanupJobRuns
    (
        RunId uniqueidentifier NOT NULL CONSTRAINT PK_CleanupJobRuns PRIMARY KEY,
        JobName nvarchar(128) NOT NULL,
        MachineName nvarchar(128) NOT NULL,
        StartedAtUtc datetime2(7) NOT NULL,
        EndedAtUtc datetime2(7) NULL,
        Status nvarchar(32) NOT NULL,
        ConfiguredRuleCount int NOT NULL,
        EnabledRuleCount int NOT NULL,
        ProcessedRuleCount int NULL,
        UnattemptedRuleCount int NULL,
        PlannedCount bigint NULL,
        DeletedCount bigint NULL,
        DeletedBytesObserved bigint NULL,
        SkippedCount bigint NULL,
        ErrorCount bigint NULL,
        CONSTRAINT CK_CleanupJobRuns_Status CHECK (Status IN (N'Running', N'Completed', N'Partial', N'Failed', N'Blocked')),
        CONSTRAINT CK_CleanupJobRuns_End CHECK ((Status = N'Running' AND EndedAtUtc IS NULL) OR (Status <> N'Running' AND EndedAtUtc IS NOT NULL))
    );

    CREATE INDEX IX_CleanupJobRuns_JobName_Start
        ON dbo.CleanupJobRuns (JobName, StartedAtUtc DESC);

    CREATE TABLE dbo.CleanupRuleRuns
    (
        RuleRunId uniqueidentifier NOT NULL CONSTRAINT PK_CleanupRuleRuns PRIMARY KEY,
        RunId uniqueidentifier NOT NULL,
        RuleId uniqueidentifier NOT NULL,
        CleanupPath nvarchar(2048) NOT NULL,
        FilePattern nvarchar(66) NOT NULL,
        RetentionDays int NOT NULL,
        IncludeSubfolders bit NOT NULL,
        StartedAtUtc datetime2(7) NOT NULL,
        EndedAtUtc datetime2(7) NULL,
        Status nvarchar(32) NOT NULL,
        PlannedCount bigint NULL,
        DeletedCount bigint NULL,
        DeletedBytesObserved bigint NULL,
        SkippedCount bigint NULL,
        ErrorCount bigint NULL,
        HadExceptions bit NULL,
        ErrorMessage nvarchar(max) NULL,
        CONSTRAINT FK_CleanupRuleRuns_JobRun FOREIGN KEY (RunId) REFERENCES dbo.CleanupJobRuns (RunId),
        CONSTRAINT UQ_CleanupRuleRuns_Run_Rule UNIQUE (RunId, RuleId),
        CONSTRAINT CK_CleanupRuleRuns_Status CHECK (Status IN (N'Running', N'Completed', N'Partial', N'Failed', N'Blocked')),
        CONSTRAINT CK_CleanupRuleRuns_End CHECK ((Status = N'Running' AND EndedAtUtc IS NULL) OR (Status <> N'Running' AND EndedAtUtc IS NOT NULL)),
        CONSTRAINT CK_CleanupRuleRuns_RetentionDays CHECK (RetentionDays BETWEEN 1 AND 36500)
    );

    -- RuleId deliberately has no configuration FK: deleting a rule must not erase
    -- or prevent recording its historical execution snapshot.
    CREATE INDEX IX_CleanupRuleRuns_RuleId_End
        ON dbo.CleanupRuleRuns (RuleId, EndedAtUtc DESC);

    -- Dynamic batch is required because CREATE VIEW must begin its batch.
    EXEC(N'CREATE VIEW dbo.vw_CleanupRulesLastRun AS
        SELECT r.RuleId, r.JobName, r.CleanupPath, r.FileExtension,
            r.RetentionDays, r.IncludeSubfolders, r.Enabled,
            h.RunId AS LastRunId, h.EndedAtUtc AS LastExecutedAtUtc,
            h.HadExceptions AS LastHadExceptions, h.Status AS LastStatus,
            h.MachineName AS LastMachineName
        FROM dbo.CleanupRules AS r
        OUTER APPLY
        (
            SELECT TOP (1) rr.RunId, rr.EndedAtUtc, rr.HadExceptions,
                rr.Status, j.MachineName
            FROM dbo.CleanupRuleRuns AS rr
            INNER JOIN dbo.CleanupJobRuns AS j ON j.RunId = rr.RunId
            WHERE rr.RuleId = r.RuleId AND rr.EndedAtUtc IS NOT NULL
            ORDER BY rr.EndedAtUtc DESC, rr.RuleRunId DESC
        ) AS h;');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
    BEGIN
        ROLLBACK TRANSACTION;
    END;
    ;THROW;
END CATCH;
