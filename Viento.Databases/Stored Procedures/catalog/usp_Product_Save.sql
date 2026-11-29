-- Creates (@ProductId NULL) or updates a seller's product with all its variants, specs, highlights and attribute
-- values in one transaction. Images are managed separately (usp_ProductImage_*); stock by inventory procedures.
--
-- Status after saving:  Draft -> Draft, Pending -> Pending, Rejected -> Draft, Disabled -> Disabled,
--                       Live -> Pending (or stays Live when @AutoApprove = 1, e.g. the official store),
--                       Paused -> Draft (or stays Paused when @AutoApprove = 1).
-- The link (slug) can change only until the product has been approved once.
-- Variant ids are stable: rows with an Id are updated, rows without one are added, missing ones are soft-deleted.
-- Result sets: (1) Id, ProductCode, Slug, Status, (2) RowKey -> VariantId for every saved variant.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_Save]
    @SellerId          BIGINT,
    @ProductId         BIGINT          = NULL,
    @RowVer            BINARY (8)      = NULL,
    @CategoryId        INT,
    @BrandId           INT             = NULL,
    @Name              NVARCHAR (200),
    @Slug              VARCHAR (160),
    @ShortDescription  NVARCHAR (300)  = NULL,
    @Description       NVARCHAR (4000) = NULL,
    @HsnCode           VARCHAR (8)     = NULL,
    @GstRate           DECIMAL (5, 2),
    @ReturnPolicyDays  TINYINT         = 7,
    @IsCodAllowed      BIT             = 1,
    @ImageNote         NVARCHAR (200)  = NULL,
    @Variants          [catalog].[VariantTvp] READONLY,
    @VariantValues     [catalog].[VariantValueTvp] READONLY,
    @Specs             [catalog].[TextPairTvp] READONLY,
    @Highlights        [catalog].[TextPairTvp] READONLY,
    @AttributeValueIds [catalog].[IdListTvp] READONLY,
    @AutoApprove       BIT             = 0,
    @UserId            BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @OldStatus TINYINT, @NewStatus TINYINT, @ApprovedAt DATETIME2 (3), @Code CHAR (10), @FinalSlug VARCHAR (160);
    DECLARE @VariantCount INT = (SELECT COUNT(*) FROM @Variants);

    SET @Name = LTRIM(RTRIM(@Name));
    SET @Slug = LOWER(LTRIM(RTRIM(@Slug)));
    SET @HsnCode = NULLIF(LTRIM(RTRIM(@HsnCode)), '');

    -- ---- Header checks ----
    IF LEN(@Name) < 3
        THROW 53400, N'Catalog.ProductNameRequired|Enter a product name of at least 3 characters.', 1;
    IF LEN(@Slug) < 3 OR @Slug LIKE '%[^a-z0-9-]%'
        THROW 53400, N'Catalog.InvalidSlug|The product link can use lower-case letters, numbers and hyphens.', 1;
    IF @HsnCode IS NOT NULL AND (LEN(@HsnCode) NOT IN (4, 6, 8) OR @HsnCode LIKE '%[^0-9]%')
        THROW 53400, N'Catalog.InvalidHsn|The HSN code must be 4, 6 or 8 digits.', 1;
    IF @GstRate NOT IN (0, 0.25, 1.5, 3, 5, 12, 18, 28, 40)
        THROW 53400, N'Catalog.InvalidGstRate|Choose a valid GST rate.', 1;
    IF @ReturnPolicyDays > 30
        THROW 53400, N'Catalog.InvalidReturnDays|The return window can be at most 30 days.', 1;

    IF NOT EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [Id] = @CategoryId AND [IsActive] = 1)
        THROW 53400, N'Catalog.CategoryNotFound|Choose an active category.', 1;
    IF EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [ParentId] = @CategoryId)
        THROW 53400, N'Catalog.CategoryNotLeaf|Choose the most specific sub-category for this product.', 1;
    IF @BrandId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Brands] WHERE [Id] = @BrandId AND [IsActive] = 1)
        THROW 53400, N'Catalog.BrandNotFound|Choose an active brand, or leave the brand empty.', 1;

    -- ---- Variant checks ----
    IF @VariantCount = 0
        THROW 53400, N'Catalog.VariantRequired|Add at least one variant with a price.', 1;
    IF @VariantCount > 100
        THROW 53400, N'Catalog.TooManyVariants|A product can have at most 100 variants.', 1;
    IF NOT EXISTS (SELECT 1 FROM @Variants WHERE [IsActive] = 1)
        THROW 53400, N'Catalog.ActiveVariantRequired|At least one variant must be active.', 1;
    IF EXISTS (SELECT 1 FROM @Variants WHERE LEN(LTRIM(RTRIM([Sku]))) < 2 OR [Sku] LIKE '%[^A-Za-z0-9._/-]%')
        THROW 53400, N'Catalog.InvalidSku|SKUs can use letters, numbers and . _ / - (2 to 40 characters).', 1;
    IF EXISTS (SELECT UPPER([Sku]) FROM @Variants GROUP BY UPPER([Sku]) HAVING COUNT(*) > 1)
        THROW 53400, N'Catalog.DuplicateSku|Each variant needs its own SKU.', 1;
    IF EXISTS (SELECT 1 FROM @Variants WHERE [SellingPrice] <= 0 OR [Mrp] < [SellingPrice] OR [SellingPrice] > 10000000)
        THROW 53400, N'Catalog.InvalidPrice|The selling price must be more than 0 and not above the MRP.', 1;
    IF EXISTS (SELECT 1 FROM @Variants WHERE [WeightGrams] < 1 OR [WeightGrams] > 100000)
        THROW 53400, N'Catalog.InvalidWeight|Enter the packed weight in grams (1 to 100000).', 1;
    IF EXISTS (SELECT 1 FROM @Variants WHERE [LengthCm] <= 0 OR [BreadthCm] <= 0 OR [HeightCm] <= 0)
        THROW 53400, N'Catalog.InvalidDimensions|Package dimensions must be more than 0 cm.', 1;
    IF EXISTS (SELECT 1 FROM @VariantValues vv WHERE NOT EXISTS (SELECT 1 FROM @Variants v WHERE v.[RowKey] = vv.[RowKey]))
        THROW 53400, N'Catalog.InvalidVariantValue|A variant option does not belong to any variant.', 1;

    -- Effective attributes of the category (own + inherited).
    DECLARE @Effective TABLE ([AttributeId] INT PRIMARY KEY, [IsRequired] BIT, [IsVariantAxis] BIT, [SortOrder] INT);
    WITH [Up] AS
    (
        SELECT [Id], [ParentId], 0 AS [Distance] FROM [catalog].[Categories] WHERE [Id] = @CategoryId
        UNION ALL
        SELECT c.[Id], c.[ParentId], u.[Distance] + 1 FROM [catalog].[Categories] c JOIN [Up] u ON c.[Id] = u.[ParentId]
    ),
    [Ranked] AS
    (
        SELECT ca.[AttributeId], ca.[IsRequired], ca.[SortOrder], ROW_NUMBER() OVER (PARTITION BY ca.[AttributeId] ORDER BY u.[Distance]) AS [Rn]
        FROM [Up] u JOIN [catalog].[CategoryAttributes] ca ON ca.[CategoryId] = u.[Id]
    )
    INSERT INTO @Effective ([AttributeId], [IsRequired], [IsVariantAxis], [SortOrder])
    SELECT r.[AttributeId], r.[IsRequired], a.[IsVariantAxis], r.[SortOrder]
    FROM [Ranked] r JOIN [catalog].[Attributes] a ON a.[Id] = r.[AttributeId]
    WHERE r.[Rn] = 1 AND a.[IsActive] = 1;

    -- Variant options: each value must exist, belong to a variant attribute of this category, one per attribute.
    DECLARE @VV TABLE ([RowKey] INT, [AttributeId] INT, [AttributeValueId] INT, [Value] NVARCHAR (60), [SortOrder] INT,
                       PRIMARY KEY ([RowKey], [AttributeId]));
    IF EXISTS (SELECT 1 FROM @VariantValues vv
               LEFT JOIN [catalog].[AttributeValues] av ON av.[Id] = vv.[AttributeValueId]
               LEFT JOIN @Effective e ON e.[AttributeId] = av.[AttributeId] AND e.[IsVariantAxis] = 1
               WHERE av.[Id] IS NULL OR e.[AttributeId] IS NULL)
        THROW 53400, N'Catalog.InvalidVariantValue|A variant option is not available for this category.', 1;
    IF EXISTS (SELECT 1 FROM @VariantValues vv JOIN [catalog].[AttributeValues] av ON av.[Id] = vv.[AttributeValueId]
               GROUP BY vv.[RowKey], av.[AttributeId] HAVING COUNT(*) > 1)
        THROW 53400, N'Catalog.DuplicateVariantAttribute|A variant can have only one value per option (e.g. one colour).', 1;

    INSERT INTO @VV ([RowKey], [AttributeId], [AttributeValueId], [Value], [SortOrder])
    SELECT vv.[RowKey], av.[AttributeId], av.[Id], av.[Value], e.[SortOrder] * 1000 + ISNULL(a.[SortOrder], 0)
    FROM @VariantValues vv
    JOIN [catalog].[AttributeValues] av ON av.[Id] = vv.[AttributeValueId]
    JOIN [catalog].[Attributes] a ON a.[Id] = av.[AttributeId]
    JOIN @Effective e ON e.[AttributeId] = av.[AttributeId];

    -- Every variant uses the same set of options, and no two variants have the same combination.
    IF EXISTS (
        SELECT 1 FROM @Variants v
        WHERE (SELECT COUNT(*) FROM @VV x WHERE x.[RowKey] = v.[RowKey]) <> (SELECT COUNT(DISTINCT [AttributeId]) FROM @VV)
           OR EXISTS (SELECT 1 FROM (SELECT DISTINCT [AttributeId] FROM @VV) d
                      WHERE NOT EXISTS (SELECT 1 FROM @VV x WHERE x.[RowKey] = v.[RowKey] AND x.[AttributeId] = d.[AttributeId])))
        THROW 53400, N'Catalog.InconsistentVariants|Every variant must have a value for the same options (for example colour and size).', 1;
    IF @VariantCount > 1 AND NOT EXISTS (SELECT 1 FROM @VV)
        THROW 53400, N'Catalog.VariantOptionsRequired|With more than one variant, pick the options (colour, size ...) that tell them apart.', 1;
    IF EXISTS (
        SELECT k FROM (
            SELECT v.[RowKey], STRING_AGG(CAST(x.[AttributeValueId] AS VARCHAR (MAX)), ',') WITHIN GROUP (ORDER BY x.[AttributeId]) AS k
            FROM @Variants v JOIN @VV x ON x.[RowKey] = v.[RowKey]
            GROUP BY v.[RowKey]) c
        GROUP BY k HAVING COUNT(*) > 1)
        THROW 53400, N'Catalog.DuplicateVariant|Two variants have the same options.', 1;
    IF EXISTS (SELECT 1 FROM @Effective e WHERE e.[IsVariantAxis] = 1 AND e.[IsRequired] = 1
               AND NOT EXISTS (SELECT 1 FROM @VV x WHERE x.[AttributeId] = e.[AttributeId]))
        THROW 53400, N'Catalog.RequiredVariantOption|This category requires a variant option that is missing (for example size).', 1;

    -- Product-level attribute values: must be a non-variant attribute of the category.
    IF EXISTS (SELECT 1 FROM @AttributeValueIds i
               LEFT JOIN [catalog].[AttributeValues] av ON av.[Id] = i.[Id]
               LEFT JOIN @Effective e ON e.[AttributeId] = av.[AttributeId] AND e.[IsVariantAxis] = 0
               WHERE av.[Id] IS NULL OR e.[AttributeId] IS NULL)
        THROW 53400, N'Catalog.InvalidAttributeValue|One of the product details is not available for this category.', 1;

    -- ---- Specs and highlights ----
    IF (SELECT COUNT(*) FROM @Specs) > 40
        THROW 53400, N'Catalog.TooManySpecs|Add at most 40 specifications.', 1;
    IF EXISTS (SELECT 1 FROM @Specs WHERE LEN(LTRIM(RTRIM([Label]))) = 0 OR LEN([Label]) > 60 OR LEN(LTRIM(RTRIM(ISNULL([Value], N'')))) = 0)
        THROW 53400, N'Catalog.InvalidSpec|Each specification needs a name (up to 60 characters) and a value.', 1;
    IF (SELECT COUNT(*) FROM @Highlights) > 10
        THROW 53400, N'Catalog.TooManyHighlights|Add at most 10 highlights.', 1;
    IF EXISTS (SELECT 1 FROM @Highlights WHERE LEN(LTRIM(RTRIM([Label]))) = 0)
        THROW 53400, N'Catalog.InvalidHighlight|Highlights cannot be empty.', 1;

    BEGIN TRAN;

    IF @ProductId IS NOT NULL
    BEGIN
        SELECT @OldStatus = [Status], @ApprovedAt = [ApprovedAt], @Code = [ProductCode], @FinalSlug = [Slug]
        FROM [catalog].[Products] WITH (UPDLOCK, HOLDLOCK)
        WHERE [Id] = @ProductId AND [SellerId] = @SellerId AND [IsDeleted] = 0;

        IF @OldStatus IS NULL
            THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
        IF @RowVer IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Id] = @ProductId AND [RowVer] = @RowVer)
            THROW 53409, N'Catalog.ProductChanged|This product was changed in another window. Reload and try again.', 1;
        IF EXISTS (SELECT 1 FROM @Variants v WHERE v.[Id] IS NOT NULL
                   AND NOT EXISTS (SELECT 1 FROM [catalog].[ProductVariants] pv WHERE pv.[Id] = v.[Id] AND pv.[ProductId] = @ProductId AND pv.[IsDeleted] = 0))
            THROW 53400, N'Catalog.VariantNotFound|One of the variants does not belong to this product.', 1;
    END

    -- SKUs must be unique across the seller's other products.
    IF EXISTS (SELECT 1 FROM @Variants v
               JOIN [catalog].[ProductVariants] pv ON pv.[SellerId] = @SellerId AND pv.[Sku] = v.[Sku] AND pv.[IsDeleted] = 0
               WHERE pv.[ProductId] <> ISNULL(@ProductId, 0))
        THROW 53409, N'Catalog.SkuTaken|One of the SKUs is already used by another of your products.', 1;

    -- Slug: free until first approval. On a clash, add the product code's last characters (and retry with more).
    IF @ProductId IS NULL OR @ApprovedAt IS NULL
    BEGIN
        IF @ProductId IS NULL
        BEGIN
            DECLARE @Alphabet CHAR (32) = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ', @Bytes VARBINARY (8), @i INT, @NewCode VARCHAR (10);
            WHILE 1 = 1
            BEGIN
                SET @Bytes = CRYPT_GEN_RANDOM(8);
                SET @NewCode = 'VP';
                SET @i = 1;
                WHILE @i <= 8
                BEGIN
                    SET @NewCode = @NewCode + SUBSTRING(@Alphabet, CAST(SUBSTRING(@Bytes, @i, 1) AS INT) % 32 + 1, 1);
                    SET @i = @i + 1;
                END
                IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [ProductCode] = @NewCode) BREAK;
            END
            SET @Code = @NewCode;
        END

        SET @FinalSlug = LEFT(@Slug, 160);
        IF EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = @FinalSlug AND [Id] <> ISNULL(@ProductId, 0))
            SET @FinalSlug = LEFT(@Slug, 149) + '-' + LOWER(RIGHT(@Code, 4));
        IF EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = @FinalSlug AND [Id] <> ISNULL(@ProductId, 0))
            SET @FinalSlug = LEFT(@Slug, 149) + '-' + LOWER(RIGHT(@Code, 8));
    END

    SET @NewStatus = CASE
        WHEN @ProductId IS NULL THEN 1
        WHEN @OldStatus = 3 THEN CASE WHEN @AutoApprove = 1 THEN 3 ELSE 2 END
        WHEN @OldStatus = 4 THEN 1
        WHEN @OldStatus = 6 THEN CASE WHEN @AutoApprove = 1 THEN 6 ELSE 1 END
        ELSE @OldStatus END;

    IF @ProductId IS NULL
    BEGIN
        INSERT INTO [catalog].[Products]
            ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode],
             [GstRate], [Status], [ReturnPolicyDays], [IsCodAllowed], [ImageNote], [CreatedAt], [CreatedBy])
        VALUES
            (@Code, @SellerId, @CategoryId, @BrandId, @Name, @FinalSlug, NULLIF(LTRIM(RTRIM(@ShortDescription)), N''),
             NULLIF(LTRIM(RTRIM(@Description)), N''), @HsnCode, @GstRate, 1, @ReturnPolicyDays, @IsCodAllowed,
             NULLIF(LTRIM(RTRIM(@ImageNote)), N''), @Now, @UserId);
        SET @ProductId = SCOPE_IDENTITY();

        INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
        VALUES (@ProductId, NULL, 1, N'Product created.', @UserId, @Now);
    END
    ELSE
    BEGIN
        UPDATE [catalog].[Products]
        SET [CategoryId] = @CategoryId, [BrandId] = @BrandId, [Name] = @Name, [Slug] = @FinalSlug,
            [ShortDescription] = NULLIF(LTRIM(RTRIM(@ShortDescription)), N''), [Description] = NULLIF(LTRIM(RTRIM(@Description)), N''),
            [HsnCode] = @HsnCode, [GstRate] = @GstRate, [ReturnPolicyDays] = @ReturnPolicyDays, [IsCodAllowed] = @IsCodAllowed,
            [ImageNote] = NULLIF(LTRIM(RTRIM(@ImageNote)), N''), [Status] = @NewStatus,
            [SubmittedAt] = CASE WHEN @NewStatus = 2 AND @OldStatus <> 2 THEN @Now ELSE [SubmittedAt] END,
            [UpdatedAt] = @Now, [UpdatedBy] = @UserId
        WHERE [Id] = @ProductId;

        IF @NewStatus <> @OldStatus
            INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
            VALUES (@ProductId, @OldStatus, @NewStatus,
                    CASE WHEN @NewStatus = 2 THEN N'Edited after approval; sent for review again.'
                         ELSE N'Edited by the seller; submit it for approval again.' END,
                    @UserId, @Now);
    END

    -- ---- Variants ----
    -- Soft-delete variants that are no longer in the list (first, so their SKUs are free for reuse).
    UPDATE pv
    SET [IsDeleted] = 1, [IsActive] = 0, [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    FROM [catalog].[ProductVariants] pv
    WHERE pv.[ProductId] = @ProductId AND pv.[IsDeleted] = 0
      AND NOT EXISTS (SELECT 1 FROM @Variants v WHERE v.[Id] = pv.[Id]);

    DECLARE @Map TABLE ([RowKey] INT PRIMARY KEY, [VariantId] BIGINT);

    MERGE [catalog].[ProductVariants] AS t
    USING (SELECT v.*, ROW_NUMBER() OVER (ORDER BY v.[RowKey]) AS [Ord] FROM @Variants v) AS s
    ON t.[Id] = s.[Id] AND t.[ProductId] = @ProductId
    WHEN MATCHED THEN UPDATE SET
        [Sku] = LTRIM(RTRIM(s.[Sku])), [Mrp] = s.[Mrp], [SellingPrice] = s.[SellingPrice], [WeightGrams] = s.[WeightGrams],
        [LengthCm] = s.[LengthCm], [BreadthCm] = s.[BreadthCm], [HeightCm] = s.[HeightCm], [IsActive] = s.[IsActive],
        [SortOrder] = s.[Ord], [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    WHEN NOT MATCHED BY TARGET THEN
        INSERT ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [LengthCm], [BreadthCm], [HeightCm],
                [IsActive], [SortOrder], [CreatedAt], [CreatedBy])
        VALUES (@ProductId, @SellerId, LTRIM(RTRIM(s.[Sku])), s.[Mrp], s.[SellingPrice], s.[WeightGrams], s.[LengthCm],
                s.[BreadthCm], s.[HeightCm], s.[IsActive], s.[Ord], @Now, @UserId)
    OUTPUT s.[RowKey], inserted.[Id] INTO @Map ([RowKey], [VariantId]);

    DELETE vav
    FROM [catalog].[VariantAttributeValues] vav
    JOIN [catalog].[ProductVariants] pv ON pv.[Id] = vav.[VariantId]
    WHERE pv.[ProductId] = @ProductId;

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT m.[VariantId], x.[AttributeId], x.[AttributeValueId]
    FROM @VV x JOIN @Map m ON m.[RowKey] = x.[RowKey];

    UPDATE pv
    SET [VariantText] = t.[Text]
    FROM [catalog].[ProductVariants] pv
    JOIN @Map m ON m.[VariantId] = pv.[Id]
    OUTER APPLY (SELECT STRING_AGG(x.[Value], N' / ') WITHIN GROUP (ORDER BY x.[SortOrder]) AS [Text]
                 FROM @VV x WHERE x.[RowKey] = m.[RowKey]) t;

    -- ---- Specs, highlights, product attribute values (replace) ----
    DELETE FROM [catalog].[ProductSpecs] WHERE [ProductId] = @ProductId;
    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    SELECT @ProductId, LTRIM(RTRIM([Label])), LTRIM(RTRIM([Value])), [Ordinal] FROM @Specs;

    DELETE FROM [catalog].[ProductHighlights] WHERE [ProductId] = @ProductId;
    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    SELECT @ProductId, LTRIM(RTRIM([Label])), [Ordinal] FROM @Highlights;

    DELETE FROM [catalog].[ProductAttributeValues] WHERE [ProductId] = @ProductId;
    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, av.[Id], av.[AttributeId]
    FROM @AttributeValueIds i JOIN [catalog].[AttributeValues] av ON av.[Id] = i.[Id];

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;

    COMMIT;

    SELECT p.[Id], p.[ProductCode], p.[Slug], p.[Status] FROM [catalog].[Products] p WHERE p.[Id] = @ProductId;
    SELECT [RowKey], [VariantId] FROM @Map ORDER BY [RowKey];
END
GO
