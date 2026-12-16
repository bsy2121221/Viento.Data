/* =====================================================================
   VIENTO - WhatsApp delivery for marketplace notifications (before Phase 8).
   Run in SSMS against the Viento database, after SocialLogin_Deploy.sql.
   - notifications.NotificationTemplates allows Channel 4 = WhatsApp (no subject, like SMS).
   - notifications.UserNotificationPreferences.WhatsAppEnabled (default on).
   - New notifications.WhatsAppLogs (delivery log, deduplicated like SmsLogs).
   - Delivery log, preference and template procedures understand WhatsApp.
   - Seed: one WhatsApp template (preview text) for every code that has an SMS template; none for admin.* alerts.
   WhatsApp OTP is not affected (it does not use these tables).
   Safe to run more than once. Built from the individual files in this project; edit those, not this file.
   ===================================================================== */
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT N'--- Existing tables ---';
GO

-- WhatsApp notifications: changes to notification tables created in Phase 6, for an existing database.
-- The table files already contain them. Safe to run more than once.
-- 1) NotificationTemplates.Channel allows 4 = WhatsApp, and WhatsApp (like SMS) needs no subject.
-- 2) UserNotificationPreferences gets WhatsAppEnabled (default on).
-- 3) New table notifications.WhatsAppLogs (created further down from Tables/notifications/WhatsAppLogs.sql).
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_NotificationTemplates_Channel'
               AND parent_object_id = OBJECT_ID(N'[notifications].[NotificationTemplates]') AND definition NOT LIKE N'%4%')
BEGIN
    ALTER TABLE [notifications].[NotificationTemplates] DROP CONSTRAINT [CK_NotificationTemplates_Channel];
    PRINT N'Dropped constraint CK_NotificationTemplates_Channel';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_NotificationTemplates_Channel'
                   AND parent_object_id = OBJECT_ID(N'[notifications].[NotificationTemplates]'))
BEGIN
    ALTER TABLE [notifications].[NotificationTemplates] WITH CHECK
        ADD CONSTRAINT [CK_NotificationTemplates_Channel] CHECK ([Channel] IN (1, 2, 3, 4));
    PRINT N'Created constraint CK_NotificationTemplates_Channel (1-4)';
END
GO

IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_NotificationTemplates_Subject'
               AND parent_object_id = OBJECT_ID(N'[notifications].[NotificationTemplates]') AND definition NOT LIKE N'%4%')
BEGIN
    ALTER TABLE [notifications].[NotificationTemplates] DROP CONSTRAINT [CK_NotificationTemplates_Subject];
    PRINT N'Dropped constraint CK_NotificationTemplates_Subject';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_NotificationTemplates_Subject'
                   AND parent_object_id = OBJECT_ID(N'[notifications].[NotificationTemplates]'))
BEGIN
    ALTER TABLE [notifications].[NotificationTemplates] WITH CHECK
        ADD CONSTRAINT [CK_NotificationTemplates_Subject] CHECK ([Channel] IN (1, 4) OR [Subject] IS NOT NULL);
    PRINT N'Created constraint CK_NotificationTemplates_Subject (SMS and WhatsApp need no subject)';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'[notifications].[UserNotificationPreferences]') AND name = N'WhatsAppEnabled')
BEGIN
    ALTER TABLE [notifications].[UserNotificationPreferences]
        ADD [WhatsAppEnabled] BIT NOT NULL CONSTRAINT [DF_UserNotificationPreferences_WhatsAppEnabled] DEFAULT (1);
    PRINT N'Added column UserNotificationPreferences.WhatsAppEnabled';
END
GO

PRINT N'--- New tables ---';
GO

