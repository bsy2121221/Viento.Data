-- Average rating and number of published reviews of a product. The API writes them to the catalogue
-- (catalog.usp_Product_SetRating) in the same unit of work as the review change.
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_ProductStats]
    @ProductId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT CAST(ISNULL(ROUND(AVG(CAST([Rating] AS DECIMAL (5, 2))), 2), 0) AS DECIMAL (3, 2)) AS [AvgRating],
           COUNT(*) AS [RatingCount]
    FROM [reviews].[Reviews]
    WHERE [ProductId] = @ProductId AND [Status] = 2 AND [IsDeleted] = 0;
END
GO
