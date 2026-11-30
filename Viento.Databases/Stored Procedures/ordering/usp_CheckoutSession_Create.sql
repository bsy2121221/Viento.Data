-- Saves a priced checkout session and cancels the user's other open sessions (the buyer went back and changed the
-- cart, address or coupon). Returns the ids of the cancelled sessions so the caller can release their stock.
-- Run in the same transaction as inventory.usp_Stock_Reserve for the new session.
CREATE OR ALTER PROCEDURE [ordering].[usp_CheckoutSession_Create]
    @SessionId            UNIQUEIDENTIFIER,
    @UserId               BIGINT,
    @PersonAddressId      BIGINT,
    @ShippingAddress      NVARCHAR (2000),
    @CouponId             INT            = NULL,
    @CouponCode           VARCHAR (30)   = NULL,
    @PricingSnapshot      NVARCHAR (MAX),
    @ItemCount            INT,
    @ItemsTotal           DECIMAL (12, 2),
    @DiscountTotal        DECIMAL (12, 2),
    @ShippingTotal        DECIMAL (12, 2),
    @TaxTotal             DECIMAL (12, 2),
    @GrandTotal           DECIMAL (12, 2),
    @CodFee               DECIMAL (12, 2),
    @IsCodAvailable       BIT,
    @CodUnavailableReason NVARCHAR (200) = NULL,
    @ExpiresAt            DATETIME2 (3)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @ItemCount <= 0
        THROW 57400, N'Ordering.EmptyCart|Your cart is empty.', 1;
    IF @GrandTotal <> @ItemsTotal - @DiscountTotal + @ShippingTotal
        THROW 57400, N'Ordering.TotalsMismatch|The order totals do not add up.', 1;

    DECLARE @Cancelled TABLE ([SessionId] UNIQUEIDENTIFIER PRIMARY KEY);

    BEGIN TRAN;

    -- Sessions with an online payment in progress are left alone: the buyer may still be paying in another tab.
    UPDATE [ordering].[CheckoutSessions] WITH (UPDLOCK, ROWLOCK)
    SET [Status] = 5, [UpdatedAt] = @Now
    OUTPUT inserted.[SessionId] INTO @Cancelled ([SessionId])
    WHERE [UserId] = @UserId AND [Status] = 1;

    INSERT INTO [ordering].[CheckoutSessions]
        ([SessionId], [UserId], [PersonAddressId], [ShippingAddress], [CouponId], [CouponCode], [PricingSnapshot], [ItemCount],
         [ItemsTotal], [DiscountTotal], [ShippingTotal], [TaxTotal], [GrandTotal], [CodFee], [IsCodAvailable], [CodUnavailableReason],
         [Status], [ExpiresAt], [CreatedAt])
    VALUES
        (@SessionId, @UserId, @PersonAddressId, @ShippingAddress, @CouponId, @CouponCode, @PricingSnapshot, @ItemCount,
         @ItemsTotal, @DiscountTotal, @ShippingTotal, @TaxTotal, @GrandTotal, @CodFee, @IsCodAvailable, @CodUnavailableReason,
         1, @ExpiresAt, @Now);

    COMMIT;

    SELECT [SessionId] FROM @Cancelled;
END
GO