-- Tables/notifications/WhatsAppLogs.sql
IF OBJECT_ID(N'[notifications].[WhatsAppLogs]', N'U') IS NULL
BEGIN
    CREATE TABLE [notifications].[WhatsAppLogs]
    (
        [Id]               BIGINT          IDENTITY (1, 1) NOT NULL,
        [UserId]           BIGINT          NULL,
        [TemplateCode]     VARCHAR (60)    NOT NULL,
        [MetaTemplateName] VARCHAR (512)   NULL,
        [MobileMasked]     VARCHAR (20)    NOT NULL,
        [Body]             NVARCHAR (1000) NOT NULL,
        [Status]           TINYINT         NOT NULL,
        [Error]            NVARCHAR (500)  NULL,
        [DedupKey]         VARCHAR (100)   NULL,
        [CreatedAt]        DATETIME2 (3)   NOT NULL CONSTRAINT [DF_WhatsAppLogs_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CompletedAt]      DATETIME2 (3)   NULL,
        CONSTRAINT [PK_WhatsAppLogs] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [CK_WhatsAppLogs_Status] CHECK ([Status] IN (0, 1, 2, 3))
    );
    PRINT N'Created [notifications].[WhatsAppLogs]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_WhatsAppLogs_DedupKey' AND object_id = OBJECT_ID(N'[notifications].[WhatsAppLogs]'))
    CREATE UNIQUE NONCLUSTERED INDEX [UX_WhatsAppLogs_DedupKey]
        ON [notifications].[WhatsAppLogs] ([DedupKey] ASC)
        WHERE ([DedupKey] IS NOT NULL);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_WhatsAppLogs_CreatedAt' AND object_id = OBJECT_ID(N'[notifications].[WhatsAppLogs]'))
    CREATE NONCLUSTERED INDEX [IX_WhatsAppLogs_CreatedAt]
        ON [notifications].[WhatsAppLogs] ([CreatedAt] DESC);
GO

PRINT N'--- Procedures ---';
GO

