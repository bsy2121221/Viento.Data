-- The buyer's live reviews for the given order lines (to mark "reviewed" in My Orders and the to-review list).
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_ListByOrderItems]
    @UserId       BIGINT,
    @OrderItemIds [catalog].[IdListTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;

    SELECT r.[OrderItemId], r.[Id] AS [ReviewId], r.[Status], r.[Rating]
    FROM @OrderItemIds i
    JOIN [reviews].[Reviews] r ON r.[OrderItemId] = i.[Id] AND r.[IsDeleted] = 0
    WHERE r.[UserId] = @UserId;
END
GO
