-- Rating summary for the product page: average, count, how many reviews gave each star (1-5) and how many have photos.
-- Published reviews only.
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_Summary]
    @ProductId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT CAST(ISNULL(ROUND(AVG(CAST([Rating] AS DECIMAL (5, 2))), 2), 0) AS DECIMAL (3, 2)) AS [AvgRating],
           COUNT(*) AS [RatingCount],
           ISNULL(SUM(CASE WHEN [Rating] = 1 THEN 1 ELSE 0 END), 0) AS [Stars1],
           ISNULL(SUM(CASE WHEN [Rating] = 2 THEN 1 ELSE 0 END), 0) AS [Stars2],
           ISNULL(SUM(CASE WHEN [Rating] = 3 THEN 1 ELSE 0 END), 0) AS [Stars3],
           ISNULL(SUM(CASE WHEN [Rating] = 4 THEN 1 ELSE 0 END), 0) AS [Stars4],
           ISNULL(SUM(CASE WHEN [Rating] = 5 THEN 1 ELSE 0 END), 0) AS [Stars5],
           ISNULL(SUM(CASE WHEN [ImageCount] > 0 THEN 1 ELSE 0 END), 0) AS [WithPhotosCount],
           ISNULL(SUM(CASE WHEN [Body] IS NOT NULL OR [Title] IS NOT NULL THEN 1 ELSE 0 END), 0) AS [WithTextCount]
    FROM [reviews].[Reviews]
    WHERE [ProductId] = @ProductId AND [Status] = 2 AND [IsDeleted] = 0;
END
GO