-- Stored Procedures/notifications/usp_DeliveryLog_Begin.sql
-- Starts an SMS (@Channel 1), email (@Channel 2) or WhatsApp (@Channel 4) delivery log row before the API calls the provider.
-- Idempotent on @DedupKey: if a row already exists and was Sent or Skipped, Proceed = 0 (do not send again); if it
-- Failed or is still Sending (a crash mid-send), the row is reused and Proceed = 1.
-- @Status 3 (Skipped by the user's preferences) records a finished row straight away and returns Proceed = 0.
-- @MetaTemplateName is the approved Meta template used for WhatsApp (ignored for SMS / email).
-- Results: LogId, Proceed.
CREATE OR ALTER PROCEDURE [notifications].[usp_DeliveryLog_Begin]
    @Channel          TINYINT,
    @UserId           BIGINT          = NULL,
    @TemplateCode     VARCHAR (60),
    @Recipient        NVARCHAR (256),
    @Subject          NVARCHAR (200)  = NULL,
    @Body             NVARCHAR (1000) = NULL,
    @DltTemplateId    VARCHAR (30)    = NULL,
    @DedupKey         VARCHAR (100)   = NULL,
    @Status           TINYINT         = 0,
    @MetaTemplateName VARCHAR (512)   = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Channel NOT IN (1, 2, 4)
        THROW 63400, N'Notifications.InvalidChannel|Delivery logs are kept for SMS, email and WhatsApp only.', 1;
    IF @Status NOT IN (0, 3)
        THROW 63400, N'Notifications.InvalidStatus|A delivery log starts as Sending or Skipped.', 1;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Id BIGINT, @Existing TINYINT;

    BEGIN TRAN;

    IF @Channel = 1
    BEGIN
        IF @DedupKey IS NOT NULL
            SELECT @Id = [Id], @Existing = [Status] FROM [notifications].[SmsLogs] WITH (UPDLOCK, HOLDLOCK) WHERE [DedupKey] = @DedupKey;

        IF @Id IS NULL
        BEGIN
            INSERT INTO [notifications].[SmsLogs] ([UserId], [TemplateCode], [DltTemplateId], [MobileMasked], [Body], [Status], [DedupKey],
                                                   [CreatedAt], [CompletedAt])
            VALUES (@UserId, @TemplateCode, @DltTemplateId, LEFT(@Recipient, 20), ISNULL(LEFT(@Body, 1000), N''), @Status, @DedupKey,
                    @Now, CASE WHEN @Status = 3 THEN @Now END);
            SET @Id = SCOPE_IDENTITY();
        END
        ELSE IF @Existing IN (0, 2) AND @Status = 0
            UPDATE [notifications].[SmsLogs] SET [Status] = 0, [Error] = NULL, [Body] = ISNULL(LEFT(@Body, 1000), N'') WHERE [Id] = @Id;
    END
    ELSE IF @Channel = 4
    BEGIN
        IF @DedupKey IS NOT NULL
            SELECT @Id = [Id], @Existing = [Status] FROM [notifications].[WhatsAppLogs] WITH (UPDLOCK, HOLDLOCK) WHERE [DedupKey] = @DedupKey;

        IF @Id IS NULL
        BEGIN
            INSERT INTO [notifications].[WhatsAppLogs] ([UserId], [TemplateCode], [MetaTemplateName], [MobileMasked], [Body], [Status],
                                                        [DedupKey], [CreatedAt], [CompletedAt])
            VALUES (@UserId, @TemplateCode, @MetaTemplateName, LEFT(@Recipient, 20), ISNULL(LEFT(@Body, 1000), N''), @Status,
                    @DedupKey, @Now, CASE WHEN @Status = 3 THEN @Now END);
            SET @Id = SCOPE_IDENTITY();
        END
        ELSE IF @Existing IN (0, 2) AND @Status = 0
            UPDATE [notifications].[WhatsAppLogs]
            SET [Status] = 0, [Error] = NULL, [Body] = ISNULL(LEFT(@Body, 1000), N''), [MetaTemplateName] = @MetaTemplateName
            WHERE [Id] = @Id;
    END
    ELSE
    BEGIN
        IF @DedupKey IS NOT NULL
            SELECT @Id = [Id], @Existing = [Status] FROM [notifications].[EmailLogs] WITH (UPDLOCK, HOLDLOCK) WHERE [DedupKey] = @DedupKey;

        IF @Id IS NULL
        BEGIN
            INSERT INTO [notifications].[EmailLogs] ([UserId], [TemplateCode], [EmailMasked], [Subject], [Status], [DedupKey],
                                                     [CreatedAt], [CompletedAt])
            VALUES (@UserId, @TemplateCode, @Recipient, ISNULL(LEFT(@Subject, 200), N''), @Status, @DedupKey,
                    @Now, CASE WHEN @Status = 3 THEN @Now END);
            SET @Id = SCOPE_IDENTITY();
        END
        ELSE IF @Existing IN (0, 2) AND @Status = 0
            UPDATE [notifications].[EmailLogs] SET [Status] = 0, [Error] = NULL WHERE [Id] = @Id;
    END

    COMMIT;

    SELECT @Id AS [LogId],
           CAST(CASE WHEN @Status = 0 AND (@Existing IS NULL OR @Existing IN (0, 2)) THEN 1 ELSE 0 END AS BIT) AS [Proceed];
END
GO

-- Stored Procedures/notifications/usp_DeliveryLog_Complete.sql
-- Finishes a delivery log row: @Status 1 = Sent, 2 = Failed (with @Error). @Channel 1 = SMS, 2 = email, 4 = WhatsApp.
CREATE OR ALTER PROCEDURE [notifications].[usp_DeliveryLog_Complete]
    @Channel TINYINT,
    @LogId   BIGINT,
    @Status  TINYINT,
    @Error   NVARCHAR (500) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @Status NOT IN (1, 2)
        THROW 63400, N'Notifications.InvalidStatus|A delivery can only finish as Sent or Failed.', 1;

    IF @Channel = 1
        UPDATE [notifications].[SmsLogs]
        SET [Status] = @Status, [Error] = LEFT(@Error, 500), [CompletedAt] = SYSUTCDATETIME()
        WHERE [Id] = @LogId;
    ELSE IF @Channel = 4
        UPDATE [notifications].[WhatsAppLogs]
        SET [Status] = @Status, [Error] = LEFT(@Error, 500), [CompletedAt] = SYSUTCDATETIME()
        WHERE [Id] = @LogId;
    ELSE
        UPDATE [notifications].[EmailLogs]
        SET [Status] = @Status, [Error] = LEFT(@Error, 500), [CompletedAt] = SYSUTCDATETIME()
        WHERE [Id] = @LogId;
END
GO

-- Stored Procedures/notifications/usp_DeliveryLog_List.sql
-- Admin: SMS (@Channel 1), email (@Channel 2) or WhatsApp (@Channel 4) delivery log, newest first. Filters: @Status, @TemplateCode,
-- @UserId, @Search (masked recipient, text or subject), @From/@To (UTC).
CREATE OR ALTER PROCEDURE [notifications].[usp_DeliveryLog_List]
    @Channel      TINYINT,
    @Status       TINYINT        = NULL,
    @TemplateCode VARCHAR (60)   = NULL,
    @UserId       BIGINT         = NULL,
    @Search       NVARCHAR (100) = NULL,
    @From         DATETIME2 (3)  = NULL,
    @To           DATETIME2 (3)  = NULL,
    @PageNumber   INT            = 1,
    @PageSize     INT            = 20,
    @SortBy       VARCHAR (20)   = NULL,
    @SortDir      VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;

    IF @Channel = 1
    BEGIN
        SELECT l.[Id], CAST(1 AS TINYINT) AS [Channel], l.[UserId], l.[TemplateCode], l.[MobileMasked] AS [Recipient],
               CAST(NULL AS NVARCHAR (200)) AS [Subject], l.[Body], l.[DltTemplateId], CAST(NULL AS VARCHAR (512)) AS [MetaTemplateName],
               l.[Status], l.[Error], l.[CreatedAt], l.[CompletedAt]
        FROM [notifications].[SmsLogs] l
        WHERE (@Status IS NULL OR l.[Status] = @Status)
          AND (@TemplateCode IS NULL OR l.[TemplateCode] = @TemplateCode)
          AND (@UserId IS NULL OR l.[UserId] = @UserId)
          AND (@From IS NULL OR l.[CreatedAt] >= @From)
          AND (@To IS NULL OR l.[CreatedAt] < @To)
          AND (@Pattern IS NULL OR l.[MobileMasked] LIKE @Pattern OR l.[Body] LIKE @Pattern)
        ORDER BY l.[Id] DESC
        OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

        SELECT COUNT(*) AS [TotalCount]
        FROM [notifications].[SmsLogs] l
        WHERE (@Status IS NULL OR l.[Status] = @Status)
          AND (@TemplateCode IS NULL OR l.[TemplateCode] = @TemplateCode)
          AND (@UserId IS NULL OR l.[UserId] = @UserId)
          AND (@From IS NULL OR l.[CreatedAt] >= @From)
          AND (@To IS NULL OR l.[CreatedAt] < @To)
          AND (@Pattern IS NULL OR l.[MobileMasked] LIKE @Pattern OR l.[Body] LIKE @Pattern);
    END
    ELSE IF @Channel = 4
    BEGIN
        SELECT l.[Id], CAST(4 AS TINYINT) AS [Channel], l.[UserId], l.[TemplateCode], l.[MobileMasked] AS [Recipient],
               CAST(NULL AS NVARCHAR (200)) AS [Subject], l.[Body], CAST(NULL AS VARCHAR (30)) AS [DltTemplateId], l.[MetaTemplateName],
               l.[Status], l.[Error], l.[CreatedAt], l.[CompletedAt]
        FROM [notifications].[WhatsAppLogs] l
        WHERE (@Status IS NULL OR l.[Status] = @Status)
          AND (@TemplateCode IS NULL OR l.[TemplateCode] = @TemplateCode)
          AND (@UserId IS NULL OR l.[UserId] = @UserId)
          AND (@From IS NULL OR l.[CreatedAt] >= @From)
          AND (@To IS NULL OR l.[CreatedAt] < @To)
          AND (@Pattern IS NULL OR l.[MobileMasked] LIKE @Pattern OR l.[Body] LIKE @Pattern OR l.[MetaTemplateName] LIKE @Pattern)
        ORDER BY l.[Id] DESC
        OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

        SELECT COUNT(*) AS [TotalCount]
        FROM [notifications].[WhatsAppLogs] l
        WHERE (@Status IS NULL OR l.[Status] = @Status)
          AND (@TemplateCode IS NULL OR l.[TemplateCode] = @TemplateCode)
          AND (@UserId IS NULL OR l.[UserId] = @UserId)
          AND (@From IS NULL OR l.[CreatedAt] >= @From)
          AND (@To IS NULL OR l.[CreatedAt] < @To)
          AND (@Pattern IS NULL OR l.[MobileMasked] LIKE @Pattern OR l.[Body] LIKE @Pattern OR l.[MetaTemplateName] LIKE @Pattern);
    END
    ELSE
    BEGIN
        SELECT l.[Id], CAST(2 AS TINYINT) AS [Channel], l.[UserId], l.[TemplateCode], l.[EmailMasked] AS [Recipient],
               l.[Subject], CAST(NULL AS NVARCHAR (1000)) AS [Body], CAST(NULL AS VARCHAR (30)) AS [DltTemplateId],
               CAST(NULL AS VARCHAR (512)) AS [MetaTemplateName], l.[Status], l.[Error],
               l.[CreatedAt], l.[CompletedAt]
        FROM [notifications].[EmailLogs] l
        WHERE (@Status IS NULL OR l.[Status] = @Status)
          AND (@TemplateCode IS NULL OR l.[TemplateCode] = @TemplateCode)
          AND (@UserId IS NULL OR l.[UserId] = @UserId)
          AND (@From IS NULL OR l.[CreatedAt] >= @From)
          AND (@To IS NULL OR l.[CreatedAt] < @To)
          AND (@Pattern IS NULL OR l.[EmailMasked] LIKE @Pattern OR l.[Subject] LIKE @Pattern)
        ORDER BY l.[Id] DESC
        OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

        SELECT COUNT(*) AS [TotalCount]
        FROM [notifications].[EmailLogs] l
        WHERE (@Status IS NULL OR l.[Status] = @Status)
          AND (@TemplateCode IS NULL OR l.[TemplateCode] = @TemplateCode)
          AND (@UserId IS NULL OR l.[UserId] = @UserId)
          AND (@From IS NULL OR l.[CreatedAt] >= @From)
          AND (@To IS NULL OR l.[CreatedAt] < @To)
          AND (@Pattern IS NULL OR l.[EmailMasked] LIKE @Pattern OR l.[Subject] LIKE @Pattern);
    END
END
GO

-- Stored Procedures/notifications/usp_Preference_List.sql
-- A user's saved notification switches. Categories without a row are on (the API fills in the defaults).
CREATE OR ALTER PROCEDURE [notifications].[usp_Preference_List]
    @UserId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Category], [SmsEnabled], [EmailEnabled], [WhatsAppEnabled], [UpdatedAt]
    FROM [notifications].[UserNotificationPreferences]
    WHERE [UserId] = @UserId;
