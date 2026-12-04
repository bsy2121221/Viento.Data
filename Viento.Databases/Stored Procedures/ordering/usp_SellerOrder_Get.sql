-- One seller order with what fulfilment needs, by sub-order number or id. @SellerId restricts it to that seller.
-- Results: 1 seller order + order header (CodFeeShare = the COD fee collected with this parcel: the first seller order
-- that is not cancelled carries it), 2 lines, 3 delivery address, 4 invoice (if issued).
-- Reads sellers.Sellers for the store name (display).
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_Get]
    @SubOrderNumber VARCHAR (20) = NULL,
    @SellerOrderId  BIGINT       = NULL,
    @SellerId       BIGINT       = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id BIGINT =
        (SELECT so.[Id] FROM [ordering].[SellerOrders] so
         WHERE (@SellerOrderId IS NULL OR so.[Id] = @SellerOrderId)
           AND (@SubOrderNumber IS NULL OR so.[SubOrderNumber] = @SubOrderNumber)
           AND (@SellerOrderId IS NOT NULL OR @SubOrderNumber IS NOT NULL)
           AND (@SellerId IS NULL OR so.[SellerId] = @SellerId));

    SELECT so.[Id], so.[OrderId], so.[SellerId], s.[StoreName] AS [SellerName], s.[Slug] AS [SellerSlug], so.[SubOrderNumber],
           so.[Status], so.[ItemCount], so.[ItemsTotal], so.[DiscountTotal], so.[PlatformDiscount], so.[SellerDiscount],
           so.[ShippingFee], so.[TaxTotal], so.[Total], so.[WeightGrams], so.[LengthCm], so.[BreadthCm], so.[HeightCm],
           so.[AcceptedAt], so.[PackedAt], so.[ReadyToShipAt], so.[ShippedAt], so.[DeliveredAt], so.[CancelledAt], so.[CreatedAt],
           o.[OrderNumber], o.[UserId], o.[Status] AS [OrderStatus], o.[PaymentMethod], o.[PaymentStatus], o.[GrandTotal] AS [OrderGrandTotal],
           o.[BuyerName], o.[BuyerMobile], o.[BuyerEmail], o.[PlacedAt],
           CASE WHEN o.[PaymentMethod] = 1
                     AND so.[Id] = (SELECT MIN(x.[Id]) FROM [ordering].[SellerOrders] x WHERE x.[OrderId] = o.[Id] AND x.[Status] <> 8)
                THEN o.[CodFee] ELSE 0 END AS [CodFeeShare]
    FROM [ordering].[SellerOrders] so
    JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
    JOIN [sellers].[Sellers] s ON s.[Id] = so.[SellerId]
    WHERE so.[Id] = @Id;

    SELECT oi.[Id], oi.[SellerOrderId], oi.[VariantId], oi.[ProductId], oi.[ProductName], oi.[ProductSlug], oi.[VariantText], oi.[Sku],
           oi.[ImageUrl], oi.[HsnCode], oi.[GstRate], oi.[Mrp], oi.[UnitPrice], oi.[Qty], oi.[Discount], oi.[TaxAmount], oi.[LineTotal],
           oi.[ReturnPolicyDays], oi.[Status], oi.[ReturnedQty], oi.[CancelledAt]
    FROM [ordering].[OrderItems] oi
    WHERE oi.[SellerOrderId] = @Id
    ORDER BY oi.[Id];

    SELECT a.[Type], a.[ContactName], a.[ContactMobile], a.[Line1], a.[Line2], a.[Landmark], a.[City], a.[StateName], a.[StateCode],
           a.[Pincode], a.[CountryCode]
    FROM [ordering].[OrderAddresses] a
    JOIN [ordering].[SellerOrders] so ON so.[OrderId] = a.[OrderId]
    WHERE so.[Id] = @Id AND a.[Type] = 1;

    SELECT i.[Id], i.[InvoiceNumber], i.[IssuedAt], i.[Total], i.[FileKey]
    FROM [ordering].[Invoices] i
    WHERE i.[SellerOrderId] = @Id;
END
GO
