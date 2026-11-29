-- Saves the Store profile step (6): store name, public link (slug), description, support contacts and the
-- categories the seller wants to sell in (@CategorySlugs = comma-separated slugs, 1 to 10).
-- Phase 3: each slug must be an active top-level category in catalog.Categories (read only, to resolve CategoryId).
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerStore_Save]
    @SellerId      BIGINT,
    @StoreName     NVARCHAR (100),
    @Slug          VARCHAR (120),
    @Description   NVARCHAR (2000) = NULL,
    @SupportEmail  NVARCHAR (256)  = NULL,
    @SupportPhone  VARCHAR (16)    = NULL,
    @CategorySlugs VARCHAR (2000),
    @UpdatedBy     BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Categories TABLE ([Slug] VARCHAR (120) PRIMARY KEY);

    SET @StoreName = LTRIM(RTRIM(@StoreName));
    SET @Slug = LOWER(LTRIM(RTRIM(@Slug)));

    IF LEN(@StoreName) < 3
        THROW 54400, N'Sellers.StoreNameRequired|Enter a store name of at least 3 characters.', 1;

    IF LEN(@Slug) < 3 OR @Slug LIKE '%[^a-z0-9-]%' OR @Slug LIKE '-%' OR @Slug LIKE '%-'
        THROW 54400, N'Sellers.InvalidSlug|The store link can use lower-case letters, numbers and hyphens (3 to 120 characters).', 1;

    INSERT INTO @Categories ([Slug])
    SELECT DISTINCT LOWER(LTRIM(RTRIM([value])))
    FROM STRING_SPLIT(@CategorySlugs, ',')
    WHERE LTRIM(RTRIM([value])) <> '';

    IF NOT EXISTS (SELECT 1 FROM @Categories)
        THROW 54400, N'Sellers.CategoriesRequired|Choose at least one category you want to sell in.', 1;

    IF (SELECT COUNT(*) FROM @Categories) > 10
        THROW 54400, N'Sellers.TooManyCategories|Choose up to 10 categories.', 1;

    IF EXISTS (SELECT 1 FROM @Categories x
               WHERE NOT EXISTS (SELECT 1 FROM [catalog].[Categories] c WHERE c.[Slug] = x.[Slug] AND c.[ParentId] IS NULL AND c.[IsActive] = 1))
        THROW 54400, N'Sellers.InvalidCategory|One of the selected categories is not available.', 1;

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    IF EXISTS (SELECT 1 FROM [sellers].[Sellers] WHERE [Slug] = @Slug AND [Id] <> @SellerId)
        THROW 54409, N'Sellers.SlugTaken|This store link is already taken. Try a different one.', 1;

    IF EXISTS (SELECT 1 FROM [sellers].[Sellers] WHERE [StoreName] = @StoreName AND [Id] <> @SellerId)
        THROW 54409, N'Sellers.StoreNameTaken|Another seller already uses this store name. Please choose another.', 1;

    UPDATE [sellers].[Sellers]
    SET [StoreName]    = @StoreName,
        [Slug]         = @Slug,
        [Description]  = NULLIF(LTRIM(RTRIM(@Description)), N''),
        [SupportEmail] = NULLIF(LTRIM(RTRIM(@SupportEmail)), N''),
        [SupportPhone] = NULLIF(@SupportPhone, ''),
        [UpdatedAt]    = @Now,
        [UpdatedBy]    = @UpdatedBy
    WHERE [Id] = @SellerId;

    DELETE FROM [sellers].[SellerCategories] WHERE [SellerId] = @SellerId;

    INSERT INTO [sellers].[SellerCategories] ([SellerId], [CategorySlug], [CategoryId], [CreatedAt])
    SELECT @SellerId, x.[Slug], c.[Id], @Now
    FROM @Categories x
    JOIN [catalog].[Categories] c ON c.[Slug] = x.[Slug];

    EXEC [sellers].[usp_SellerStep_Mark] @SellerId = @SellerId, @Step = 6;

    COMMIT;
END
GO
