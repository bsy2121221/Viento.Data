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
