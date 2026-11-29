-- Creates (@Id NULL) or updates a category. Returns the category id.
-- Rules: at most 3 levels; a category cannot be moved under itself or one of its sub-categories; a category that
-- already has products cannot get sub-categories (products are listed in leaf categories only).
CREATE OR ALTER PROCEDURE [catalog].[usp_Category_Save]
    @Id                INT            = NULL,
    @ParentId          INT            = NULL,
    @Name              NVARCHAR (100),
    @Slug              VARCHAR (120),
    @Description       NVARCHAR (500) = NULL,
    @IconKey           VARCHAR (30)   = NULL,
    @ImageUrl          NVARCHAR (500) = NULL,
    @Colour            CHAR (7)       = NULL,
    @SortOrder         INT            = 0,
    @IsActive          BIT            = 1,
    @CommissionPercent DECIMAL (5, 2) = NULL,
    @DefaultHsnCode    VARCHAR (8)    = NULL,
    @DefaultGstRate    DECIMAL (5, 2) = NULL,
    @RowVer            BINARY (8)     = NULL,
    @UserId            BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Depth TINYINT = 0, @ParentDepth TINYINT, @SubtreeHeight INT = 0;

    SET @Name = LTRIM(RTRIM(@Name));
    SET @Slug = LOWER(LTRIM(RTRIM(@Slug)));

    IF LEN(@Name) < 2
        THROW 53400, N'Catalog.CategoryNameRequired|Enter a category name of at least 2 characters.', 1;
    IF LEN(@Slug) < 2 OR @Slug LIKE '%[^a-z0-9-]%' OR @Slug LIKE '-%' OR @Slug LIKE '%-'
        THROW 53400, N'Catalog.InvalidSlug|The link can use lower-case letters, numbers and hyphens.', 1;

    BEGIN TRAN;

    IF @Id IS NOT NULL
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM [catalog].[Categories] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id)
            THROW 53404, N'Catalog.CategoryNotFound|Category not found.', 1;
        IF @RowVer IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [Id] = @Id AND [RowVer] = @RowVer)
            THROW 53409, N'Catalog.CategoryChanged|Someone else changed this category. Reload and try again.', 1;
    END

    IF @ParentId IS NOT NULL
    BEGIN
        SELECT @ParentDepth = [Depth] FROM [catalog].[Categories] WHERE [Id] = @ParentId;
        IF @ParentDepth IS NULL
            THROW 53404, N'Catalog.ParentNotFound|The parent category was not found.', 1;
        SET @Depth = @ParentDepth + 1;

        IF @Id IS NOT NULL
        BEGIN
            -- The new parent must not be the category itself or one of its sub-categories.
            WITH [Up] AS
            (
                SELECT [Id], [ParentId] FROM [catalog].[Categories] WHERE [Id] = @ParentId
                UNION ALL
                SELECT c.[Id], c.[ParentId] FROM [catalog].[Categories] c JOIN [Up] u ON c.[Id] = u.[ParentId]
            )
            SELECT @SubtreeHeight = @SubtreeHeight FROM [Up] WHERE [Id] = @Id;
            IF @@ROWCOUNT > 0
                THROW 53400, N'Catalog.InvalidParent|A category cannot be moved under itself or one of its sub-categories.', 1;
        END

        IF EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [CategoryId] = @ParentId AND [IsDeleted] = 0)
            THROW 53409, N'Catalog.ParentHasProducts|The parent category already has products. Products are listed in the lowest level only, so it cannot get sub-categories.', 1;
    END

    -- Height of the category's own subtree (0 = no sub-categories), so a move cannot push children below level 3.
    IF @Id IS NOT NULL
    BEGIN
        WITH [Down] AS
        (
            SELECT [Id], 0 AS [Level] FROM [catalog].[Categories] WHERE [Id] = @Id
            UNION ALL
            SELECT c.[Id], d.[Level] + 1 FROM [catalog].[Categories] c JOIN [Down] d ON c.[ParentId] = d.[Id]
        )
        SELECT @SubtreeHeight = MAX([Level]) FROM [Down];
    END

    IF @Depth + @SubtreeHeight > 2
        THROW 53400, N'Catalog.TooDeep|Categories can be at most 3 levels deep.', 1;

    IF EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [Slug] = @Slug AND (@Id IS NULL OR [Id] <> @Id))
        THROW 53409, N'Catalog.CategorySlugTaken|Another category already uses this link.', 1;

    IF EXISTS (SELECT 1 FROM [catalog].[Categories]
               WHERE [Name] = @Name AND ISNULL([ParentId], 0) = ISNULL(@ParentId, 0) AND (@Id IS NULL OR [Id] <> @Id))
        THROW 53409, N'Catalog.CategoryNameTaken|A category with this name already exists at this level.', 1;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [catalog].[Categories]
            ([ParentId], [Name], [Slug], [Description], [IconKey], [ImageUrl], [Colour], [Depth], [SortOrder], [IsActive],
             [CommissionPercent], [DefaultHsnCode], [DefaultGstRate], [CreatedAt], [CreatedBy])
        VALUES
            (@ParentId, @Name, @Slug, NULLIF(LTRIM(RTRIM(@Description)), N''), NULLIF(@IconKey, ''), NULLIF(@ImageUrl, N''),
             NULLIF(@Colour, ''), @Depth, @SortOrder, @IsActive, @CommissionPercent, NULLIF(@DefaultHsnCode, ''), @DefaultGstRate, @Now, @UserId);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        DECLARE @OldDepth TINYINT = (SELECT [Depth] FROM [catalog].[Categories] WHERE [Id] = @Id);

        UPDATE [catalog].[Categories]
        SET [ParentId] = @ParentId, [Name] = @Name, [Slug] = @Slug,
            [Description] = NULLIF(LTRIM(RTRIM(@Description)), N''), [IconKey] = NULLIF(@IconKey, ''),
            [ImageUrl] = NULLIF(@ImageUrl, N''), [Colour] = NULLIF(@Colour, ''), [Depth] = @Depth, [SortOrder] = @SortOrder,
            [IsActive] = @IsActive, [CommissionPercent] = @CommissionPercent, [DefaultHsnCode] = NULLIF(@DefaultHsnCode, ''),
            [DefaultGstRate] = @DefaultGstRate, [UpdatedAt] = @Now, [UpdatedBy] = @UserId
        WHERE [Id] = @Id;

        -- Moving a category shifts the depth of its whole subtree.
        IF @OldDepth <> @Depth
        BEGIN
            WITH [Down] AS
            (
                SELECT [Id] FROM [catalog].[Categories] WHERE [ParentId] = @Id
                UNION ALL
                SELECT c.[Id] FROM [catalog].[Categories] c JOIN [Down] d ON c.[ParentId] = d.[Id]
            )
            UPDATE c SET [Depth] = c.[Depth] + (@Depth - @OldDepth), [UpdatedAt] = @Now, [UpdatedBy] = @UserId
            FROM [catalog].[Categories] c JOIN [Down] d ON d.[Id] = c.[Id];
        END
    END

    COMMIT;

    SELECT @Id AS [Id];
END
GO
