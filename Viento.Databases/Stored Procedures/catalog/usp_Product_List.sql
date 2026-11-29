-- Paged product list for the seller panel (@SellerId set) and the admin moderation screen (@SellerId NULL).
-- Filters: @Status, @CategoryId (direct), @Search (name, product code, SKU). @SortBy: updatedAt (default),
-- createdAt, submittedAt, name, price, stock. Two result sets: rows, then TotalCount.
-- Reads sellers.Sellers (store name) and inventory.Stock (total stock) for display.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_List]
    @SellerId   BIGINT         = NULL,
    @Status     TINYINT        = NULL,
    @CategoryId INT            = NULL,
    @Search     NVARCHAR (100) = NULL,
    @LowStock   BIT            = 0,
    @PageNumber INT            = 1,
    @PageSize   INT            = 20,
    @SortBy     VARCHAR (30)   = NULL,
    @SortDir    VARCHAR (4)    = 'desc'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Like NVARCHAR (210) = NULL;
    SET @Search = NULLIF(LTRIM(RTRIM(@Search)), N'');
    IF @Search IS NOT NULL
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(@Search, N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    SET @PageNumber = CASE WHEN @PageNumber < 1 THEN 1 ELSE @PageNumber END;
    SET @PageSize = CASE WHEN @PageSize < 1 THEN 20 WHEN @PageSize > 100 THEN 100 ELSE @PageSize END;
    SET @SortBy = ISNULL(@SortBy, 'updatedAt');
    SET @SortDir = CASE WHEN LOWER(@SortDir) = 'asc' THEN 'asc' ELSE 'desc' END;

    CREATE TABLE #Rows
    (
        [Id]         BIGINT PRIMARY KEY,
        [TotalStock] INT,
        [LowStock]   BIT
    );

    INSERT INTO #Rows ([Id], [TotalStock], [LowStock])
    SELECT p.[Id], ISNULL(st.[Total], 0), ISNULL(st.[AnyLow], 0)
    FROM [catalog].[Products] p
    OUTER APPLY
    (
        SELECT SUM(s.[Available]) AS [Total],
               MAX(CASE WHEN s.[Available] <= s.[LowStockThreshold] THEN 1 ELSE 0 END) AS [AnyLow]
        FROM [catalog].[ProductVariants] pv
        JOIN [inventory].[Stock] s ON s.[VariantId] = pv.[Id]
        WHERE pv.[ProductId] = p.[Id] AND pv.[IsDeleted] = 0 AND pv.[IsActive] = 1
    ) st
    WHERE p.[IsDeleted] = 0
      AND (@SellerId IS NULL OR p.[SellerId] = @SellerId)
      AND (@Status IS NULL OR p.[Status] = @Status)
      AND (@CategoryId IS NULL OR p.[CategoryId] = @CategoryId)
      AND (@Like IS NULL
           OR p.[Name] LIKE @Like
           OR p.[ProductCode] LIKE @Like
           OR EXISTS (SELECT 1 FROM [catalog].[ProductVariants] pv WHERE pv.[ProductId] = p.[Id] AND pv.[IsDeleted] = 0 AND pv.[Sku] LIKE @Like));

    IF @LowStock = 1
        DELETE FROM #Rows WHERE [LowStock] = 0;

    SELECT
        p.[Id], p.[ProductCode], p.[Name], p.[Slug], p.[Status], p.[SellerId], p.[CategoryId], p.[BrandId],
        p.[MinPrice], p.[MinPriceMrp], p.[MaxDiscountPercent], p.[VariantCount], p.[PrimaryImageUrl], p.[IsFeatured],
        p.[ReviewNote], p.[SubmittedAt], p.[ApprovedAt], p.[CreatedAt], p.[UpdatedAt], p.[RowVer],
        c.[Name] AS [CategoryName], b.[Name] AS [BrandName], s.[StoreName] AS [SellerName], s.[IsOfficialStore],
        r.[TotalStock], r.[LowStock]
    FROM #Rows r
    JOIN [catalog].[Products] p ON p.[Id] = r.[Id]
    JOIN [catalog].[Categories] c ON c.[Id] = p.[CategoryId]
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    LEFT JOIN [catalog].[Brands] b ON b.[Id] = p.[BrandId]
    ORDER BY
        CASE WHEN @SortBy = 'name'        AND @SortDir = 'asc'  THEN p.[Name] END ASC,
        CASE WHEN @SortBy = 'name'        AND @SortDir = 'desc' THEN p.[Name] END DESC,
        CASE WHEN @SortBy = 'price'       AND @SortDir = 'asc'  THEN p.[MinPrice] END ASC,
        CASE WHEN @SortBy = 'price'       AND @SortDir = 'desc' THEN p.[MinPrice] END DESC,
        CASE WHEN @SortBy = 'stock'       AND @SortDir = 'asc'  THEN r.[TotalStock] END ASC,
        CASE WHEN @SortBy = 'stock'       AND @SortDir = 'desc' THEN r.[TotalStock] END DESC,
        CASE WHEN @SortBy = 'createdAt'   AND @SortDir = 'asc'  THEN p.[CreatedAt] END ASC,
        CASE WHEN @SortBy = 'createdAt'   AND @SortDir = 'desc' THEN p.[CreatedAt] END DESC,
        CASE WHEN @SortBy = 'submittedAt' AND @SortDir = 'asc'  THEN p.[SubmittedAt] END ASC,
        CASE WHEN @SortBy = 'submittedAt' AND @SortDir = 'desc' THEN p.[SubmittedAt] END DESC,
        CASE WHEN @SortBy NOT IN ('name', 'price', 'stock', 'createdAt', 'submittedAt') AND @SortDir = 'asc'  THEN ISNULL(p.[UpdatedAt], p.[CreatedAt]) END ASC,
        CASE WHEN @SortBy NOT IN ('name', 'price', 'stock', 'createdAt', 'submittedAt') AND @SortDir = 'desc' THEN ISNULL(p.[UpdatedAt], p.[CreatedAt]) END DESC,
        p.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount] FROM #Rows;
END
GO
