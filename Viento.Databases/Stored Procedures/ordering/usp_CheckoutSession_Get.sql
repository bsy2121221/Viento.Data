-- A checkout session by its public id. @UserId restricts it to that buyer (another buyer's session is not returned).
-- OrderNumber is set once the order has been placed.
CREATE OR ALTER PROCEDURE [ordering].[usp_CheckoutSession_Get]
    @SessionId UNIQUEIDENTIFIER,
    @UserId    BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT cs.[SessionId], cs.[UserId], cs.[PersonAddressId], cs.[ShippingAddress], cs.[CouponId], cs.[CouponCode],
           cs.[PricingSnapshot], cs.[ItemCount], cs.[ItemsTotal], cs.[DiscountTotal], cs.[ShippingTotal], cs.[TaxTotal],
           cs.[GrandTotal], cs.[CodFee], cs.[IsCodAvailable], cs.[CodUnavailableReason], cs.[Status], cs.[PaymentMethod],
           cs.[ExpiresAt], cs.[OrderId], o.[OrderNumber], cs.[CreatedAt]
    FROM [ordering].[CheckoutSessions] cs
    LEFT JOIN [ordering].[Orders] o ON o.[Id] = cs.[OrderId]
    WHERE cs.[SessionId] = @SessionId
      AND (@UserId IS NULL OR cs.[UserId] = @UserId);
END
GO
