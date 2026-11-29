-- Creates (@Id NULL) or updates a brand. Returns the brand id.
CREATE OR ALTER PROCEDURE [catalog].[usp_Brand_Save]
    @Id       INT            = NULL,
    @Name     NVARCHAR (100),
    @Slug     VARCHAR (120),
    @LogoUrl  NVARCHAR (500) = NULL,
    @IsActive BIT            = 1,
    @RowVer   BINARY (8)     = NULL,
    @UserId   BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @Name = LTRIM(RTRIM(@Name));
    SET @Slug = LOWER(LTRIM(RTRIM(@Slug)));

    IF LEN(@Name) < 2
        THROW 53400, N'Catalog.BrandNameRequired|Enter a brand name of at least 2 characters.', 1;
    IF LEN(@Slug) < 2 OR @Slug LIKE '%[^a-z0-9-]%'
        THROW 53400, N'Catalog.InvalidSlug|The link can use lower-case letters, numbers and hyphens.', 1;

    BEGIN TRAN;

    IF @Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Brands] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id)
        THROW 53404, N'Catalog.BrandNotFound|Brand not found.', 1;
    IF @Id IS NOT NULL AND @RowVer IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Brands] WHERE [Id] = @Id AND [RowVer] = @RowVer)
        THROW 53409, N'Catalog.BrandChanged|Someone else changed this brand. Reload and try again.', 1;
    IF EXISTS (SELECT 1 FROM [catalog].[Brands] WHERE ([Name] = @Name OR [Slug] = @Slug) AND (@Id IS NULL OR [Id] <> @Id))
        THROW 53409, N'Catalog.BrandTaken|A brand with this name already exists.', 1;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [catalog].[Brands] ([Name], [Slug], [LogoUrl], [IsActive], [CreatedBy])
        VALUES (@Name, @Slug, NULLIF(@LogoUrl, N''), @IsActive, @UserId);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE [catalog].[Brands]
        SET [Name] = @Name, [Slug] = @Slug, [LogoUrl] = NULLIF(@LogoUrl, N''), [IsActive] = @IsActive,
            [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId
        WHERE [Id] = @Id;

    COMMIT;

    SELECT @Id AS [Id];
END
GO
