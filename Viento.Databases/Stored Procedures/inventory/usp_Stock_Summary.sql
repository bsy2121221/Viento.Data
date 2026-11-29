-- Stock counts for a seller's dashboard (or all sellers when @SellerId is NULL): variants tracked, low and out of stock.
CREATE OR ALTER PROCEDURE [inventory].[usp_Stock_Summary]
    @SellerId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT COUNT(*) AS [VariantCount],
           ISNULL(SUM(CASE WHEN s.[Available] > 0 AND s.[Available] <= s.[LowStockThreshold] THEN 1 ELSE 0 END), 0) AS [LowStockCount],
           ISNULL(SUM(CASE WHEN s.[Available] <= 0 THEN 1 ELSE 0 END), 0) AS [OutOfStockCount],
           ISNULL(SUM(s.[Available]), 0) AS [UnitsAvailable]
    FROM [inventory].[Stock] s
    WHERE @SellerId IS NULL OR s.[SellerId] = @SellerId;
END
GO
