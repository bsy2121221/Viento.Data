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
