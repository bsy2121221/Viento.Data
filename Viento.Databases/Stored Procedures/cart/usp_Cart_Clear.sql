-- Empties the cart and removes the coupon. @IncludeSaved = 1 also removes the "Saved for later" lines.
CREATE OR ALTER PROCEDURE [cart].[usp_Cart_Clear]
    @UserId       BIGINT           = NULL,
    @GuestToken   UNIQUEIDENTIFIER = NULL,
    @IncludeSaved BIT              = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @CartId BIGINT =
        CASE WHEN @UserId IS NOT NULL
             THEN (SELECT [Id] FROM [cart].[Carts] WHERE [UserId] = @UserId)
             ELSE (SELECT [Id] FROM [cart].[Carts] WHERE [GuestToken] = @GuestToken AND @GuestToken IS NOT NULL)
        END;

    DELETE FROM [cart].[CartItems] WHERE [CartId] = @CartId AND ([IsSavedForLater] = 0 OR @IncludeSaved = 1);
    UPDATE [cart].[Carts] SET [CouponCode] = NULL, [UpdatedAt] = SYSUTCDATETIME() WHERE [Id] = @CartId;
END
GO
