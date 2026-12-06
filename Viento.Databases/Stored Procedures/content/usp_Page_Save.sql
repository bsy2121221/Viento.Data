-- Creates (@Id NULL) or updates a CMS page. Returns the page id. The slug of a system page cannot change.
-- PublishedAt is set the first time a page is published. Updates check @RowVer when it is given.
CREATE OR ALTER PROCEDURE [content].[usp_Page_Save]
    @Id              INT            = NULL,
    @Slug            VARCHAR (80),
    @Title           NVARCHAR (150),
    @MetaDescription NVARCHAR (300) = NULL,
    @Body            NVARCHAR (MAX),
    @PageGroup       VARCHAR (20)   = 'info',
    @SortOrder       INT            = 0,
    @IsPublished     BIT            = 0,
    @RowVer          BINARY (8)     = NULL,
    @UserId          BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    IF EXISTS (SELECT 1 FROM [content].[CmsPages] WITH (UPDLOCK, HOLDLOCK) WHERE [Slug] = @Slug AND (@Id IS NULL OR [Id] <> @Id))
        THROW 64409, N'Content.DuplicateSlug|Another page already uses this address.', 1;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [content].[CmsPages]
            ([Slug], [Title], [MetaDescription], [Body], [PageGroup], [SortOrder], [IsPublished], [PublishedAt], [CreatedAt], [CreatedBy])
        VALUES
            (@Slug, @Title, @MetaDescription, @Body, @PageGroup, @SortOrder, @IsPublished,
             CASE WHEN @IsPublished = 1 THEN @Now END, @Now, @UserId);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        DECLARE @CurrentRowVer BINARY (8), @CurrentSlug VARCHAR (80), @IsSystem BIT;
        SELECT @CurrentRowVer = [RowVer], @CurrentSlug = [Slug], @IsSystem = [IsSystem]
        FROM [content].[CmsPages] WITH (UPDLOCK, HOLDLOCK)
        WHERE [Id] = @Id;

        IF @CurrentRowVer IS NULL
            THROW 64404, N'Content.PageNotFound|Page not found.', 1;
        IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
            THROW 64409, N'Content.Concurrency|This page was changed by someone else. Reload and try again.', 1;
        IF @IsSystem = 1 AND @Slug <> @CurrentSlug
            THROW 64409, N'Content.SystemPageSlug|The address of this page is linked from the site and cannot change.', 1;

        UPDATE [content].[CmsPages]
        SET [Slug] = @Slug, [Title] = @Title, [MetaDescription] = @MetaDescription, [Body] = @Body, [PageGroup] = @PageGroup,
            [SortOrder] = @SortOrder, [IsPublished] = @IsPublished,
            [PublishedAt] = CASE WHEN @IsPublished = 1 THEN ISNULL([PublishedAt], @Now) ELSE [PublishedAt] END,
            [UpdatedAt] = @Now, [UpdatedBy] = @UserId
        WHERE [Id] = @Id;
    END

    COMMIT;

    SELECT @Id AS [Id];
END
GO
