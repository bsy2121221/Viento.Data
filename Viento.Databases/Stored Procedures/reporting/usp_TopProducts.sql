-- Best-selling products for orders placed in [@From, @To) (UTC), cancelled lines excluded. @SellerId: one seller.
-- @SortBy: 'units' or revenue (default). Returned = units returned (requests not rejected/cancelled).
CREATE OR ALTER PROCEDURE [reporting].[usp_TopProducts]
    @From     DATETIME2 (3),
    @To       DATETIME2 (3),
    @SellerId BIGINT      = NULL,
    @Top      INT         = 20,
    @SortBy   VARCHAR (10) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@Top) oi.[ProductId], MAX(oi.[ProductName]) AS [ProductName], MAX(oi.[ProductSlug]) AS [ProductSlug],
           MAX(oi.[ImageUrl]) AS [ImageUrl], so.[SellerId], MAX(s.[StoreName]) AS [SellerName],
           COUNT(DISTINCT oi.[OrderId]) AS [Orders], SUM(oi.[Qty]) AS [Units], SUM(oi.[LineTotal]) AS [Revenue],
           SUM(oi.[ReturnedQty]) AS [ReturnedUnits]
    FROM [ordering].[OrderItems] oi
    JOIN [ordering].[SellerOrders] so ON so.[Id] = oi.[SellerOrderId]
    JOIN [sellers].[Sellers] s ON s.[Id] = so.[SellerId]
    WHERE oi.[CreatedAt] >= @From AND oi.[CreatedAt] < @To
      AND oi.[Status] <> 8
      AND (@SellerId IS NULL OR so.[SellerId] = @SellerId)
    GROUP BY oi.[ProductId], so.[SellerId]
    ORDER BY CASE WHEN @SortBy = 'units' THEN SUM(oi.[Qty]) END DESC,
             SUM(oi.[LineTotal]) DESC, oi.[ProductId];
END
GO