END
GO

-- Stored Procedures/notifications/usp_Preference_Save.sql
-- Saves one category's SMS / email / WhatsApp switches for a user (insert or update).
-- @WhatsAppEnabled NULL keeps the saved value (on for a new row), so an older API build that does not send it still works.
CREATE OR ALTER PROCEDURE [notifications].[usp_Preference_Save]
    @UserId          BIGINT,
    @Category        VARCHAR (20),
    @SmsEnabled      BIT,
    @EmailEnabled    BIT,
    @WhatsAppEnabled BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Category NOT IN ('orders', 'returns', 'reviews', 'support', 'account', 'offers')
        THROW 63400, N'Notifications.InvalidCategory|Unknown notification category.', 1;

    BEGIN TRAN;

    UPDATE [notifications].[UserNotificationPreferences] WITH (UPDLOCK, HOLDLOCK)
    SET [SmsEnabled] = @SmsEnabled, [EmailEnabled] = @EmailEnabled, [WhatsAppEnabled] = ISNULL(@WhatsAppEnabled, [WhatsAppEnabled]),
        [UpdatedAt] = SYSUTCDATETIME()
    WHERE [UserId] = @UserId AND [Category] = @Category;

    IF @@ROWCOUNT = 0
        INSERT INTO [notifications].[UserNotificationPreferences] ([UserId], [Category], [SmsEnabled], [EmailEnabled], [WhatsAppEnabled])
        VALUES (@UserId, @Category, @SmsEnabled, @EmailEnabled, ISNULL(@WhatsAppEnabled, 1));

    COMMIT;
