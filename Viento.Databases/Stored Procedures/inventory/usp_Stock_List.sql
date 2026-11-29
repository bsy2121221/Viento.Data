-- Paged stock list per variant: a seller's own (@SellerId) or every seller's (admin, @SellerId NULL).
-- Filters: @Search (product name, SKU, product code), @StockFilter: 'low' (at or below the alert level), 'out' (none
-- available), NULL = all. @SortBy: available (default), name, sku, updatedAt. Two result sets: rows, then TotalCount.
-- Reads catalog (names, prices, status) and sellers (store name) for display.
CREATE OR ALTER PROCEDURE [inventory].[usp_Stock_List]
    @SellerId    BIGINT         = NULL,
    @Search      NVARCHAR (100) = NULL,
    @StockFilter VARCHAR (10)   = NULL,
    @PageNumber  INT            = 1,
    @PageSize    INT            = 50,
    @SortBy      VARCHAR (30)   = NULL,
    @SortDir     VARCHAR (4)    = 'asc'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Like NVARCHAR (210) = NULL;
    SET @Search = NULLIF(LTRIM(RTRIM(@Search)), N'');
    IF @Search IS NOT NULL
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(@Search, N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    SET @PageNumber = CASE WHEN @PageNumber < 1 THEN 1 ELSE @PageNumber END;
    SET @PageSize = CASE WHEN @PageSize < 1 THEN 50 WHEN @PageSize > 200 THEN 200 ELSE @PageSize END;
    SET @SortBy = ISNULL(@SortBy, 'available');
    SET @SortDir = CASE WHEN LOWER(@SortDir) = 'desc' THEN 'desc' ELSE 'asc' END;

    CREATE TABLE #Ids ([VariantId] BIGINT PRIMARY KEY);

    INSERT INTO #Ids ([VariantId])
    SELECT s.[VariantId]
    FROM [inventory].[Stock] s
    JOIN [catalog].[ProductVariants] pv ON pv.[Id] = s.[VariantId] AND pv.[IsDeleted] = 0
    JOIN [catalog].[Products] p ON p.[Id] = pv.[ProductId] AND p.[IsDeleted] = 0
    WHERE (@SellerId IS NULL OR s.[SellerId] = @SellerId)
      AND (@StockFilter IS NULL
           OR (@StockFilter = 'low' AND s.[Available] <= s.[LowStockThreshold])
           OR (@StockFilter = 'out' AND s.[Available] <= 0))
      AND (@Like IS NULL OR p.[Name] LIKE @Like OR pv.[Sku] LIKE @Like OR p.[ProductCode] LIKE @Like);

    SELECT s.[VariantId], pv.[ProductId], p.[ProductCode], p.[Name] AS [ProductName], p.[Status] AS [ProductStatus],
           p.[PrimaryImageUrl], pv.[Sku], pv.[VariantText], pv.[Mrp], pv.[SellingPrice], pv.[IsActive],
           s.[SellerId], sl.[StoreName] AS [SellerName],
           s.[OnHand], s.[Reserved], s.[Available], s.[LowStockThreshold], s.[UpdatedAt], s.[RowVer]
    FROM #Ids i
    JOIN [inventory].[Stock] s ON s.[VariantId] = i.[VariantId]
    JOIN [catalog].[ProductVariants] pv ON pv.[Id] = s.[VariantId]
    JOIN [catalog].[Products] p ON p.[Id] = pv.[ProductId]
    JOIN [sellers].[Sellers] sl ON sl.[Id] = s.[SellerId]
    ORDER BY
        CASE WHEN @SortBy = 'name'      AND @SortDir = 'asc'  THEN p.[Name] END ASC,
        CASE WHEN @SortBy = 'name'      AND @SortDir = 'desc' THEN p.[Name] END DESC,
        CASE WHEN @SortBy = 'sku'       AND @SortDir = 'asc'  THEN pv.[Sku] END ASC,
        CASE WHEN @SortBy = 'sku'       AND @SortDir = 'desc' THEN pv.[Sku] END DESC,
        CASE WHEN @SortBy = 'updatedAt' AND @SortDir = 'asc'  THEN s.[UpdatedAt] END ASC,
        CASE WHEN @SortBy = 'updatedAt' AND @SortDir = 'desc' THEN s.[UpdatedAt] END DESC,
        CASE WHEN @SortBy NOT IN ('name', 'sku', 'updatedAt') AND @SortDir = 'asc'  THEN s.[Available] END ASC,
        CASE WHEN @SortBy NOT IN ('name', 'sku', 'updatedAt') AND @SortDir = 'desc' THEN s.[Available] END DESC,
        p.[Name], pv.[SortOrder]
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount] FROM #Ids;
END
GO
