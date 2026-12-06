-- Creates (@Id NULL) or updates a home section and replaces its items with @Items. Returns the section id.
-- A new section without @SortOrder goes to the end of the page. Updates check @RowVer when it is given.
CREATE OR ALTER PROCEDURE [content].[usp_HomeSection_Save]
    @Id         INT             = NULL,
    @Page       VARCHAR (30)    = 'home',
    @Type       VARCHAR (30),
    @Name       NVARCHAR (100),
    @Eyebrow    NVARCHAR (80)   = NULL,
    @Title      NVARCHAR (200)  = NULL,
    @Subtitle   NVARCHAR (400)  = NULL,
    @Body       NVARCHAR (MAX)  = NULL,
    @LinkUrl    NVARCHAR (500)  = NULL,
    @LinkText   NVARCHAR (60)   = NULL,
    @Placement  VARCHAR (40)    = NULL,
    @SourceRule NVARCHAR (1000) = NULL,
    @SortOrder  INT             = NULL,
    @IsActive   BIT             = 1,
    @StartsAt   DATETIME2 (3)   = NULL,
    @EndsAt     DATETIME2 (3)   = NULL,
    @Items      [content].[HomeSectionItemTvp] READONLY,
    @RowVer     BINARY (8)      = NULL,
    @UserId     BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @EndsAt IS NOT NULL AND @StartsAt IS NOT NULL AND @EndsAt <= @StartsAt
        THROW 64400, N'Content.InvalidSchedule|The end date must be after the start date.', 1;
    IF @SourceRule IS NOT NULL AND ISJSON(@SourceRule) <> 1
        THROW 64400, N'Content.InvalidSourceRule|The product rule must be valid JSON.', 1;

    BEGIN TRAN;

    IF @Id IS NULL
    BEGIN
        IF @SortOrder IS NULL
            SELECT @SortOrder = ISNULL(MAX([SortOrder]), 0) + 10 FROM [content].[HomeSections] WITH (UPDLOCK, HOLDLOCK) WHERE [Page] = @Page;

        INSERT INTO [content].[HomeSections]
            ([Page], [Type], [Name], [Eyebrow], [Title], [Subtitle], [Body], [LinkUrl], [LinkText], [Placement], [SourceRule],
             [SortOrder], [IsActive], [StartsAt], [EndsAt], [CreatedAt], [CreatedBy])
        VALUES
            (@Page, @Type, @Name, @Eyebrow, @Title, @Subtitle, @Body, @LinkUrl, @LinkText, @Placement, @SourceRule,
             @SortOrder, @IsActive, @StartsAt, @EndsAt, @Now, @UserId);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        DECLARE @CurrentRowVer BINARY (8), @CurrentSort INT;
        SELECT @CurrentRowVer = [RowVer], @CurrentSort = [SortOrder]
        FROM [content].[HomeSections] WITH (UPDLOCK, HOLDLOCK)
        WHERE [Id] = @Id;

        IF @CurrentRowVer IS NULL
            THROW 64404, N'Content.SectionNotFound|Home section not found.', 1;
        IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
            THROW 64409, N'Content.Concurrency|This section was changed by someone else. Reload and try again.', 1;

        UPDATE [content].[HomeSections]
        SET [Type] = @Type, [Name] = @Name, [Eyebrow] = @Eyebrow, [Title] = @Title, [Subtitle] = @Subtitle, [Body] = @Body,
            [LinkUrl] = @LinkUrl, [LinkText] = @LinkText, [Placement] = @Placement, [SourceRule] = @SourceRule,
            [SortOrder] = ISNULL(@SortOrder, @CurrentSort), [IsActive] = @IsActive, [StartsAt] = @StartsAt, [EndsAt] = @EndsAt,
            [UpdatedAt] = @Now, [UpdatedBy] = @UserId
        WHERE [Id] = @Id;

        DELETE FROM [content].[HomeSectionItems] WHERE [SectionId] = @Id;
    END

    INSERT INTO [content].[HomeSectionItems]
        ([SectionId], [ItemType], [Title], [Subtitle], [Body], [ImageUrl], [ImageAlt], [LinkUrl], [CtaText], [IconKey], [Colour],
         [Variant], [SortOrder], [IsActive], [CreatedAt])
    SELECT @Id, i.[ItemType], i.[Title], i.[Subtitle], i.[Body], i.[ImageUrl], i.[ImageAlt], i.[LinkUrl], i.[CtaText], i.[IconKey],
           i.[Colour], i.[Variant], i.[SortOrder], i.[IsActive], @Now
    FROM @Items i;

    COMMIT;

    SELECT @Id AS [Id];
END
GO
