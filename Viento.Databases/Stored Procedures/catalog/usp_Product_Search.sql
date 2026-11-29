-- Storefront search and listing: live products of approved sellers in active categories.
-- Filters: @Search (every word must match the product's search text), @CategoryId (includes sub-categories),
--   @SellerId, @BrandIds, @AttributeValueIds (OR within one attribute, AND across attributes, e.g. (Red OR Blue) AND M),
--   @MinPrice / @MaxPrice (cheapest variant), @MinDiscount (%), @MinRating, @InStockOnly, @FeaturedOnly.
-- @SortBy: relevance (default with a search), newest (default otherwise), price_asc, price_desc, discount, rating.
-- Result sets: (1) page of products, (2) TotalCount, (3) category facet (direct sub-categories of @CategoryId, or top
--   level), (4) brand facet, (5) attribute value facet (filterable attributes), (6) price range.
-- Facet counts are taken over the search/category/seller scope before the other filters, so options do not vanish
-- while the shopper ticks them.
-- Reads sellers.Sellers (approval, store name) and inventory.Stock (availability): public catalogue read (see README).
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_Search]
    @Search            NVARCHAR (100)  = NULL,
    @CategoryId        INT             = NULL,
    @SellerId          BIGINT          = NULL,
    @BrandIds          [catalog].[IdListTvp] READONLY,
    @AttributeValueIds [catalog].[IdListTvp] READONLY,
    @MinPrice          DECIMAL (12, 2) = NULL,
    @MaxPrice          DECIMAL (12, 2) = NULL,
    @MinDiscount       TINYINT         = NULL,
    @MinRating         DECIMAL (3, 2)  = NULL,
    @InStockOnly       BIT             = 0,
    @FeaturedOnly      BIT             = 0,
    @PageNumber        INT             = 1,
    @PageSize          INT             = 24,
    @SortBy            VARCHAR (20)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @PageNumber = CASE WHEN @PageNumber < 1 THEN 1 ELSE @PageNumber END;
    SET @PageSize = CASE WHEN @PageSize < 1 THEN 24 WHEN @PageSize > 100 THEN 100 ELSE @PageSize END;
    SET @Search = NULLIF(LTRIM(RTRIM(@Search)), N'');
    SET @SortBy = CASE WHEN @SortBy IN ('relevance', 'newest', 'price_asc', 'price_desc', 'discount', 'rating') THEN @SortBy
                       WHEN @Search IS NOT NULL THEN 'relevance' ELSE 'newest' END;

    -- 1. Visible categories (active, with all parents active), and the requested subtree.
    CREATE TABLE #Cats ([Id] INT PRIMARY KEY, [InScope] BIT NOT NULL);

    WITH [Tree] AS
    (
        SELECT c.[Id], CAST(CASE WHEN @CategoryId IS NULL OR c.[Id] = @CategoryId THEN 1 ELSE 0 END AS BIT) AS [InScope]
        FROM [catalog].[Categories] c
        WHERE c.[ParentId] IS NULL AND c.[IsActive] = 1
        UNION ALL
        SELECT c.[Id], CAST(CASE WHEN t.[InScope] = 1 OR c.[Id] = @CategoryId THEN 1 ELSE 0 END AS BIT)
        FROM [catalog].[Categories] c
        JOIN [Tree] t ON t.[Id] = c.[ParentId]
        WHERE c.[IsActive] = 1
    )
    INSERT INTO #Cats ([Id], [InScope]) SELECT [Id], [InScope] FROM [Tree];

    -- 2. Search words (up to 8), escaped for LIKE. Simple English stemming so "sealer", "sealers" and "sealing"
    --    all match "seal": common endings are removed from words longer than 4 letters.
    DECLARE @Words TABLE ([Pattern] NVARCHAR (120) PRIMARY KEY);
    IF @Search IS NOT NULL
        INSERT INTO @Words ([Pattern])
        SELECT DISTINCT TOP (8) N'%' + REPLACE(REPLACE(REPLACE(s.[Stem], N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%'
        FROM STRING_SPLIT(REPLACE(REPLACE(@Search, N',', N' '), N'  ', N' '), N' ') w
        CROSS APPLY (SELECT LOWER(LTRIM(RTRIM(w.[value]))) AS [Word]) x
        CROSS APPLY (SELECT CASE
            WHEN LEN(x.[Word]) > 5 AND x.[Word] LIKE N'%ers' THEN LEFT(x.[Word], LEN(x.[Word]) - 3)
            WHEN LEN(x.[Word]) > 5 AND x.[Word] LIKE N'%ing' THEN LEFT(x.[Word], LEN(x.[Word]) - 3)
            WHEN LEN(x.[Word]) > 4 AND x.[Word] LIKE N'%er' THEN LEFT(x.[Word], LEN(x.[Word]) - 2)
            WHEN LEN(x.[Word]) > 4 AND x.[Word] LIKE N'%es' AND x.[Word] NOT LIKE N'%ses' THEN LEFT(x.[Word], LEN(x.[Word]) - 2)
            WHEN LEN(x.[Word]) > 3 AND x.[Word] LIKE N'%s' AND x.[Word] NOT LIKE N'%ss' THEN LEFT(x.[Word], LEN(x.[Word]) - 1)
            ELSE x.[Word] END AS [Stem]) s
        WHERE LEN(x.[Word]) > 0;

    DECLARE @WordCount INT = (SELECT COUNT(*) FROM @Words);
    DECLARE @NameLike NVARCHAR (210) = CASE WHEN @Search IS NULL THEN NULL
        ELSE N'%' + REPLACE(REPLACE(REPLACE(LOWER(@Search), N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%' END;

    -- 3. Scope: live products in visible categories, of approved sellers, matching every search word.
    CREATE TABLE #Scope
    (
        [Id]          BIGINT PRIMARY KEY,
        [CategoryId]  INT,
        [BrandId]     INT,
        [MinPrice]    DECIMAL (12, 2),
        [Discount]    TINYINT,
        [AvgRating]   DECIMAL (3, 2),
        [ApprovedAt]  DATETIME2 (3),
        [IsFeatured]  BIT,
        [Relevance]   INT,
        [InStock]     BIT
    );

    INSERT INTO #Scope ([Id], [CategoryId], [BrandId], [MinPrice], [Discount], [AvgRating], [ApprovedAt], [IsFeatured], [Relevance], [InStock])
    SELECT p.[Id], p.[CategoryId], p.[BrandId], p.[MinPrice], p.[MaxDiscountPercent], p.[AvgRating], p.[ApprovedAt], p.[IsFeatured],
           CASE WHEN @NameLike IS NULL THEN 0
                WHEN p.[Name] LIKE @NameLike THEN 3
                ELSE 1 END,
           0
    FROM [catalog].[Products] p
    JOIN #Cats c ON c.[Id] = p.[CategoryId] AND c.[InScope] = 1
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId] AND s.[Status] = 5
    WHERE p.[Status] = 3 AND p.[IsDeleted] = 0 AND p.[MinPrice] IS NOT NULL
      AND (@SellerId IS NULL OR p.[SellerId] = @SellerId)
      AND (@WordCount = 0 OR (SELECT COUNT(*) FROM @Words w WHERE p.[SearchText] LIKE w.[Pattern]) = @WordCount);

    UPDATE sc
    SET [InStock] = 1
    FROM #Scope sc
    WHERE EXISTS (SELECT 1 FROM [catalog].[ProductVariants] pv
                  JOIN [inventory].[Stock] st ON st.[VariantId] = pv.[Id]
                  WHERE pv.[ProductId] = sc.[Id] AND pv.[IsDeleted] = 0 AND pv.[IsActive] = 1 AND st.[Available] > 0);

    -- Attribute values of every product in scope (variant options of active variants + product details).
    CREATE TABLE #Pv ([ProductId] BIGINT, [AttributeId] INT, [AttributeValueId] INT, PRIMARY KEY ([ProductId], [AttributeValueId]));

    INSERT INTO #Pv ([ProductId], [AttributeId], [AttributeValueId])
    SELECT DISTINCT x.[ProductId], x.[AttributeId], x.[AttributeValueId]
    FROM
    (
        SELECT pv.[ProductId], vav.[AttributeId], vav.[AttributeValueId]
        FROM #Scope sc
        JOIN [catalog].[ProductVariants] pv ON pv.[ProductId] = sc.[Id] AND pv.[IsDeleted] = 0 AND pv.[IsActive] = 1
        JOIN [catalog].[VariantAttributeValues] vav ON vav.[VariantId] = pv.[Id]
        UNION ALL
        SELECT pav.[ProductId], pav.[AttributeId], pav.[AttributeValueId]
        FROM #Scope sc
        JOIN [catalog].[ProductAttributeValues] pav ON pav.[ProductId] = sc.[Id]
    ) x;

    -- 4. Apply the remaining filters.
    DECLARE @Selected TABLE ([AttributeId] INT, [AttributeValueId] INT PRIMARY KEY);
    INSERT INTO @Selected ([AttributeId], [AttributeValueId])
    SELECT av.[AttributeId], av.[Id] FROM @AttributeValueIds i JOIN [catalog].[AttributeValues] av ON av.[Id] = i.[Id];

    DECLARE @HasBrands BIT = CASE WHEN EXISTS (SELECT 1 FROM @BrandIds) THEN 1 ELSE 0 END;

    CREATE TABLE #Result ([Id] BIGINT PRIMARY KEY);

    INSERT INTO #Result ([Id])
    SELECT sc.[Id]
    FROM #Scope sc
    WHERE (@HasBrands = 0 OR sc.[BrandId] IN (SELECT [Id] FROM @BrandIds))
      AND (@MinPrice IS NULL OR sc.[MinPrice] >= @MinPrice)
      AND (@MaxPrice IS NULL OR sc.[MinPrice] <= @MaxPrice)
      AND (@MinDiscount IS NULL OR sc.[Discount] >= @MinDiscount)
      AND (@MinRating IS NULL OR sc.[AvgRating] >= @MinRating)
      AND (@InStockOnly = 0 OR sc.[InStock] = 1)
      AND (@FeaturedOnly = 0 OR sc.[IsFeatured] = 1)
      AND NOT EXISTS (
          SELECT 1 FROM (SELECT DISTINCT [AttributeId] FROM @Selected) g
          WHERE NOT EXISTS (SELECT 1 FROM #Pv pv JOIN @Selected s ON s.[AttributeValueId] = pv.[AttributeValueId]
                            WHERE pv.[ProductId] = sc.[Id] AND s.[AttributeId] = g.[AttributeId]));

    -- 5. Page of products.
    SELECT
        p.[Id], p.[ProductCode], p.[Slug], p.[Name], p.[ShortDescription], p.[CategoryId], c.[Name] AS [CategoryName],
        c.[Slug] AS [CategorySlug], p.[BrandId], b.[Name] AS [BrandName], p.[SellerId], s.[StoreName] AS [SellerName],
        s.[Slug] AS [SellerSlug], s.[IsOfficialStore], p.[MinPrice] AS [Price], p.[MinPriceMrp] AS [Mrp],
        p.[MaxDiscountPercent], p.[VariantCount], p.[DefaultVariantId], p.[PrimaryImageUrl], p.[ImageNote],
        p.[AvgRating], p.[RatingCount], p.[IsFeatured], sc.[InStock], p.[ApprovedAt]
    FROM #Result r
    JOIN #Scope sc ON sc.[Id] = r.[Id]
    JOIN [catalog].[Products] p ON p.[Id] = r.[Id]
    JOIN [catalog].[Categories] c ON c.[Id] = p.[CategoryId]
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    LEFT JOIN [catalog].[Brands] b ON b.[Id] = p.[BrandId]
    ORDER BY
        sc.[InStock] DESC,
        CASE WHEN @SortBy = 'relevance' THEN sc.[Relevance] END DESC,
        CASE WHEN @SortBy = 'price_asc' THEN sc.[MinPrice] END ASC,
        CASE WHEN @SortBy = 'price_desc' THEN sc.[MinPrice] END DESC,
        CASE WHEN @SortBy = 'discount' THEN sc.[Discount] END DESC,
        CASE WHEN @SortBy = 'rating' THEN sc.[AvgRating] END DESC,
        CASE WHEN @SortBy IN ('relevance', 'newest') THEN sc.[IsFeatured] END DESC,
        sc.[ApprovedAt] DESC,
        p.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount] FROM #Result;

    -- 6. Facets over the scope.
    -- Categories: the direct children of @CategoryId (or the top level), counting products in their subtrees.
    WITH [Child] AS
    (
        SELECT c.[Id] AS [FacetId], c.[Id]
        FROM [catalog].[Categories] c
        JOIN #Cats v ON v.[Id] = c.[Id]
        WHERE (@CategoryId IS NULL AND c.[ParentId] IS NULL) OR c.[ParentId] = @CategoryId
        UNION ALL
        SELECT ch.[FacetId], c.[Id]
        FROM [catalog].[Categories] c
        JOIN #Cats v ON v.[Id] = c.[Id]
        JOIN [Child] ch ON c.[ParentId] = ch.[Id]
    )
    SELECT c.[Id], c.[Name], c.[Slug], COUNT(sc.[Id]) AS [Count]
    FROM [Child] ch
    JOIN [catalog].[Categories] c ON c.[Id] = ch.[FacetId]
    LEFT JOIN #Scope sc ON sc.[CategoryId] = ch.[Id]
    GROUP BY c.[Id], c.[Name], c.[Slug], c.[SortOrder]
    HAVING COUNT(sc.[Id]) > 0
    ORDER BY c.[SortOrder], c.[Name];

    SELECT b.[Id], b.[Name], b.[Slug], COUNT(*) AS [Count]
    FROM #Scope sc
    JOIN [catalog].[Brands] b ON b.[Id] = sc.[BrandId]
    GROUP BY b.[Id], b.[Name], b.[Slug]
    ORDER BY COUNT(*) DESC, b.[Name];

    SELECT a.[Id] AS [AttributeId], a.[Code] AS [AttributeCode], a.[Name] AS [AttributeName], a.[InputType],
           av.[Id] AS [AttributeValueId], av.[Value], av.[ColourHex], COUNT(DISTINCT pv.[ProductId]) AS [Count]
    FROM #Pv pv
    JOIN [catalog].[Attributes] a ON a.[Id] = pv.[AttributeId] AND a.[IsFilterable] = 1 AND a.[IsActive] = 1
    JOIN [catalog].[AttributeValues] av ON av.[Id] = pv.[AttributeValueId]
    GROUP BY a.[Id], a.[Code], a.[Name], a.[InputType], a.[SortOrder], av.[Id], av.[Value], av.[ColourHex], av.[SortOrder]
    ORDER BY a.[SortOrder], a.[Name], av.[SortOrder], av.[Value];

    SELECT MIN([MinPrice]) AS [MinPrice], MAX([MinPrice]) AS [MaxPrice] FROM #Scope;
END
GO
