-- Stores (or with NULL, removes) the coupon code on the cart. The service validates the coupon before saving it.
-- Creates a guest cart if needed and returns its GuestToken (NULL for a user cart).
CREATE OR ALTER PROCEDURE [cart].[usp_Cart_SetCoupon]
    @UserId     BIGINT           = NULL,
    @GuestToken UNIQUEIDENTIFIER = NULL,
    @CouponCode VARCHAR (30)     = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @CartId BIGINT, @Token UNIQUEIDENTIFIER;

    BEGIN TRAN;

    IF @UserId IS NOT NULL
        SELECT @CartId = [Id] FROM [cart].[Carts] WITH (UPDLOCK, HOLDLOCK) WHERE [UserId] = @UserId;
    ELSE
        SELECT @CartId = [Id], @Token = [GuestToken] FROM [cart].[Carts] WITH (UPDLOCK, HOLDLOCK)
        WHERE [GuestToken] = @GuestToken AND @GuestToken IS NOT NULL;

    IF @CartId IS NULL
        THROW 56404, N'Cart.Empty|Add an item to your cart before applying a coupon.', 1;

    UPDATE [cart].[Carts] SET [CouponCode] = @CouponCode, [UpdatedAt] = @Now WHERE [Id] = @CartId;

    COMMIT;

    SELECT @Token AS [GuestToken];
END
GO
