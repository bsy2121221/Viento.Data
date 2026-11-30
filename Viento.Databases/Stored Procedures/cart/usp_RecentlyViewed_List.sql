-- The products a customer viewed most recently (newest first).
CREATE OR ALTER PROCEDURE [cart].[usp_RecentlyViewed_List]
    @UserId BIGINT,
    @Top    INT = 12
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@Top) [ProductId], [ViewedAt]
    FROM [cart].[RecentlyViewed]
    WHERE [UserId] = @UserId
    ORDER BY [ViewedAt] DESC;
END
GO
