-- Places the order for a checkout session, in one transaction: order, shipping address snapshot, one seller order per
-- seller, the items and the first status history row; the session is marked Completed.
-- Idempotent on the checkout session: if the session already has an order (a replayed webhook, a retry, or the
-- webhook and the status check arriving together), that order is returned with IsNew = 0 and nothing is written.
-- The session row is locked first, so two calls for the same session run one after the other.
-- @AllowClosedSession = 1 (online payment already captured) also accepts an expired or replaced session.
-- Result 1: OrderId, OrderNumber, IsNew, PlacedAt. Result 2: the seller orders.
CREATE OR ALTER PROCEDURE [ordering].[usp_Order_Place]
    @SessionId          UNIQUEIDENTIFIER,
    @UserId             BIGINT,
    @PaymentMethod      TINYINT,
    @PaymentStatus      TINYINT,
    @ItemsTotal         DECIMAL (12, 2),
    @DiscountTotal      DECIMAL (12, 2),
    @ShippingTotal      DECIMAL (12, 2),
    @TaxTotal           DECIMAL (12, 2),
    @CodFee             DECIMAL (12, 2),
    @GrandTotal         DECIMAL (12, 2),
    @CouponCode         VARCHAR (30)   = NULL,
    @BuyerName          NVARCHAR (150),
    @BuyerMobile        VARCHAR (16),
    @BuyerEmail         NVARCHAR (256) = NULL,
    @ShipContactName    NVARCHAR (150),
    @ShipContactMobile  VARCHAR (16),
    @ShipLine1          NVARCHAR (200),
    @ShipLine2          NVARCHAR (200) = NULL,
    @ShipLandmark       NVARCHAR (100) = NULL,
    @ShipCity           NVARCHAR (100),
    @ShipStateName      NVARCHAR (100),
    @ShipStateCode      VARCHAR (5),
    @ShipPincode        CHAR (6),
    @Items              [ordering].[OrderItemTvp] READONLY,
    @SellerOrders       [ordering].[SellerOrderTvp] READONLY,
    @AllowClosedSession BIT            = 0,
    @ByUserId           BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    DECLARE @Status TINYINT, @ExpiresAt DATETIME2 (3), @ExistingOrderId BIGINT, @SessionGrandTotal DECIMAL (12, 2), @SessionCodFee DECIMAL (12, 2);
    SELECT @Status = [Status], @ExpiresAt = [ExpiresAt], @ExistingOrderId = [OrderId], @SessionGrandTotal = [GrandTotal], @SessionCodFee = [CodFee]
    FROM [ordering].[CheckoutSessions] WITH (UPDLOCK, HOLDLOCK)
    WHERE [SessionId] = @SessionId AND [UserId] = @UserId;

    IF @Status IS NULL
        THROW 57404, N'Ordering.SessionNotFound|This checkout was not found. Please start again from your cart.', 1;

    -- Already placed: return the existing order.
    IF @ExistingOrderId IS NOT NULL
    BEGIN
        COMMIT;
        SELECT o.[Id] AS [OrderId], o.[OrderNumber], CAST(0 AS BIT) AS [IsNew], o.[PlacedAt]
        FROM [ordering].[Orders] o WHERE o.[Id] = @ExistingOrderId;
        SELECT so.[Id] AS [SellerOrderId], so.[SellerId], so.[SubOrderNumber], so.[ItemCount], so.[Total]
        FROM [ordering].[SellerOrders] so WHERE so.[OrderId] = @ExistingOrderId ORDER BY so.[Id];
        RETURN;
    END

    IF @AllowClosedSession = 0 AND (@Status NOT IN (1, 2) OR @ExpiresAt <= @Now)
        THROW 57409, N'Ordering.SessionExpired|This checkout has expired. Please review your cart and try again.', 1;

    -- The amounts must add up and match what the buyer was shown.
    IF NOT EXISTS (SELECT 1 FROM @Items)
        THROW 57400, N'Ordering.EmptyOrder|The order has no items.', 1;
    IF @PaymentMethod NOT IN (1, 2) OR (@PaymentMethod = 2 AND @CodFee <> 0) OR (@PaymentMethod = 1 AND @CodFee <> @SessionCodFee)
        THROW 57400, N'Ordering.InvalidPayment|Invalid payment method or fee.', 1;
    IF @ItemsTotal <> (SELECT SUM([UnitPrice] * [Qty]) FROM @Items)
       OR @DiscountTotal <> (SELECT SUM([Discount]) FROM @Items)
       OR @TaxTotal <> (SELECT SUM([TaxAmount]) FROM @Items)
       OR @ShippingTotal <> (SELECT SUM([ShippingFee]) FROM @SellerOrders)
       OR @GrandTotal <> @ItemsTotal - @DiscountTotal + @ShippingTotal + @CodFee
       OR @GrandTotal - @CodFee <> @SessionGrandTotal
        THROW 57400, N'Ordering.TotalsMismatch|The order totals do not match the checkout. Please try again.', 1;
    IF EXISTS (SELECT 1 FROM @Items i WHERE NOT EXISTS (SELECT 1 FROM @SellerOrders s WHERE s.[SellerId] = i.[SellerId]))
       OR EXISTS (SELECT 1 FROM @SellerOrders s WHERE NOT EXISTS (SELECT 1 FROM @Items i WHERE i.[SellerId] = s.[SellerId]))
       OR EXISTS (SELECT 1 FROM @SellerOrders s
                  WHERE s.[ItemsTotal] <> (SELECT SUM(i.[UnitPrice] * i.[Qty]) FROM @Items i WHERE i.[SellerId] = s.[SellerId])
                     OR s.[PlatformDiscount] + s.[SellerDiscount] <> (SELECT SUM(i.[Discount]) FROM @Items i WHERE i.[SellerId] = s.[SellerId]))
        THROW 57400, N'Ordering.TotalsMismatch|The seller totals do not match the items.', 1;

    -- Order number: VN + yyMMdd (India time) + daily running number.
    DECLARE @Day DATE = CAST(DATEADD(MINUTE, 330, @Now) AS DATE);
    DECLARE @Number INT;
    UPDATE [ordering].[OrderNumberCounters] WITH (UPDLOCK, HOLDLOCK)
    SET @Number = [LastNumber] = [LastNumber] + 1
    WHERE [Day] = @Day;
    IF @@ROWCOUNT = 0
    BEGIN
        SET @Number = 1;
        INSERT INTO [ordering].[OrderNumberCounters] ([Day], [LastNumber]) VALUES (@Day, 1);
    END
    DECLARE @OrderNumber VARCHAR (16) = 'VN' + CONVERT(CHAR (6), @Day, 12)
        + CASE WHEN @Number < 10000 THEN RIGHT('0000' + CAST(@Number AS VARCHAR (10)), 4) ELSE CAST(@Number AS VARCHAR (10)) END;

    DECLARE @ItemCount INT = (SELECT SUM([Qty]) FROM @Items);

    INSERT INTO [ordering].[Orders]
        ([OrderNumber], [CheckoutSessionId], [UserId], [Status], [PaymentMethod], [PaymentStatus], [ItemCount], [ItemsTotal],
         [DiscountTotal], [ShippingTotal], [TaxTotal], [CodFee], [GrandTotal], [CurrencyCode], [CouponCode], [BuyerName],
         [BuyerMobile], [BuyerEmail], [PlacedAt], [PaidAt], [CreatedAt])
    VALUES
        (@OrderNumber, @SessionId, @UserId, 1, @PaymentMethod, @PaymentStatus, @ItemCount, @ItemsTotal,
         @DiscountTotal, @ShippingTotal, @TaxTotal, @CodFee, @GrandTotal, 'INR', @CouponCode, @BuyerName,
         @BuyerMobile, @BuyerEmail, @Now, CASE WHEN @PaymentStatus = 2 THEN @Now END, @Now);
    DECLARE @OrderId BIGINT = SCOPE_IDENTITY();

    INSERT INTO [ordering].[OrderAddresses]
        ([OrderId], [Type], [ContactName], [ContactMobile], [Line1], [Line2], [Landmark], [City], [StateName], [StateCode], [Pincode])
    VALUES
        (@OrderId, 1, @ShipContactName, @ShipContactMobile, @ShipLine1, @ShipLine2, @ShipLandmark, @ShipCity, @ShipStateName, @ShipStateCode, @ShipPincode);

    DECLARE @SellerOrderIds TABLE ([SellerId] BIGINT PRIMARY KEY, [SellerOrderId] BIGINT);

    INSERT INTO [ordering].[SellerOrders]
        ([OrderId], [SellerId], [SubOrderNumber], [Status], [ItemCount], [ItemsTotal], [DiscountTotal], [PlatformDiscount],
         [SellerDiscount], [ShippingFee], [TaxTotal], [Total], [CreatedAt])
    OUTPUT inserted.[SellerId], inserted.[Id] INTO @SellerOrderIds ([SellerId], [SellerOrderId])
    SELECT @OrderId, s.[SellerId], @OrderNumber + '-' + CAST(s.[Sequence] AS VARCHAR (3)), 1, s.[ItemCount], s.[ItemsTotal],
           s.[PlatformDiscount] + s.[SellerDiscount], s.[PlatformDiscount], s.[SellerDiscount], s.[ShippingFee], s.[TaxTotal],
           s.[ItemsTotal] - s.[PlatformDiscount] - s.[SellerDiscount] + s.[ShippingFee], @Now
    FROM @SellerOrders s;

    INSERT INTO [ordering].[OrderItems]
        ([OrderId], [SellerOrderId], [VariantId], [ProductId], [ProductName], [ProductSlug], [VariantText], [Sku], [ImageUrl],
         [HsnCode], [GstRate], [Mrp], [UnitPrice], [Qty], [Discount], [TaxAmount], [LineTotal], [ReturnPolicyDays], [Status], [CreatedAt])
    SELECT @OrderId, so.[SellerOrderId], i.[VariantId], i.[ProductId], i.[ProductName], i.[ProductSlug], i.[VariantText], i.[Sku],
           i.[ImageUrl], i.[HsnCode], i.[GstRate], i.[Mrp], i.[UnitPrice], i.[Qty], i.[Discount], i.[TaxAmount], i.[LineTotal],
           i.[ReturnPolicyDays], 1, @Now
    FROM @Items i
    JOIN @SellerOrderIds so ON so.[SellerId] = i.[SellerId]
    ORDER BY i.[RowKey];

    INSERT INTO [ordering].[OrderStatusHistory] ([OrderId], [ToStatus], [Note], [ByUserId], [At])
    VALUES (@OrderId, 1, CASE WHEN @PaymentMethod = 1 THEN N'Order placed (cash on delivery)' ELSE N'Order placed (paid online)' END, @ByUserId, @Now);

    UPDATE [ordering].[CheckoutSessions]
    SET [Status] = 3, [OrderId] = @OrderId, [PaymentMethod] = @PaymentMethod, [UpdatedAt] = @Now
    WHERE [SessionId] = @SessionId;

    COMMIT;

    SELECT @OrderId AS [OrderId], @OrderNumber AS [OrderNumber], CAST(1 AS BIT) AS [IsNew], @Now AS [PlacedAt];
    SELECT so.[Id] AS [SellerOrderId], so.[SellerId], so.[SubOrderNumber], so.[ItemCount], so.[Total]
    FROM [ordering].[SellerOrders] so WHERE so.[OrderId] = @OrderId ORDER BY so.[Id];
END
GO
