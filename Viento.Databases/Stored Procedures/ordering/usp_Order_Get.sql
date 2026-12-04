-- One order by its number. Buyer: @UserId (another buyer's order is not returned). Seller: @SellerId (only orders
-- containing that seller's items, and only that seller's part). Admin: both NULL.
-- Results: 1 order, 2 addresses, 3 seller orders, 4 items, 5 status history, 6 invoices, 7 credit notes, 8 returns,
-- 9 cancellations. (Shipments and refunds are read from the shipping and payments schemas by the API.)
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
           o.[CouponCode], o.[BuyerName], o.[BuyerMobile], o.[BuyerEmail], o.[PlacedAt], o.[PaidAt],
           o.[RefundedTotal], o.[DeliveredAt], o.[CancelledAt]
    FROM [ordering].[Orders] o
    WHERE o.[Id] = @OrderId;

    SELECT [Type], [ContactName], [ContactMobile], [Line1], [Line2], [Landmark], [City], [StateName], [StateCode], [Pincode], [CountryCode]
    FROM [ordering].[OrderAddresses]
    WHERE [OrderId] = @OrderId
    ORDER BY [Type];

    SELECT so.[Id], so.[SellerId], s.[StoreName] AS [SellerName], s.[Slug] AS [SellerSlug], so.[SubOrderNumber], so.[Status],
           so.[ItemCount], so.[ItemsTotal], so.[DiscountTotal], so.[PlatformDiscount], so.[SellerDiscount], so.[ShippingFee],
           so.[TaxTotal], so.[Total], so.[WeightGrams], so.[LengthCm], so.[BreadthCm], so.[HeightCm], so.[AcceptedAt], so.[PackedAt],
           so.[ReadyToShipAt], so.[ShippedAt], so.[DeliveredAt], so.[CancelledAt], so.[CreatedAt]
    FROM [ordering].[SellerOrders] so
    JOIN [sellers].[Sellers] s ON s.[Id] = so.[SellerId]
    WHERE so.[OrderId] = @OrderId AND (@SellerId IS NULL OR so.[SellerId] = @SellerId)
    ORDER BY so.[Id];

    SELECT oi.[Id], oi.[SellerOrderId], oi.[VariantId], oi.[ProductId], oi.[ProductName], oi.[ProductSlug], oi.[VariantText], oi.[Sku],
           oi.[ImageUrl], oi.[HsnCode], oi.[GstRate], oi.[Mrp], oi.[UnitPrice], oi.[Qty], oi.[Discount], oi.[TaxAmount], oi.[LineTotal],
           oi.[ReturnPolicyDays], oi.[Status], oi.[ReturnedQty], oi.[CancelledAt]
    FROM [ordering].[OrderItems] oi
    JOIN [ordering].[SellerOrders] so ON so.[Id] = oi.[SellerOrderId]
    WHERE oi.[OrderId] = @OrderId AND (@SellerId IS NULL OR so.[SellerId] = @SellerId)
    ORDER BY oi.[Id];

    SELECT h.[SellerOrderId], h.[OrderItemId], h.[FromStatus], h.[ToStatus], h.[Note], h.[At]
    FROM [ordering].[OrderStatusHistory] h
    LEFT JOIN [ordering].[SellerOrders] so ON so.[Id] = h.[SellerOrderId]
    WHERE h.[OrderId] = @OrderId AND (@SellerId IS NULL OR h.[SellerOrderId] IS NULL OR so.[SellerId] = @SellerId)
    ORDER BY h.[At], h.[Id];

    SELECT i.[Id], i.[SellerOrderId], i.[InvoiceNumber] AS [Number], i.[IssuedAt], i.[Total]
    FROM [ordering].[Invoices] i
    WHERE i.[OrderId] = @OrderId AND (@SellerId IS NULL OR i.[SellerId] = @SellerId)
    ORDER BY i.[Id];

    SELECT c.[Id], c.[SellerOrderId], c.[CreditNoteNumber] AS [Number], c.[IssuedAt], c.[Total], c.[RefType]
    FROM [ordering].[CreditNotes] c
    WHERE c.[OrderId] = @OrderId AND (@SellerId IS NULL OR c.[SellerId] = @SellerId)
    ORDER BY c.[Id];

    SELECT rr.[Id], rr.[ReturnNumber], rr.[SellerOrderId], rr.[Type], rr.[Status], rr.[RefundMethod], rr.[RefundAmount], rr.[RequestedAt]
    FROM [ordering].[ReturnRequests] rr
    WHERE rr.[OrderId] = @OrderId AND (@SellerId IS NULL OR rr.[SellerId] = @SellerId)
    ORDER BY rr.[Id];

    SELECT c.[OrderItemId], c.[SellerOrderId], c.[RequestedBy], c.[ReasonCode], c.[Reason], c.[Amount], c.[At]
    FROM [ordering].[Cancellations] c
    JOIN [ordering].[SellerOrders] so ON so.[Id] = c.[SellerOrderId]
    WHERE c.[OrderId] = @OrderId AND (@SellerId IS NULL OR so.[SellerId] = @SellerId)
    ORDER BY c.[Id];
END
GO
