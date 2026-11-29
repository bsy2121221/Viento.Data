-- Number of sellers per status (for the admin filter tabs). Every status is returned, with 0 when empty.
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_StatusCounts]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT v.[Status], COUNT(s.[Id]) AS [Count]
    FROM (VALUES (1), (2), (3), (4), (5), (6), (7)) AS v ([Status])
    LEFT JOIN [sellers].[Sellers] s ON s.[Status] = v.[Status]
    GROUP BY v.[Status]
    ORDER BY v.[Status];
END
GO
