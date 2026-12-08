-- Sellers ranked by GMV (their parcels' totals, cancelled parcels excluded) for orders placed in [@From, @To) (UTC),
-- with cancellation and return counts and the current rating.
CREATE OR ALTER PROCEDURE [reporting].[usp_TopSellers]
    @From DATETIME2 (3),
    @To   DATETIME2 (3),
    @Top  INT = 20
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@Top) so.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], s.[Rating], s.[IsOfficialStore],
           COUNT(*) AS [Orders],
           SUM(CASE WHEN so.[Status] = 8 THEN 1 ELSE 0 END) AS [Cancelled],
           SUM(CASE WHEN so.[Status] = 11 THEN 1 ELSE 0 END) AS [Rto],
           SUM(CASE WHEN so.[Status] = 7 THEN 1 ELSE 0 END) AS [Delivered],
           SUM(CASE WHEN so.[Status] <> 8 THEN so.[ItemCount] ELSE 0 END) AS [Units],
           SUM(CASE WHEN so.[Status] <> 8 THEN so.[Total] ELSE 0 END) AS [Gmv],
           (SELECT COUNT(*) FROM [ordering].[ReturnRequests] r
            WHERE r.[SellerId] = so.[SellerId] AND r.[RequestedAt] >= @From AND r.[RequestedAt] < @To AND r.[Status] NOT IN (3, 8)) AS [Returns]
    FROM [ordering].[SellerOrders] so
    JOIN [sellers].[Sellers] s ON s.[Id] = so.[SellerId]
    WHERE so.[CreatedAt] >= @From AND so.[CreatedAt] < @To
    GROUP BY so.[SellerId], s.[SellerCode], s.[StoreName], s.[Rating], s.[IsOfficialStore]
    ORDER BY SUM(CASE WHEN so.[Status] <> 8 THEN so.[Total] ELSE 0 END) DESC, so.[SellerId];
END
GO