END
GO

-- Stored Procedures/notifications/usp_Template_Update.sql
-- Admin edit of one template's text, DLT id and on/off switch (WhatsApp: the preview text; the Meta template name and
-- parameters live in appsettings). Code, channel, audience and category are fixed by the
-- seed (the API sends events by code). Checks @RowVer. Returns the updated row.
CREATE OR ALTER PROCEDURE [notifications].[usp_Template_Update]
    @Id            INT,
    @Subject       NVARCHAR (200)  = NULL,
    @Body          NVARCHAR (4000),
    @DltTemplateId VARCHAR (30)    = NULL,
    @IsActive      BIT,
    @RowVer        BINARY (8),
    @UserId        BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NULLIF(LTRIM(RTRIM(@Body)), N'') IS NULL
        THROW 63400, N'Notifications.BodyRequired|The message text is required.', 1;

    BEGIN TRAN;

    DECLARE @Channel TINYINT, @CurrentRowVer BINARY (8);
    SELECT @Channel = [Channel], @CurrentRowVer = [RowVer]
    FROM [notifications].[NotificationTemplates] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @Id;

    IF @Channel IS NULL
        THROW 63404, N'Notifications.TemplateNotFound|Template not found.', 1;
    IF @CurrentRowVer <> @RowVer
        THROW 63409, N'Notifications.Concurrency|Someone else changed this template. Reload and try again.', 1;
    IF @Channel NOT IN (1, 4) AND NULLIF(LTRIM(RTRIM(@Subject)), N'') IS NULL
        THROW 63400, N'Notifications.SubjectRequired|Email and in-app messages need a subject / title.', 1;
    IF @Channel = 1 AND LEN(@Body) > 1000
        THROW 63400, N'Notifications.SmsTooLong|An SMS template can be at most 1000 characters.', 1;
    IF @Channel = 4 AND LEN(@Body) > 1000
        THROW 63400, N'Notifications.WhatsAppTooLong|A WhatsApp preview can be at most 1000 characters.', 1;

    UPDATE [notifications].[NotificationTemplates]
    SET [Subject] = NULLIF(LTRIM(RTRIM(@Subject)), N''),
        [Body] = @Body,
        [DltTemplateId] = NULLIF(LTRIM(RTRIM(@DltTemplateId)), ''),
        [IsActive] = @IsActive,
        [UpdatedAt] = SYSUTCDATETIME(),
        [UpdatedBy] = @UserId
    WHERE [Id] = @Id;

    COMMIT;

    SELECT [Id], [Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId],
           [IsActive], [CreatedAt], [UpdatedAt], [RowVer]
    FROM [notifications].[NotificationTemplates]
    WHERE [Id] = @Id;
