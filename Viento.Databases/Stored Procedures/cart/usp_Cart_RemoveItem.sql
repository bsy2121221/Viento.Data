-- Removes a line from the cart (or from "Saved for later"). Removing a line that is not there does nothing.
CREATE OR ALTER PROCEDURE [cart].[usp_Cart_RemoveItem]
    @UserId     BIGINT           = NULL,
    @GuestToken UNIQUEIDENTIFIER = NULL,
    @VariantId  BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @CartId BIGINT =
        CASE WHEN @UserId IS NOT NULL
             THEN (SELECT [Id] FROM [cart].[Carts] WHERE [UserId] = @UserId)
             ELSE (SELECT [Id] FROM [cart].[Carts] WHERE [GuestToken] = @GuestToken AND @GuestToken IS NOT NULL)
        END;

    DELETE FROM [cart].[CartItems] WHERE [CartId] = @CartId AND [VariantId] = @VariantId;
    UPDATE [cart].[Carts] SET [UpdatedAt] = SYSUTCDATETIME() WHERE [Id] = @CartId;
END
GO
