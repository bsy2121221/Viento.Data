-- Number of products in each status (filter tabs). @SellerId NULL = all sellers (admin).
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_StatusCounts]
    @SellerId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT v.[Status], COUNT(p.[Id]) AS [Count]
    FROM (VALUES (1), (2), (3), (4), (5), (6)) AS v ([Status])
    LEFT JOIN [catalog].[Products] p ON p.[Status] = v.[Status] AND p.[IsDeleted] = 0 AND (@SellerId IS NULL OR p.[SellerId] = @SellerId)
    GROUP BY v.[Status]
    ORDER BY v.[Status];
END
GO
