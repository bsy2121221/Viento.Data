-- One order by its number. Buyer: @UserId (another buyer's order is not returned). Seller: @SellerId (only orders
-- containing that seller's items, and only that seller's part). Admin: both NULL.
-- Results: 1 order, 2 addresses, 3 seller orders, 4 items, 5 status history.
-- Reads sellers.Sellers for the store names (display).
CREATE OR ALTER PROCEDURE [ordering].[usp_Order_Get]
    @OrderNumber VARCHAR (16),
    @UserId      BIGINT = NULL,
    @SellerId    BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @OrderId BIGINT =
        (SELECT o.[Id] FROM [ordering].[Orders] o
         WHERE o.[OrderNumber] = @OrderNumber
           AND (@UserId IS NULL OR o.[UserId] = @UserId)
           AND (@SellerId IS NULL OR EXISTS (SELECT 1 FROM [ordering].[SellerOrders] so WHERE so.[OrderId] = o.[Id] AND so.[SellerId] = @SellerId)));

    SELECT o.[Id], o.[OrderNumber], o.[CheckoutSessionId], o.[UserId], o.[Status], o.[PaymentMethod], o.[PaymentStatus], o.[ItemCount],
           o.[ItemsTotal], o.[DiscountTotal], o.[ShippingTotal], o.[TaxTotal], o.[CodFee], o.[GrandTotal], o.[CurrencyCode],
           o.[CouponCode], o.[BuyerName], o.[BuyerMobile], o.[BuyerEmail], o.[PlacedAt], o.[PaidAt]
    FROM [ordering].[Orders] o
    WHERE o.[Id] = @OrderId;

    SELECT [Type], [ContactName], [ContactMobile], [Line1], [Line2], [Landmark], [City], [StateName], [StateCode], [Pincode], [CountryCode]
    FROM [ordering].[OrderAddresses]
    WHERE [OrderId] = @OrderId
    ORDER BY [Type];

    SELECT so.[Id], so.[SellerId], s.[StoreName] AS [SellerName], s.[Slug] AS [SellerSlug], so.[SubOrderNumber], so.[Status],
           so.[ItemCount], so.[ItemsTotal], so.[DiscountTotal], so.[PlatformDiscount], so.[SellerDiscount], so.[ShippingFee],
           so.[TaxTotal], so.[Total]
    FROM [ordering].[SellerOrders] so
    JOIN [sellers].[Sellers] s ON s.[Id] = so.[SellerId]
    WHERE so.[OrderId] = @OrderId AND (@SellerId IS NULL OR so.[SellerId] = @SellerId)
    ORDER BY so.[Id];

    SELECT oi.[Id], oi.[SellerOrderId], oi.[VariantId], oi.[ProductId], oi.[ProductName], oi.[ProductSlug], oi.[VariantText], oi.[Sku],
           oi.[ImageUrl], oi.[HsnCode], oi.[GstRate], oi.[Mrp], oi.[UnitPrice], oi.[Qty], oi.[Discount], oi.[TaxAmount], oi.[LineTotal],
           oi.[ReturnPolicyDays], oi.[Status]
    FROM [ordering].[OrderItems] oi
    JOIN [ordering].[SellerOrders] so ON so.[Id] = oi.[SellerOrderId]
    WHERE oi.[OrderId] = @OrderId AND (@SellerId IS NULL OR so.[SellerId] = @SellerId)
    ORDER BY oi.[Id];

    SELECT h.[SellerOrderId], h.[OrderItemId], h.[FromStatus], h.[ToStatus], h.[Note], h.[At]
    FROM [ordering].[OrderStatusHistory] h
    LEFT JOIN [ordering].[SellerOrders] so ON so.[Id] = h.[SellerOrderId]
    WHERE h.[OrderId] = @OrderId AND (@SellerId IS NULL OR h.[SellerOrderId] IS NULL OR so.[SellerId] = @SellerId)
    ORDER BY h.[At], h.[Id];
END
GO
