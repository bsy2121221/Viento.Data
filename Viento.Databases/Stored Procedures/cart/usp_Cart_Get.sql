-- The cart of a signed-in user (@UserId) or a guest (@GuestToken). Returns no rows if there is no cart yet.
-- Result 1: the cart. Result 2: its lines (cart first, newest first; then saved for later).
CREATE OR ALTER PROCEDURE [cart].[usp_Cart_Get]
    @UserId     BIGINT           = NULL,
    @GuestToken UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @CartId BIGINT =
        CASE WHEN @UserId IS NOT NULL
             THEN (SELECT [Id] FROM [cart].[Carts] WHERE [UserId] = @UserId)
             ELSE (SELECT [Id] FROM [cart].[Carts] WHERE [GuestToken] = @GuestToken AND @GuestToken IS NOT NULL)
        END;

    SELECT [Id], [UserId], [GuestToken], [CouponCode], [UpdatedAt]
    FROM [cart].[Carts]
    WHERE [Id] = @CartId;

    SELECT [VariantId], [Qty], [IsSavedForLater], [AddedAt]
    FROM [cart].[CartItems]
    WHERE [CartId] = @CartId
    ORDER BY [IsSavedForLater], [AddedAt] DESC, [Id] DESC;
END
GO
