-- Creates (@Id NULL) or updates a banner. Returns the banner id. Updates check @RowVer when it is given.
CREATE OR ALTER PROCEDURE [content].[usp_Banner_Save]
    @Id               INT            = NULL,
    @Placement        VARCHAR (40),
    @Name             NVARCHAR (100),
    @Eyebrow          NVARCHAR (80)  = NULL,
    @Title            NVARCHAR (150),
    @AltTitle         NVARCHAR (150) = NULL,
    @Subtitle         NVARCHAR (400) = NULL,
    @ImageUrl         NVARCHAR (500) = NULL,
    @MobileImageUrl   NVARCHAR (500) = NULL,
    @ImageAlt         NVARCHAR (200) = NULL,
    @LinkUrl          NVARCHAR (500) = NULL,
    @CtaText          NVARCHAR (60)  = NULL,
    @SecondaryLinkUrl NVARCHAR (500) = NULL,
    @SecondaryCtaText NVARCHAR (60)  = NULL,
    @Theme            VARCHAR (20)   = 'dark',
    @AccentColour     CHAR (7)       = NULL,
    @PriceSource      VARCHAR (160)  = NULL,
    @SortOrder        INT            = 0,
    @StartsAt         DATETIME2 (3)  = NULL,
    @EndsAt           DATETIME2 (3)  = NULL,
    @IsActive         BIT            = 1,
    @RowVer           BINARY (8)     = NULL,
    @UserId           BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @EndsAt IS NOT NULL AND @StartsAt IS NOT NULL AND @EndsAt <= @StartsAt
        THROW 64400, N'Content.InvalidSchedule|The end date must be after the start date.', 1;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [content].[Banners]
            ([Placement], [Name], [Eyebrow], [Title], [AltTitle], [Subtitle], [ImageUrl], [MobileImageUrl], [ImageAlt], [LinkUrl],
             [CtaText], [SecondaryLinkUrl], [SecondaryCtaText], [Theme], [AccentColour], [PriceSource], [SortOrder], [StartsAt],
             [EndsAt], [IsActive], [CreatedAt], [CreatedBy])
        VALUES
            (@Placement, @Name, @Eyebrow, @Title, @AltTitle, @Subtitle, @ImageUrl, @MobileImageUrl, @ImageAlt, @LinkUrl,
             @CtaText, @SecondaryLinkUrl, @SecondaryCtaText, @Theme, @AccentColour, @PriceSource, @SortOrder, @StartsAt,
             @EndsAt, @IsActive, @Now, @UserId);
        SELECT CAST(SCOPE_IDENTITY() AS INT) AS [Id];
        RETURN;
    END

    BEGIN TRAN;

    DECLARE @CurrentRowVer BINARY (8);
    SELECT @CurrentRowVer = [RowVer] FROM [content].[Banners] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id;

    IF @CurrentRowVer IS NULL
        THROW 64404, N'Content.BannerNotFound|Banner not found.', 1;
    IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
        THROW 64409, N'Content.Concurrency|This banner was changed by someone else. Reload and try again.', 1;

    UPDATE [content].[Banners]
    SET [Placement] = @Placement, [Name] = @Name, [Eyebrow] = @Eyebrow, [Title] = @Title, [AltTitle] = @AltTitle,
        [Subtitle] = @Subtitle, [ImageUrl] = @ImageUrl, [MobileImageUrl] = @MobileImageUrl, [ImageAlt] = @ImageAlt,
        [LinkUrl] = @LinkUrl, [CtaText] = @CtaText, [SecondaryLinkUrl] = @SecondaryLinkUrl, [SecondaryCtaText] = @SecondaryCtaText,
        [Theme] = @Theme, [AccentColour] = @AccentColour, [PriceSource] = @PriceSource, [SortOrder] = @SortOrder,
        [StartsAt] = @StartsAt, [EndsAt] = @EndsAt, [IsActive] = @IsActive, [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    WHERE [Id] = @Id;

    COMMIT;

    SELECT @Id AS [Id];
END
GO
