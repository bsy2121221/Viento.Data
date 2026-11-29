/* =====================================================================
   VIENTO - Phase 0 deployment script (Foundation)
   Run in SSMS against the Viento database.
   Safe to run more than once: schemas, tables and indexes are created only if missing,
   procedures use CREATE OR ALTER, seed data uses MERGE.
   Generated from the individual files in this project; edit those, not this file.
   ===================================================================== */
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT N'--- Schemas ---';
GO
IF SCHEMA_ID(N'cart') IS NULL EXEC (N'CREATE SCHEMA [cart] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'catalog') IS NULL EXEC (N'CREATE SCHEMA [catalog] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'content') IS NULL EXEC (N'CREATE SCHEMA [content] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'finance') IS NULL EXEC (N'CREATE SCHEMA [finance] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'identity') IS NULL EXEC (N'CREATE SCHEMA [identity] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'inventory') IS NULL EXEC (N'CREATE SCHEMA [inventory] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'notifications') IS NULL EXEC (N'CREATE SCHEMA [notifications] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'ordering') IS NULL EXEC (N'CREATE SCHEMA [ordering] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'payments') IS NULL EXEC (N'CREATE SCHEMA [payments] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'people') IS NULL EXEC (N'CREATE SCHEMA [people] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'promotions') IS NULL EXEC (N'CREATE SCHEMA [promotions] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'reporting') IS NULL EXEC (N'CREATE SCHEMA [reporting] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'reviews') IS NULL EXEC (N'CREATE SCHEMA [reviews] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'sellers') IS NULL EXEC (N'CREATE SCHEMA [sellers] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'shipping') IS NULL EXEC (N'CREATE SCHEMA [shipping] AUTHORIZATION [dbo]');
GO
IF SCHEMA_ID(N'support') IS NULL EXEC (N'CREATE SCHEMA [support] AUTHORIZATION [dbo]');
GO

PRINT N'--- Tables ---';
GO