END
GO

PRINT N'--- Seed ---';
GO

-- Seed/notifications.Templates_WhatsApp.sql
-- Seed (WhatsApp notifications): one WhatsApp (Channel 4) template for every code that has an SMS template, copied
-- from the SMS row (same audience, category and essential flag). Admin alerts (admin.*) get none.
-- The body is only a readable preview for the admin screen and the WhatsApp log: what is actually sent is the Meta
-- template named in appsettings WhatsApp:Meta:NotificationTemplates:<code> with its ordered bodyParameters. A code
-- without that mapping is skipped, so these rows are harmless until the Meta templates are approved and configured.
-- Insert-only: a template an admin has already edited is never overwritten when the script runs again.
MERGE [notifications].[NotificationTemplates] AS t
USING (
    SELECT s.[Code], CAST(4 AS TINYINT) AS [Channel], s.[Audience], s.[Category], s.[IsTransactional],
           LEFT(REPLACE(s.[Name], N'(SMS)', N'(WhatsApp)'), 150) AS [Name],
           CASE WHEN s.[Body] LIKE N'VIENTO: %' THEN STUFF(s.[Body], 1, 8, N'') ELSE s.[Body] END AS [Body]
    FROM [notifications].[NotificationTemplates] s
    WHERE s.[Channel] = 1 AND s.[Code] NOT LIKE 'admin.%'
) AS src
ON t.[Code] = src.[Code] AND t.[Channel] = src.[Channel]
WHEN NOT MATCHED BY TARGET THEN
    INSERT ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body])
    VALUES (src.[Code], src.[Channel], src.[Audience], src.[Category], src.[IsTransactional], src.[Name], NULL, src.[Body]);
GO

DECLARE @WaTemplates INT = (SELECT COUNT(*) FROM [notifications].[NotificationTemplates] WHERE [Channel] = 4);
PRINT N'WhatsApp templates: ' + CAST(@WaTemplates AS NVARCHAR (10));
PRINT N'WhatsApp notifications deploy finished.';
GO