-- Tables/dbo/OutboxMessages.sql
IF OBJECT_ID(N'[dbo].[OutboxMessages]', N'U') IS NULL
BEGIN
    CREATE TABLE [dbo].[OutboxMessages]
    (
        [Id]            BIGINT           IDENTITY (1, 1) NOT NULL,
        [MessageId]     UNIQUEIDENTIFIER NOT NULL,
        [Type]          NVARCHAR (200)   NOT NULL,
        [Payload]       NVARCHAR (MAX)   NOT NULL,
        [Status]        TINYINT          NOT NULL CONSTRAINT [DF_OutboxMessages_Status] DEFAULT (0),
        [Attempts]      INT              NOT NULL CONSTRAINT [DF_OutboxMessages_Attempts] DEFAULT (0),
        [OccurredAt]    DATETIME2 (3)    NOT NULL CONSTRAINT [DF_OutboxMessages_OccurredAt] DEFAULT (SYSUTCDATETIME()),
        [NextAttemptAt] DATETIME2 (3)    NOT NULL CONSTRAINT [DF_OutboxMessages_NextAttemptAt] DEFAULT (SYSUTCDATETIME()),
        [LockedUntil]   DATETIME2 (3)    NULL,
        [ProcessedAt]   DATETIME2 (3)    NULL,
        [LastError]     NVARCHAR (2000)  NULL,
        CONSTRAINT [PK_OutboxMessages] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [UQ_OutboxMessages_MessageId] UNIQUE NONCLUSTERED ([MessageId] ASC),
        CONSTRAINT [CK_OutboxMessages_Status] CHECK ([Status] IN (0, 1, 2, 3)),
        CONSTRAINT [CK_OutboxMessages_Payload] CHECK (ISJSON([Payload]) = 1)
    );
    PRINT N'Created [dbo].[OutboxMessages]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_OutboxMessages_Due' AND object_id = OBJECT_ID(N'[dbo].[OutboxMessages]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_OutboxMessages_Due]
        ON [dbo].[OutboxMessages] ([Status] ASC, [NextAttemptAt] ASC)
        INCLUDE ([LockedUntil])
        WHERE ([Status] IN (0, 1));
    PRINT N'Created index IX_OutboxMessages_Due';
END
GO

PRINT N'--- Stored procedures ---';
GO

-- Stored Procedures/dbo/usp_System_Ping.sql
-- Phase 0 smoke test: proves API → Dapper → stored procedure works. Called by GET /api/v1/system/ping-db.
CREATE OR ALTER PROCEDURE [dbo].[usp_System_Ping]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        SYSUTCDATETIME()                                   AS [ServerTimeUtc],
        DB_NAME()                                          AS [DatabaseName],
        CAST(@@SERVERNAME AS NVARCHAR (128))               AS [ServerName],
        CAST(SERVERPROPERTY('ProductVersion') AS NVARCHAR (128)) AS [SqlVersion];
END
GO

-- Stored Procedures/dbo/usp_System_ThrowTest.sql
-- Development helper: raises the given business error so the THROW → ProblemDetails mapping can be tested.
-- Called by POST /api/v1/dev/sql-error (Development only).
CREATE OR ALTER PROCEDURE [dbo].[usp_System_ThrowTest]
    @ErrorNumber INT,
    @Message     NVARCHAR (2048)
AS
BEGIN
    SET NOCOUNT ON;

    IF @ErrorNumber NOT BETWEEN 50000 AND 99999
        THROW 50400, N'Common.InvalidErrorNumber|Error number must be between 50000 and 99999.', 1;

    THROW @ErrorNumber, @Message, 1;
END
GO

-- Stored Procedures/dbo/usp_Outbox_Enqueue.sql
-- Adds an event to the outbox. Call inside the same transaction as the business change.
CREATE OR ALTER PROCEDURE [dbo].[usp_Outbox_Enqueue]
    @MessageId UNIQUEIDENTIFIER,
    @Type      NVARCHAR (200),
    @Payload   NVARCHAR (MAX)
AS
BEGIN
    SET NOCOUNT ON;

    IF NULLIF(LTRIM(RTRIM(@Type)), N'') IS NULL
        THROW 50400, N'Outbox.TypeRequired|Outbox message type is required.', 1;

    IF ISJSON(@Payload) <> 1
        THROW 50400, N'Outbox.InvalidPayload|Outbox payload must be valid JSON.', 1;

    INSERT INTO [dbo].[OutboxMessages] ([MessageId], [Type], [Payload])
    VALUES (@MessageId, @Type, @Payload);
END
GO

-- Stored Procedures/dbo/usp_Outbox_ClaimPending.sql
-- Claims a batch of due messages for the dispatcher and locks them for @LockSeconds.
-- READPAST lets several API instances run the dispatcher without picking the same rows.
-- A message stuck in Processing (the API crashed mid-way) is picked up again once its lock expires.
CREATE OR ALTER PROCEDURE [dbo].[usp_Outbox_ClaimPending]
    @BatchSize   INT = 20,
    @LockSeconds INT = 60
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    WITH [Due] AS
    (
        SELECT TOP (@BatchSize)
            [Id], [MessageId], [Type], [Payload], [OccurredAt], [Attempts], [Status], [LockedUntil]
        FROM [dbo].[OutboxMessages] WITH (ROWLOCK, UPDLOCK, READPAST)
        WHERE ([Status] = 0 AND [NextAttemptAt] <= @Now)
           OR ([Status] = 1 AND [LockedUntil] < @Now)
        ORDER BY [Id]
    )
    UPDATE [Due]
    SET [Status]      = 1,
        [LockedUntil] = DATEADD(SECOND, @LockSeconds, @Now),
        [Attempts]    = [Attempts] + 1
    OUTPUT
        [inserted].[Id],
        [inserted].[MessageId],
        [inserted].[Type],
        [inserted].[Payload],
        [inserted].[OccurredAt],
        [inserted].[Attempts];
END
GO

-- Stored Procedures/dbo/usp_Outbox_MarkProcessed.sql
CREATE OR ALTER PROCEDURE [dbo].[usp_Outbox_MarkProcessed]
    @Id BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [dbo].[OutboxMessages]
    SET [Status]      = 2,
        [ProcessedAt] = SYSUTCDATETIME(),
        [LockedUntil] = NULL,
        [LastError]   = NULL
    WHERE [Id] = @Id;
END
GO

-- Stored Procedures/dbo/usp_Outbox_MarkFailed.sql
-- Records a failure. Retries with exponential backoff (1, 2, 4, 8 ... minutes, max ~8.5 hours)
-- until @MaxAttempts is reached, then marks the message Failed (3) for manual review.
CREATE OR ALTER PROCEDURE [dbo].[usp_Outbox_MarkFailed]
    @Id          BIGINT,
    @Error       NVARCHAR (2000),
    @MaxAttempts INT = 5
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [dbo].[OutboxMessages]
    SET [Status]        = CASE WHEN [Attempts] >= @MaxAttempts THEN 3 ELSE 0 END,
        [LastError]     = @Error,
        [LockedUntil]   = NULL,
        [NextAttemptAt] = DATEADD(MINUTE, POWER(2, CASE WHEN [Attempts] > 9 THEN 9 ELSE [Attempts] - 1 END), SYSUTCDATETIME())
    WHERE [Id] = @Id;
END
GO

PRINT N'Phase 0 deployment complete.';
GO
