/* =====================================================================
   VIENTO - Phase 4 deployment script (Cart, Wishlist, Promotions, Checkout and Payments)
   Run in SSMS against the Viento database, after the Phase 0, 1, 2 and 3 deploy scripts.
   Safe to run more than once: tables, indexes and types are created only if missing,
   procedures use CREATE OR ALTER, and seed rows are inserted only when missing.
   Generated from the individual files in this project; edit those, not this file.
   ===================================================================== */
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF SCHEMA_ID(N'cart') IS NULL
    EXEC (N'CREATE SCHEMA [cart] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'promotions') IS NULL
    EXEC (N'CREATE SCHEMA [promotions] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'ordering') IS NULL
    EXEC (N'CREATE SCHEMA [ordering] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'payments') IS NULL
    EXEC (N'CREATE SCHEMA [payments] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'inventory') IS NULL
    EXEC (N'CREATE SCHEMA [inventory] AUTHORIZATION [dbo];');
GO

PRINT N'--- Tables ---';
GO

-- Tables/cart/Carts.sql
-- A shopping cart. A signed-in customer has one cart (UserId); a visitor has a guest cart found by GuestToken
-- (a random id the browser keeps and sends in the X-Cart-Token header). On sign-in the guest cart is merged into the
-- user's cart and deleted (usp_Cart_MergeGuest). CouponCode is the coupon the shopper applied; it is re-validated
-- every time the cart is priced.
IF OBJECT_ID(N'[cart].[Carts]', N'U') IS NULL
BEGIN
    CREATE TABLE [cart].[Carts]
    (
        [Id]         BIGINT           IDENTITY (1, 1) NOT NULL,
        [UserId]     BIGINT           NULL,
        [GuestToken] UNIQUEIDENTIFIER NULL,
        [CouponCode] VARCHAR (30)     NULL,
        [CreatedAt]  DATETIME2 (3)    NOT NULL CONSTRAINT [DF_Carts_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [UpdatedAt]  DATETIME2 (3)    NOT NULL CONSTRAINT [DF_Carts_UpdatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_Carts] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_Carts_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [CK_Carts_Owner] CHECK (([UserId] IS NULL AND [GuestToken] IS NOT NULL) OR ([UserId] IS NOT NULL AND [GuestToken] IS NULL))
    );
    PRINT N'Created [cart].[Carts]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Carts_User' AND object_id = OBJECT_ID(N'[cart].[Carts]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_Carts_User]
        ON [cart].[Carts] ([UserId] ASC)
        WHERE ([UserId] IS NOT NULL);
    PRINT N'Created index UX_Carts_User';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Carts_GuestToken' AND object_id = OBJECT_ID(N'[cart].[Carts]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_Carts_GuestToken]
        ON [cart].[Carts] ([GuestToken] ASC)
        WHERE ([GuestToken] IS NOT NULL);
    PRINT N'Created index UX_Carts_GuestToken';
END
GO

-- Tables/cart/CartItems.sql
-- A line in a cart: a variant and a quantity. IsSavedForLater = 1 moves the line to "Saved for later" (not priced,
-- not checked out). Prices are never stored here: the cart is always priced from the live catalogue.
IF OBJECT_ID(N'[cart].[CartItems]', N'U') IS NULL
BEGIN
    CREATE TABLE [cart].[CartItems]
    (
        [Id]              BIGINT        IDENTITY (1, 1) NOT NULL,
        [CartId]          BIGINT        NOT NULL,
        [VariantId]       BIGINT        NOT NULL,
        [Qty]             INT           NOT NULL,
        [IsSavedForLater] BIT           NOT NULL CONSTRAINT [DF_CartItems_IsSavedForLater] DEFAULT (0),
        [AddedAt]         DATETIME2 (3) NOT NULL CONSTRAINT [DF_CartItems_AddedAt] DEFAULT (SYSUTCDATETIME()),
        [UpdatedAt]       DATETIME2 (3) NOT NULL CONSTRAINT [DF_CartItems_UpdatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_CartItems] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_CartItems_Carts] FOREIGN KEY ([CartId]) REFERENCES [cart].[Carts] ([Id]) ON DELETE CASCADE,
        CONSTRAINT [FK_CartItems_Variants] FOREIGN KEY ([VariantId]) REFERENCES [catalog].[ProductVariants] ([Id]),
        CONSTRAINT [UQ_CartItems_CartVariant] UNIQUE NONCLUSTERED ([CartId] ASC, [VariantId] ASC),
        CONSTRAINT [CK_CartItems_Qty] CHECK ([Qty] BETWEEN 1 AND 100)
    );
    PRINT N'Created [cart].[CartItems]';
END
GO

-- Tables/cart/Wishlists.sql
-- One wishlist per customer (Release 1). Items live in cart.WishlistItems.
IF OBJECT_ID(N'[cart].[Wishlists]', N'U') IS NULL
BEGIN
    CREATE TABLE [cart].[Wishlists]
    (
        [Id]        BIGINT        IDENTITY (1, 1) NOT NULL,
        [UserId]    BIGINT        NOT NULL,
        [CreatedAt] DATETIME2 (3) NOT NULL CONSTRAINT [DF_Wishlists_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_Wishlists] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_Wishlists_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [UQ_Wishlists_User] UNIQUE NONCLUSTERED ([UserId] ASC)
    );
    PRINT N'Created [cart].[Wishlists]';
END
GO

-- Tables/cart/WishlistItems.sql
-- (link) A product saved to a wishlist.
IF OBJECT_ID(N'[cart].[WishlistItems]', N'U') IS NULL
BEGIN
    CREATE TABLE [cart].[WishlistItems]
    (
        [WishlistId] BIGINT        NOT NULL,
        [ProductId]  BIGINT        NOT NULL,
        [AddedAt]    DATETIME2 (3) NOT NULL CONSTRAINT [DF_WishlistItems_AddedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_WishlistItems] PRIMARY KEY CLUSTERED ([WishlistId] ASC, [ProductId] ASC),
        CONSTRAINT [FK_WishlistItems_Wishlists] FOREIGN KEY ([WishlistId]) REFERENCES [cart].[Wishlists] ([Id]) ON DELETE CASCADE,
        CONSTRAINT [FK_WishlistItems_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id])
    );
    PRINT N'Created [cart].[WishlistItems]';
END
GO

-- Tables/cart/RecentlyViewed.sql
-- Products a signed-in customer opened recently (one row per product, ViewedAt refreshed). Only the latest 30 are kept.
IF OBJECT_ID(N'[cart].[RecentlyViewed]', N'U') IS NULL
BEGIN
    CREATE TABLE [cart].[RecentlyViewed]
    (
        [UserId]    BIGINT        NOT NULL,
        [ProductId] BIGINT        NOT NULL,
        [ViewedAt]  DATETIME2 (3) NOT NULL CONSTRAINT [DF_RecentlyViewed_ViewedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_RecentlyViewed] PRIMARY KEY CLUSTERED ([UserId] ASC, [ProductId] ASC),
        CONSTRAINT [FK_RecentlyViewed_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [FK_RecentlyViewed_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id])
    );
    PRINT N'Created [cart].[RecentlyViewed]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_RecentlyViewed_UserViewedAt' AND object_id = OBJECT_ID(N'[cart].[RecentlyViewed]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_RecentlyViewed_UserViewedAt]
        ON [cart].[RecentlyViewed] ([UserId] ASC, [ViewedAt] DESC);
    PRINT N'Created index IX_RecentlyViewed_UserViewedAt';
END
GO

-- Tables/ordering/CheckoutSessions.sql
-- A priced checkout: the cart lines, address, coupon and totals at the moment the buyer reached the summary step.
-- The order is placed from this snapshot, so the price shown is the price charged. Stock for the lines is reserved
-- (inventory.StockReservations) until ExpiresAt.
-- SessionId is the public id used in URLs. Status: 1 = Open, 2 = PaymentPending (online payment started),
-- 3 = Completed (OrderId set), 4 = Expired, 5 = Cancelled (replaced by a newer session).
-- PricingSnapshot is the JSON of the priced lines and seller groups; ShippingAddress is the JSON address snapshot.
-- GrandTotal excludes the COD fee; for COD the order total is GrandTotal + CodFee.
IF OBJECT_ID(N'[ordering].[CheckoutSessions]', N'U') IS NULL
BEGIN
    CREATE TABLE [ordering].[CheckoutSessions]
    (
        [Id]                   BIGINT           IDENTITY (1, 1) NOT NULL,
        [SessionId]            UNIQUEIDENTIFIER NOT NULL,
        [UserId]               BIGINT           NOT NULL,
        [PersonAddressId]      BIGINT           NOT NULL,
        [ShippingAddress]      NVARCHAR (2000)  NOT NULL,
        [CouponId]             INT              NULL,
        [CouponCode]           VARCHAR (30)     NULL,
        [PricingSnapshot]      NVARCHAR (MAX)   NOT NULL,
        [ItemCount]            INT              NOT NULL,
        [ItemsTotal]           DECIMAL (12, 2)  NOT NULL,
        [DiscountTotal]        DECIMAL (12, 2)  NOT NULL,
        [ShippingTotal]        DECIMAL (12, 2)  NOT NULL,
        [TaxTotal]             DECIMAL (12, 2)  NOT NULL,
        [GrandTotal]           DECIMAL (12, 2)  NOT NULL,
        [CodFee]               DECIMAL (12, 2)  NOT NULL,
        [IsCodAvailable]       BIT              NOT NULL,
        [CodUnavailableReason] NVARCHAR (200)   NULL,
        [Status]               TINYINT          NOT NULL CONSTRAINT [DF_CheckoutSessions_Status] DEFAULT (1),
        [PaymentMethod]        TINYINT          NULL,
        [ExpiresAt]            DATETIME2 (3)    NOT NULL,
        [OrderId]              BIGINT           NULL,
        [CreatedAt]            DATETIME2 (3)    NOT NULL CONSTRAINT [DF_CheckoutSessions_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [UpdatedAt]            DATETIME2 (3)    NULL,
        [RowVer]               ROWVERSION       NOT NULL,
        CONSTRAINT [PK_CheckoutSessions] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_CheckoutSessions_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [UQ_CheckoutSessions_SessionId] UNIQUE NONCLUSTERED ([SessionId] ASC),
        CONSTRAINT [CK_CheckoutSessions_Status] CHECK ([Status] BETWEEN 1 AND 5),
        CONSTRAINT [CK_CheckoutSessions_PaymentMethod] CHECK ([PaymentMethod] IS NULL OR [PaymentMethod] IN (1, 2)),
        CONSTRAINT [CK_CheckoutSessions_Snapshot] CHECK (ISJSON([PricingSnapshot]) = 1 AND ISJSON([ShippingAddress]) = 1),
        CONSTRAINT [CK_CheckoutSessions_Totals] CHECK ([ItemsTotal] >= 0 AND [DiscountTotal] >= 0 AND [ShippingTotal] >= 0 AND [TaxTotal] >= 0
                                                       AND [CodFee] >= 0 AND [GrandTotal] = [ItemsTotal] - [DiscountTotal] + [ShippingTotal])
    );
    PRINT N'Created [ordering].[CheckoutSessions]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_CheckoutSessions_UserStatus' AND object_id = OBJECT_ID(N'[ordering].[CheckoutSessions]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_CheckoutSessions_UserStatus]
        ON [ordering].[CheckoutSessions] ([UserId] ASC, [Status] ASC);
    PRINT N'Created index IX_CheckoutSessions_UserStatus';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_CheckoutSessions_Expiry' AND object_id = OBJECT_ID(N'[ordering].[CheckoutSessions]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_CheckoutSessions_Expiry]
        ON [ordering].[CheckoutSessions] ([Status] ASC, [ExpiresAt] ASC)
        WHERE ([Status] IN (1, 2));
    PRINT N'Created index IX_CheckoutSessions_Expiry';
END
GO

-- Tables/ordering/Orders.sql
-- A buyer's order. It is split into one ordering.SellerOrders row per seller.
-- OrderNumber: "VN" + yyMMdd + daily running number (VN2611300001). One order per checkout session (CheckoutSessionId
-- is unique), which makes placement idempotent: a repeated webhook or retry returns the same order.
-- Status (summary of the seller orders): see ordering.OrderItems. PaymentMethod: 1 = COD, 2 = Online.
-- PaymentStatus: 1 = Pending (COD, collected on delivery), 2 = Paid, 3 = Refunded, 4 = PartiallyRefunded.
-- Amounts: prices include GST. GrandTotal = ItemsTotal - DiscountTotal + ShippingTotal + CodFee. TaxTotal is the
-- GST contained in the item amounts (for information and invoices).
-- Buyer* columns are a snapshot of the buyer's contact details when the order was placed.
IF OBJECT_ID(N'[ordering].[Orders]', N'U') IS NULL
BEGIN
    CREATE TABLE [ordering].[Orders]
    (
        [Id]                BIGINT           IDENTITY (1, 1) NOT NULL,
        [OrderNumber]       VARCHAR (16)     NOT NULL,
        [CheckoutSessionId] UNIQUEIDENTIFIER NOT NULL,
        [UserId]            BIGINT           NOT NULL,
        [Status]            TINYINT          NOT NULL CONSTRAINT [DF_Orders_Status] DEFAULT (1),
        [PaymentMethod]     TINYINT          NOT NULL,
        [PaymentStatus]     TINYINT          NOT NULL,
        [ItemCount]         INT              NOT NULL,
        [ItemsTotal]        DECIMAL (12, 2)  NOT NULL,
        [DiscountTotal]     DECIMAL (12, 2)  NOT NULL,
        [ShippingTotal]     DECIMAL (12, 2)  NOT NULL,
        [TaxTotal]          DECIMAL (12, 2)  NOT NULL,
        [CodFee]            DECIMAL (12, 2)  NOT NULL,
        [GrandTotal]        DECIMAL (12, 2)  NOT NULL,
        [CurrencyCode]      CHAR (3)         NOT NULL CONSTRAINT [DF_Orders_CurrencyCode] DEFAULT ('INR'),
        [CouponCode]        VARCHAR (30)     NULL,
        [BuyerName]         NVARCHAR (150)   NOT NULL,
        [BuyerMobile]       VARCHAR (16)     NOT NULL,
        [BuyerEmail]        NVARCHAR (256)   NULL,
        [PlacedAt]          DATETIME2 (3)    NOT NULL,
        [PaidAt]            DATETIME2 (3)    NULL,
        [CreatedAt]         DATETIME2 (3)    NOT NULL CONSTRAINT [DF_Orders_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [UpdatedAt]         DATETIME2 (3)    NULL,
        [RowVer]            ROWVERSION       NOT NULL,
        CONSTRAINT [PK_Orders] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_Orders_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [UQ_Orders_OrderNumber] UNIQUE NONCLUSTERED ([OrderNumber] ASC),
        CONSTRAINT [UQ_Orders_CheckoutSessionId] UNIQUE NONCLUSTERED ([CheckoutSessionId] ASC),
        CONSTRAINT [CK_Orders_Status] CHECK ([Status] BETWEEN 1 AND 11),
        CONSTRAINT [CK_Orders_PaymentMethod] CHECK ([PaymentMethod] IN (1, 2)),
        CONSTRAINT [CK_Orders_PaymentStatus] CHECK ([PaymentStatus] BETWEEN 1 AND 4),
        CONSTRAINT [CK_Orders_Totals] CHECK ([GrandTotal] = [ItemsTotal] - [DiscountTotal] + [ShippingTotal] + [CodFee] AND [GrandTotal] >= 0)
    );
    PRINT N'Created [ordering].[Orders]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Orders_UserPlacedAt' AND object_id = OBJECT_ID(N'[ordering].[Orders]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Orders_UserPlacedAt]
        ON [ordering].[Orders] ([UserId] ASC, [PlacedAt] DESC);
    PRINT N'Created index IX_Orders_UserPlacedAt';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Orders_PlacedAt' AND object_id = OBJECT_ID(N'[ordering].[Orders]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Orders_PlacedAt]
        ON [ordering].[Orders] ([PlacedAt] DESC)
        INCLUDE ([Status], [PaymentStatus], [PaymentMethod], [GrandTotal]);
    PRINT N'Created index IX_Orders_PlacedAt';
END
GO

-- Tables/ordering/OrderAddresses.sql
-- Address snapshot for an order (copied fields, not a link to people.Addresses, so later edits do not change the order).
-- Type: 1 = Shipping, 2 = Billing (Release 1 stores the shipping address only; billing = shipping).
IF OBJECT_ID(N'[ordering].[OrderAddresses]', N'U') IS NULL
BEGIN
    CREATE TABLE [ordering].[OrderAddresses]
    (
        [Id]            BIGINT         IDENTITY (1, 1) NOT NULL,
        [OrderId]       BIGINT         NOT NULL,
        [Type]          TINYINT        NOT NULL,
        [ContactName]   NVARCHAR (150) NOT NULL,
        [ContactMobile] VARCHAR (16)   NOT NULL,
        [Line1]         NVARCHAR (200) NOT NULL,
        [Line2]         NVARCHAR (200) NULL,
        [Landmark]      NVARCHAR (100) NULL,
        [City]          NVARCHAR (100) NOT NULL,
        [StateName]     NVARCHAR (100) NOT NULL,
        [StateCode]     VARCHAR (5)    NOT NULL,
        [Pincode]       CHAR (6)       NOT NULL,
        [CountryCode]   CHAR (2)       NOT NULL CONSTRAINT [DF_OrderAddresses_CountryCode] DEFAULT ('IN'),
        CONSTRAINT [PK_OrderAddresses] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_OrderAddresses_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
        CONSTRAINT [UQ_OrderAddresses_OrderType] UNIQUE NONCLUSTERED ([OrderId] ASC, [Type] ASC),
        CONSTRAINT [CK_OrderAddresses_Type] CHECK ([Type] IN (1, 2))
    );
    PRINT N'Created [ordering].[OrderAddresses]';
END
GO

-- Tables/ordering/SellerOrders.sql
-- The part of an order fulfilled by one seller (one per seller in the order). SubOrderNumber = OrderNumber + "-" + n.
-- Status: see ordering.OrderItems. Total = ItemsTotal - DiscountTotal + ShippingFee.
-- DiscountTotal is split by who funds it: PlatformDiscount (VIENTO coupon) and SellerDiscount (seller coupon).
-- Commission, Tcs and NetPayable are filled in by Finance (Phase 7) and stay NULL until then.
IF OBJECT_ID(N'[ordering].[SellerOrders]', N'U') IS NULL
BEGIN
    CREATE TABLE [ordering].[SellerOrders]
    (
        [Id]               BIGINT          IDENTITY (1, 1) NOT NULL,
        [OrderId]          BIGINT          NOT NULL,
        [SellerId]         BIGINT          NOT NULL,
        [SubOrderNumber]   VARCHAR (20)    NOT NULL,
        [Status]           TINYINT         NOT NULL CONSTRAINT [DF_SellerOrders_Status] DEFAULT (1),
        [ItemCount]        INT             NOT NULL,
        [ItemsTotal]       DECIMAL (12, 2) NOT NULL,
        [DiscountTotal]    DECIMAL (12, 2) NOT NULL,
        [PlatformDiscount] DECIMAL (12, 2) NOT NULL,
        [SellerDiscount]   DECIMAL (12, 2) NOT NULL,
        [ShippingFee]      DECIMAL (12, 2) NOT NULL,
        [TaxTotal]         DECIMAL (12, 2) NOT NULL,
        [Total]            DECIMAL (12, 2) NOT NULL,
        [Commission]       DECIMAL (12, 2) NULL,
        [Tcs]              DECIMAL (12, 2) NULL,
        [NetPayable]       DECIMAL (12, 2) NULL,
        [CreatedAt]        DATETIME2 (3)   NOT NULL CONSTRAINT [DF_SellerOrders_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [UpdatedAt]        DATETIME2 (3)   NULL,
        [RowVer]           ROWVERSION      NOT NULL,
        CONSTRAINT [PK_SellerOrders] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_SellerOrders_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
        CONSTRAINT [FK_SellerOrders_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [UQ_SellerOrders_SubOrderNumber] UNIQUE NONCLUSTERED ([SubOrderNumber] ASC),
        CONSTRAINT [UQ_SellerOrders_OrderSeller] UNIQUE NONCLUSTERED ([OrderId] ASC, [SellerId] ASC),
        CONSTRAINT [CK_SellerOrders_Status] CHECK ([Status] BETWEEN 1 AND 11),
        CONSTRAINT [CK_SellerOrders_Totals] CHECK ([DiscountTotal] = [PlatformDiscount] + [SellerDiscount]
                                                   AND [Total] = [ItemsTotal] - [DiscountTotal] + [ShippingFee] AND [Total] >= 0)
    );
    PRINT N'Created [ordering].[SellerOrders]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SellerOrders_SellerCreatedAt' AND object_id = OBJECT_ID(N'[ordering].[SellerOrders]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_SellerOrders_SellerCreatedAt]
        ON [ordering].[SellerOrders] ([SellerId] ASC, [CreatedAt] DESC)
        INCLUDE ([Status], [Total]);
    PRINT N'Created index IX_SellerOrders_SellerCreatedAt';
END
GO

-- Tables/ordering/OrderItems.sql
-- An order line, with a snapshot of the product as it was sold (name, SKU, image, HSN, GST rate, prices).
-- Status (also used by SellerOrders and Orders): 1 = Placed, 2 = Confirmed, 3 = Packed, 4 = ReadyToShip, 5 = Shipped,
-- 6 = OutForDelivery, 7 = Delivered, 8 = Cancelled, 9 = ReturnRequested, 10 = Returned, 11 = RTO (returned to origin).
-- Only Placed is used in Phase 4; Phase 5 adds fulfilment, cancellation and returns.
-- LineTotal = UnitPrice * Qty - Discount (GST inclusive). TaxAmount = GST contained in LineTotal.
IF OBJECT_ID(N'[ordering].[OrderItems]', N'U') IS NULL
BEGIN
    CREATE TABLE [ordering].[OrderItems]
    (
        [Id]               BIGINT          IDENTITY (1, 1) NOT NULL,
        [OrderId]          BIGINT          NOT NULL,
        [SellerOrderId]    BIGINT          NOT NULL,
        [VariantId]        BIGINT          NOT NULL,
        [ProductId]        BIGINT          NOT NULL,
        [ProductName]      NVARCHAR (200)  NOT NULL,
        [ProductSlug]      VARCHAR (160)   NULL,
        [VariantText]      NVARCHAR (120)  NULL,
        [Sku]              VARCHAR (40)    NOT NULL,
        [ImageUrl]         NVARCHAR (500)  NULL,
        [HsnCode]          VARCHAR (8)     NULL,
        [GstRate]          DECIMAL (5, 2)  NOT NULL,
        [Mrp]              DECIMAL (12, 2) NOT NULL,
        [UnitPrice]        DECIMAL (12, 2) NOT NULL,
        [Qty]              INT             NOT NULL,
        [Discount]         DECIMAL (12, 2) NOT NULL,
        [TaxAmount]        DECIMAL (12, 2) NOT NULL,
        [LineTotal]        DECIMAL (12, 2) NOT NULL,
        [ReturnPolicyDays] TINYINT         NOT NULL,
        [Status]           TINYINT         NOT NULL CONSTRAINT [DF_OrderItems_Status] DEFAULT (1),
        [CreatedAt]        DATETIME2 (3)   NOT NULL CONSTRAINT [DF_OrderItems_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [UpdatedAt]        DATETIME2 (3)   NULL,
        CONSTRAINT [PK_OrderItems] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_OrderItems_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
        CONSTRAINT [FK_OrderItems_SellerOrders] FOREIGN KEY ([SellerOrderId]) REFERENCES [ordering].[SellerOrders] ([Id]),
        CONSTRAINT [FK_OrderItems_Variants] FOREIGN KEY ([VariantId]) REFERENCES [catalog].[ProductVariants] ([Id]),
        CONSTRAINT [CK_OrderItems_Status] CHECK ([Status] BETWEEN 1 AND 11),
        CONSTRAINT [CK_OrderItems_Qty] CHECK ([Qty] > 0),
        CONSTRAINT [CK_OrderItems_Amounts] CHECK ([UnitPrice] > 0 AND [Mrp] >= [UnitPrice] AND [Discount] >= 0 AND [TaxAmount] >= 0
                                                  AND [LineTotal] = [UnitPrice] * [Qty] - [Discount] AND [LineTotal] >= 0)
    );
    PRINT N'Created [ordering].[OrderItems]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_OrderItems_Order' AND object_id = OBJECT_ID(N'[ordering].[OrderItems]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_OrderItems_Order]
        ON [ordering].[OrderItems] ([OrderId] ASC);
    PRINT N'Created index IX_OrderItems_Order';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_OrderItems_SellerOrder' AND object_id = OBJECT_ID(N'[ordering].[OrderItems]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_OrderItems_SellerOrder]
        ON [ordering].[OrderItems] ([SellerOrderId] ASC);
    PRINT N'Created index IX_OrderItems_SellerOrder';
END
GO

-- Tables/ordering/OrderStatusHistory.sql
-- Every status change of an order, a seller order or an item (whichever ids are set).
IF OBJECT_ID(N'[ordering].[OrderStatusHistory]', N'U') IS NULL
BEGIN
    CREATE TABLE [ordering].[OrderStatusHistory]
    (
        [Id]            BIGINT         IDENTITY (1, 1) NOT NULL,
        [OrderId]       BIGINT         NOT NULL,
        [SellerOrderId] BIGINT         NULL,
        [OrderItemId]   BIGINT         NULL,
        [FromStatus]    TINYINT        NULL,
        [ToStatus]      TINYINT        NOT NULL,
        [Note]          NVARCHAR (500) NULL,
        [ByUserId]      BIGINT         NULL,
        [At]            DATETIME2 (3)  NOT NULL CONSTRAINT [DF_OrderStatusHistory_At] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_OrderStatusHistory] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_OrderStatusHistory_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
        CONSTRAINT [FK_OrderStatusHistory_SellerOrders] FOREIGN KEY ([SellerOrderId]) REFERENCES [ordering].[SellerOrders] ([Id]),
        CONSTRAINT [FK_OrderStatusHistory_OrderItems] FOREIGN KEY ([OrderItemId]) REFERENCES [ordering].[OrderItems] ([Id]),
        CONSTRAINT [CK_OrderStatusHistory_ToStatus] CHECK ([ToStatus] BETWEEN 1 AND 11)
    );
    PRINT N'Created [ordering].[OrderStatusHistory]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_OrderStatusHistory_Order' AND object_id = OBJECT_ID(N'[ordering].[OrderStatusHistory]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_OrderStatusHistory_Order]
        ON [ordering].[OrderStatusHistory] ([OrderId] ASC, [At] ASC);
    PRINT N'Created index IX_OrderStatusHistory_Order';
END
GO

-- Tables/ordering/OrderNumberCounters.sql
-- Daily running number for OrderNumber (VN + yyMMdd + 0001). Updated under a lock by usp_Order_Place.
IF OBJECT_ID(N'[ordering].[OrderNumberCounters]', N'U') IS NULL
BEGIN
    CREATE TABLE [ordering].[OrderNumberCounters]
    (
        [Day]        DATE NOT NULL,
        [LastNumber] INT  NOT NULL,
        CONSTRAINT [PK_OrderNumberCounters] PRIMARY KEY CLUSTERED ([Day] ASC)
    );
    PRINT N'Created [ordering].[OrderNumberCounters]';
END
GO

-- Tables/promotions/Coupons.sql
-- Discount coupons. Type: 1 = Flat (Value rupees off), 2 = Percent (Value % off, capped by MaxDiscount),
-- 3 = FreeShipping (shipping waived on the seller orders the coupon applies to; Value = 0).
-- FundedBy: 1 = Platform (VIENTO pays the discount), 2 = Seller (SellerId pays; applies only to that seller's items).
-- Scope (optional, all must match when set): promotions.CouponCategories, CouponProducts, CouponSellers.
-- MinOrderValue is checked against the eligible items' total. UsedCount is kept by usp_CouponUsage_Record (with a lock)
-- so TotalLimit cannot be exceeded by parallel COD orders. IsPublic = 1 lists the coupon under "Available offers".
IF OBJECT_ID(N'[promotions].[Coupons]', N'U') IS NULL
BEGIN
    CREATE TABLE [promotions].[Coupons]
    (
        [Id]            INT             IDENTITY (1, 1) NOT NULL,
        [Code]          VARCHAR (30)    NOT NULL,
        [Title]         NVARCHAR (100)  NOT NULL,
        [Description]   NVARCHAR (300)  NULL,
        [Type]          TINYINT         NOT NULL,
        [Value]         DECIMAL (12, 2) NOT NULL,
        [MaxDiscount]   DECIMAL (12, 2) NULL,
        [MinOrderValue] DECIMAL (12, 2) NOT NULL CONSTRAINT [DF_Coupons_MinOrderValue] DEFAULT (0),
        [StartsAt]      DATETIME2 (3)   NOT NULL,
        [EndsAt]        DATETIME2 (3)   NULL,
        [TotalLimit]    INT             NULL,
        [PerUserLimit]  INT             NULL,
        [UsedCount]     INT             NOT NULL CONSTRAINT [DF_Coupons_UsedCount] DEFAULT (0),
        [FundedBy]      TINYINT         NOT NULL CONSTRAINT [DF_Coupons_FundedBy] DEFAULT (1),
        [SellerId]      BIGINT          NULL,
        [IsPublic]      BIT             NOT NULL CONSTRAINT [DF_Coupons_IsPublic] DEFAULT (1),
        [IsActive]      BIT             NOT NULL CONSTRAINT [DF_Coupons_IsActive] DEFAULT (1),
        [CreatedAt]     DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Coupons_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy]     BIGINT          NULL,
        [UpdatedAt]     DATETIME2 (3)   NULL,
        [UpdatedBy]     BIGINT          NULL,
        [RowVer]        ROWVERSION      NOT NULL,
        CONSTRAINT [PK_Coupons] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_Coupons_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [UQ_Coupons_Code] UNIQUE NONCLUSTERED ([Code] ASC),
        CONSTRAINT [CK_Coupons_Code] CHECK (LEN([Code]) BETWEEN 3 AND 30 AND [Code] NOT LIKE '%[^A-Z0-9_-]%'),
        CONSTRAINT [CK_Coupons_Type] CHECK ([Type] BETWEEN 1 AND 3),
        CONSTRAINT [CK_Coupons_Value] CHECK (([Type] = 1 AND [Value] > 0) OR ([Type] = 2 AND [Value] > 0 AND [Value] <= 90) OR ([Type] = 3 AND [Value] = 0)),
        CONSTRAINT [CK_Coupons_MaxDiscount] CHECK ([MaxDiscount] IS NULL OR [MaxDiscount] > 0),
        CONSTRAINT [CK_Coupons_MinOrderValue] CHECK ([MinOrderValue] >= 0),
        CONSTRAINT [CK_Coupons_Dates] CHECK ([EndsAt] IS NULL OR [EndsAt] > [StartsAt]),
        CONSTRAINT [CK_Coupons_Limits] CHECK (([TotalLimit] IS NULL OR [TotalLimit] > 0) AND ([PerUserLimit] IS NULL OR [PerUserLimit] > 0)),
        CONSTRAINT [CK_Coupons_Funding] CHECK (([FundedBy] = 1 AND [SellerId] IS NULL) OR ([FundedBy] = 2 AND [SellerId] IS NOT NULL))
    );
    PRINT N'Created [promotions].[Coupons]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Coupons_Seller' AND object_id = OBJECT_ID(N'[promotions].[Coupons]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Coupons_Seller]
        ON [promotions].[Coupons] ([SellerId] ASC)
        INCLUDE ([IsActive], [StartsAt], [EndsAt])
        WHERE ([SellerId] IS NOT NULL);
    PRINT N'Created index IX_Coupons_Seller';
END
GO

-- Tables/promotions/CouponCategories.sql
-- (link) Limits a coupon to products in these categories (including their sub-categories).
IF OBJECT_ID(N'[promotions].[CouponCategories]', N'U') IS NULL
BEGIN
    CREATE TABLE [promotions].[CouponCategories]
    (
        [CouponId]   INT NOT NULL,
        [CategoryId] INT NOT NULL,
        CONSTRAINT [PK_CouponCategories] PRIMARY KEY CLUSTERED ([CouponId] ASC, [CategoryId] ASC),
        CONSTRAINT [FK_CouponCategories_Coupons] FOREIGN KEY ([CouponId]) REFERENCES [promotions].[Coupons] ([Id]) ON DELETE CASCADE,
        CONSTRAINT [FK_CouponCategories_Categories] FOREIGN KEY ([CategoryId]) REFERENCES [catalog].[Categories] ([Id])
    );
    PRINT N'Created [promotions].[CouponCategories]';
END
GO

-- Tables/promotions/CouponProducts.sql
-- (link) Limits a coupon to these products.
IF OBJECT_ID(N'[promotions].[CouponProducts]', N'U') IS NULL
BEGIN
    CREATE TABLE [promotions].[CouponProducts]
    (
        [CouponId]  INT    NOT NULL,
        [ProductId] BIGINT NOT NULL,
        CONSTRAINT [PK_CouponProducts] PRIMARY KEY CLUSTERED ([CouponId] ASC, [ProductId] ASC),
        CONSTRAINT [FK_CouponProducts_Coupons] FOREIGN KEY ([CouponId]) REFERENCES [promotions].[Coupons] ([Id]) ON DELETE CASCADE,
        CONSTRAINT [FK_CouponProducts_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id])
    );
    PRINT N'Created [promotions].[CouponProducts]';
END
GO

-- Tables/promotions/CouponSellers.sql
-- (link) Limits a platform coupon to items sold by these sellers.
IF OBJECT_ID(N'[promotions].[CouponSellers]', N'U') IS NULL
BEGIN
    CREATE TABLE [promotions].[CouponSellers]
    (
        [CouponId] INT    NOT NULL,
        [SellerId] BIGINT NOT NULL,
        CONSTRAINT [PK_CouponSellers] PRIMARY KEY CLUSTERED ([CouponId] ASC, [SellerId] ASC),
        CONSTRAINT [FK_CouponSellers_Coupons] FOREIGN KEY ([CouponId]) REFERENCES [promotions].[Coupons] ([Id]) ON DELETE CASCADE,
        CONSTRAINT [FK_CouponSellers_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id])
    );
    PRINT N'Created [promotions].[CouponSellers]';
END
GO

-- Tables/promotions/CouponUsages.sql
-- One row per order that used a coupon. DiscountAmount includes waived shipping for free-shipping coupons.
-- IsReversed is set when the whole order is cancelled (Phase 5), so the use no longer counts against the limits.
IF OBJECT_ID(N'[promotions].[CouponUsages]', N'U') IS NULL
BEGIN
    CREATE TABLE [promotions].[CouponUsages]
    (
        [Id]             BIGINT          IDENTITY (1, 1) NOT NULL,
        [CouponId]       INT             NOT NULL,
        [UserId]         BIGINT          NOT NULL,
        [OrderId]        BIGINT          NOT NULL,
        [DiscountAmount] DECIMAL (12, 2) NOT NULL,
        [IsReversed]     BIT             NOT NULL CONSTRAINT [DF_CouponUsages_IsReversed] DEFAULT (0),
        [UsedAt]         DATETIME2 (3)   NOT NULL CONSTRAINT [DF_CouponUsages_UsedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_CouponUsages] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_CouponUsages_Coupons] FOREIGN KEY ([CouponId]) REFERENCES [promotions].[Coupons] ([Id]),
        CONSTRAINT [FK_CouponUsages_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [FK_CouponUsages_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
        CONSTRAINT [UQ_CouponUsages_CouponOrder] UNIQUE NONCLUSTERED ([CouponId] ASC, [OrderId] ASC),
        CONSTRAINT [CK_CouponUsages_Amount] CHECK ([DiscountAmount] >= 0)
    );
    PRINT N'Created [promotions].[CouponUsages]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_CouponUsages_CouponUser' AND object_id = OBJECT_ID(N'[promotions].[CouponUsages]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_CouponUsages_CouponUser]
        ON [promotions].[CouponUsages] ([CouponId] ASC, [UserId] ASC)
        WHERE ([IsReversed] = 0);
    PRINT N'Created index IX_CouponUsages_CouponUser';
END
GO

-- Tables/payments/PaymentIntents.sql
-- An online payment for one checkout session (one intent per session; the buyer can retry on the same gateway order).
-- IntentId is the public id. Gateway: 'razorpay' or 'simulated' (development). Amount is in rupees.
-- Status: 1 = Created (waiting for payment), 2 = Paid (order placed, OrderId set), 3 = Failed (gave up),
--         4 = Expired, 5 = PaidNotPlaced (money captured but the order could not be placed, e.g. stock ran out after the
--         reservation expired; needs a refund by the admin).
-- IdempotencyKey = the checkout session id, so starting payment twice reuses the same gateway order.
IF OBJECT_ID(N'[payments].[PaymentIntents]', N'U') IS NULL
BEGIN
    CREATE TABLE [payments].[PaymentIntents]
    (
        [Id]                BIGINT           IDENTITY (1, 1) NOT NULL,
        [IntentId]          UNIQUEIDENTIFIER NOT NULL,
        [CheckoutSessionId] UNIQUEIDENTIFIER NOT NULL,
        [UserId]            BIGINT           NOT NULL,
        [OrderId]           BIGINT           NULL,
        [Gateway]           VARCHAR (20)     NOT NULL,
        [GatewayOrderId]    VARCHAR (64)     NULL,
        [Amount]            DECIMAL (12, 2)  NOT NULL,
        [CurrencyCode]      CHAR (3)         NOT NULL CONSTRAINT [DF_PaymentIntents_CurrencyCode] DEFAULT ('INR'),
        [Status]            TINYINT          NOT NULL CONSTRAINT [DF_PaymentIntents_Status] DEFAULT (1),
        [IdempotencyKey]    VARCHAR (64)     NOT NULL,
        [LastError]         NVARCHAR (500)   NULL,
        [PaidAt]            DATETIME2 (3)    NULL,
        [CreatedAt]         DATETIME2 (3)    NOT NULL CONSTRAINT [DF_PaymentIntents_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [UpdatedAt]         DATETIME2 (3)    NULL,
        [RowVer]            ROWVERSION       NOT NULL,
        CONSTRAINT [PK_PaymentIntents] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_PaymentIntents_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [FK_PaymentIntents_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
        CONSTRAINT [UQ_PaymentIntents_IntentId] UNIQUE NONCLUSTERED ([IntentId] ASC),
        CONSTRAINT [UQ_PaymentIntents_IdempotencyKey] UNIQUE NONCLUSTERED ([IdempotencyKey] ASC),
        CONSTRAINT [CK_PaymentIntents_Status] CHECK ([Status] BETWEEN 1 AND 5),
        CONSTRAINT [CK_PaymentIntents_Amount] CHECK ([Amount] > 0)
    );
    PRINT N'Created [payments].[PaymentIntents]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_PaymentIntents_GatewayOrder' AND object_id = OBJECT_ID(N'[payments].[PaymentIntents]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_PaymentIntents_GatewayOrder]
        ON [payments].[PaymentIntents] ([Gateway] ASC, [GatewayOrderId] ASC)
        WHERE ([GatewayOrderId] IS NOT NULL);
    PRINT N'Created index UX_PaymentIntents_GatewayOrder';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PaymentIntents_Pending' AND object_id = OBJECT_ID(N'[payments].[PaymentIntents]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_PaymentIntents_Pending]
        ON [payments].[PaymentIntents] ([Status] ASC, [CreatedAt] ASC)
        WHERE ([Status] = 1);
    PRINT N'Created index IX_PaymentIntents_Pending';
END
GO

-- Tables/payments/PaymentTransactions.sql
-- Each payment attempt reported by the gateway for an intent (a buyer may fail once and succeed on retry).
-- Method: upi, card, netbanking, wallet, emi, paylater (as reported by the gateway).
-- Status: 1 = Authorized, 2 = Captured, 3 = Failed. RawResponse keeps the gateway's payment entity (JSON) for support.
IF OBJECT_ID(N'[payments].[PaymentTransactions]', N'U') IS NULL
BEGIN
    CREATE TABLE [payments].[PaymentTransactions]
    (
        [Id]               BIGINT          IDENTITY (1, 1) NOT NULL,
        [IntentId]         BIGINT          NOT NULL,
        [GatewayPaymentId] VARCHAR (64)    NOT NULL,
        [Method]           VARCHAR (20)    NULL,
        [Amount]           DECIMAL (12, 2) NOT NULL,
        [Status]           TINYINT         NOT NULL,
        [ErrorCode]        VARCHAR (60)    NULL,
        [ErrorDescription] NVARCHAR (500)  NULL,
        [RawResponse]      NVARCHAR (MAX)  NULL,
        [CreatedAt]        DATETIME2 (3)   NOT NULL CONSTRAINT [DF_PaymentTransactions_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [UpdatedAt]        DATETIME2 (3)   NULL,
        CONSTRAINT [PK_PaymentTransactions] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_PaymentTransactions_Intents] FOREIGN KEY ([IntentId]) REFERENCES [payments].[PaymentIntents] ([Id]),
        CONSTRAINT [UQ_PaymentTransactions_Payment] UNIQUE NONCLUSTERED ([IntentId] ASC, [GatewayPaymentId] ASC),
        CONSTRAINT [CK_PaymentTransactions_Status] CHECK ([Status] BETWEEN 1 AND 3),
        CONSTRAINT [CK_PaymentTransactions_Amount] CHECK ([Amount] >= 0)
    );
    PRINT N'Created [payments].[PaymentTransactions]';
END
GO

-- Tables/payments/WebhookEvents.sql
-- Gateway webhooks received with a valid signature. (Gateway, EventId) is unique, so a replayed webhook is recognised
-- and not processed twice. An event that failed processing (ProcessedAt NULL) is processed again on redelivery.
IF OBJECT_ID(N'[payments].[WebhookEvents]', N'U') IS NULL
BEGIN
    CREATE TABLE [payments].[WebhookEvents]
    (
        [Id]          BIGINT         IDENTITY (1, 1) NOT NULL,
        [Gateway]     VARCHAR (20)   NOT NULL,
        [EventId]     VARCHAR (100)  NOT NULL,
        [EventType]   VARCHAR (60)   NOT NULL,
        [Payload]     NVARCHAR (MAX) NOT NULL,
        [ReceivedAt]  DATETIME2 (3)  NOT NULL CONSTRAINT [DF_WebhookEvents_ReceivedAt] DEFAULT (SYSUTCDATETIME()),
        [Deliveries]  INT            NOT NULL CONSTRAINT [DF_WebhookEvents_Deliveries] DEFAULT (1),
        [ProcessedAt] DATETIME2 (3)  NULL,
        [Result]      NVARCHAR (500) NULL,
        CONSTRAINT [PK_WebhookEvents] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [UQ_WebhookEvents_GatewayEvent] UNIQUE NONCLUSTERED ([Gateway] ASC, [EventId] ASC)
    );
    PRINT N'Created [payments].[WebhookEvents]';
END
GO

-- Tables/inventory/StockReservations.sql
-- Stock held for a checkout session so two buyers cannot pay for the last unit. While Active, the quantity is counted
-- in inventory.Stock.Reserved. Status: 1 = Active, 2 = Committed (order placed, stock deducted), 3 = Released
-- (checkout replaced or cancelled), 4 = Expired (released by the expiry job after ExpiresAt).
IF OBJECT_ID(N'[inventory].[StockReservations]', N'U') IS NULL
BEGIN
    CREATE TABLE [inventory].[StockReservations]
    (
        [Id]                BIGINT           IDENTITY (1, 1) NOT NULL,
        [VariantId]         BIGINT           NOT NULL,
        [Qty]               INT              NOT NULL,
        [CheckoutSessionId] UNIQUEIDENTIFIER NOT NULL,
        [ExpiresAt]         DATETIME2 (3)    NOT NULL,
        [Status]            TINYINT          NOT NULL CONSTRAINT [DF_StockReservations_Status] DEFAULT (1),
        [CreatedAt]         DATETIME2 (3)    NOT NULL CONSTRAINT [DF_StockReservations_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [UpdatedAt]         DATETIME2 (3)    NULL,
        CONSTRAINT [PK_StockReservations] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_StockReservations_Stock] FOREIGN KEY ([VariantId]) REFERENCES [inventory].[Stock] ([VariantId]),
        CONSTRAINT [UQ_StockReservations_SessionVariant] UNIQUE NONCLUSTERED ([CheckoutSessionId] ASC, [VariantId] ASC),
        CONSTRAINT [CK_StockReservations_Qty] CHECK ([Qty] > 0),
        CONSTRAINT [CK_StockReservations_Status] CHECK ([Status] BETWEEN 1 AND 4)
    );
    PRINT N'Created [inventory].[StockReservations]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_StockReservations_ActiveExpiry' AND object_id = OBJECT_ID(N'[inventory].[StockReservations]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_StockReservations_ActiveExpiry]
        ON [inventory].[StockReservations] ([ExpiresAt] ASC)
        INCLUDE ([VariantId], [Qty])
        WHERE ([Status] = 1);
    PRINT N'Created index IX_StockReservations_ActiveExpiry';
END
GO

PRINT N'--- Table types ---';
GO

-- Types/inventory/StockQtyTvp.sql
-- Variant quantities to reserve, commit or remove (checkout and order placement). One row per variant.
IF TYPE_ID(N'[inventory].[StockQtyTvp]') IS NULL
BEGIN
    CREATE TYPE [inventory].[StockQtyTvp] AS TABLE
    (
        [VariantId] BIGINT NOT NULL,
        [Qty]       INT    NOT NULL,
        PRIMARY KEY ([VariantId])
    );
    PRINT N'Created type [inventory].[StockQtyTvp]';
END
GO

-- Types/ordering/OrderItemTvp.sql
-- Priced order lines sent to usp_Order_Place (from the checkout session snapshot). SellerId links each line to its
-- seller order (ordering.SellerOrderTvp).
IF TYPE_ID(N'[ordering].[OrderItemTvp]') IS NULL
BEGIN
    CREATE TYPE [ordering].[OrderItemTvp] AS TABLE
    (
        [RowKey]           INT             NOT NULL,
        [SellerId]         BIGINT          NOT NULL,
        [VariantId]        BIGINT          NOT NULL,
        [ProductId]        BIGINT          NOT NULL,
        [ProductName]      NVARCHAR (200)  NOT NULL,
        [ProductSlug]      VARCHAR (160)   NULL,
        [VariantText]      NVARCHAR (120)  NULL,
        [Sku]              VARCHAR (40)    NOT NULL,
        [ImageUrl]         NVARCHAR (500)  NULL,
        [HsnCode]          VARCHAR (8)     NULL,
        [GstRate]          DECIMAL (5, 2)  NOT NULL,
        [Mrp]              DECIMAL (12, 2) NOT NULL,
        [UnitPrice]        DECIMAL (12, 2) NOT NULL,
        [Qty]              INT             NOT NULL,
        [Discount]         DECIMAL (12, 2) NOT NULL,
        [TaxAmount]        DECIMAL (12, 2) NOT NULL,
        [LineTotal]        DECIMAL (12, 2) NOT NULL,
        [ReturnPolicyDays] TINYINT         NOT NULL,
        PRIMARY KEY ([RowKey])
    );
    PRINT N'Created type [ordering].[OrderItemTvp]';
END
GO

-- Types/ordering/SellerOrderTvp.sql
-- Per-seller totals sent to usp_Order_Place. Sequence numbers the sub-orders (OrderNumber-1, -2 ...).
IF TYPE_ID(N'[ordering].[SellerOrderTvp]') IS NULL
BEGIN
    CREATE TYPE [ordering].[SellerOrderTvp] AS TABLE
    (
        [SellerId]         BIGINT          NOT NULL,
        [Sequence]         INT             NOT NULL,
        [ItemCount]        INT             NOT NULL,
        [ItemsTotal]       DECIMAL (12, 2) NOT NULL,
        [PlatformDiscount] DECIMAL (12, 2) NOT NULL,
        [SellerDiscount]   DECIMAL (12, 2) NOT NULL,
        [ShippingFee]      DECIMAL (12, 2) NOT NULL,
        [TaxTotal]         DECIMAL (12, 2) NOT NULL,
        PRIMARY KEY ([SellerId])
    );
    PRINT N'Created type [ordering].[SellerOrderTvp]';
END
GO

PRINT N'--- Stored procedures ---';
GO

-- Stored Procedures/cart/usp_Cart_AddItem.sql
-- Adds a quantity of a variant to the cart, creating the cart if needed.
-- Signed in: @UserId. Guest: @UserId NULL and @GuestToken (a new guest cart is created, with a new token, when the
-- token is missing or unknown). Returns the cart's GuestToken (NULL for a user cart).
-- A line that was saved for later is moved back to the cart. The caller has already checked that the variant can be
-- bought and that the new quantity is in stock; this procedure enforces the per-line and per-cart limits.
CREATE OR ALTER PROCEDURE [cart].[usp_Cart_AddItem]
    @UserId        BIGINT           = NULL,
    @GuestToken    UNIQUEIDENTIFIER = NULL,
    @VariantId     BIGINT,
    @Qty           INT,
    @MaxQtyPerLine INT              = 10,
    @MaxLines      INT              = 50
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @Qty < 1
        THROW 56400, N'Cart.InvalidQuantity|Quantity must be at least 1.', 1;

    BEGIN TRAN;

    DECLARE @CartId BIGINT, @Token UNIQUEIDENTIFIER;

    IF @UserId IS NOT NULL
    BEGIN
        SELECT @CartId = [Id] FROM [cart].[Carts] WITH (UPDLOCK, HOLDLOCK) WHERE [UserId] = @UserId;
        IF @CartId IS NULL
        BEGIN
            INSERT INTO [cart].[Carts] ([UserId], [CreatedAt], [UpdatedAt]) VALUES (@UserId, @Now, @Now);
            SET @CartId = SCOPE_IDENTITY();
        END
    END
    ELSE
    BEGIN
        SELECT @CartId = [Id], @Token = [GuestToken] FROM [cart].[Carts] WITH (UPDLOCK, HOLDLOCK)
        WHERE [GuestToken] = @GuestToken AND @GuestToken IS NOT NULL;
        IF @CartId IS NULL
        BEGIN
            SET @Token = NEWID();
            INSERT INTO [cart].[Carts] ([GuestToken], [CreatedAt], [UpdatedAt]) VALUES (@Token, @Now, @Now);
            SET @CartId = SCOPE_IDENTITY();
        END
    END

    DECLARE @Existing INT, @WasSaved BIT;
    SELECT @Existing = [Qty], @WasSaved = [IsSavedForLater] FROM [cart].[CartItems] WITH (UPDLOCK)
    WHERE [CartId] = @CartId AND [VariantId] = @VariantId;

    -- A saved-for-later line starts again from the added quantity.
    DECLARE @NewQty INT = CASE WHEN @Existing IS NULL OR @WasSaved = 1 THEN @Qty ELSE @Existing + @Qty END;
    IF @NewQty > @MaxQtyPerLine
    BEGIN
        DECLARE @LimitMessage NVARCHAR (200) = CONCAT(N'Cart.QuantityLimit|You can buy up to ', @MaxQtyPerLine, N' units of an item in one order.');
        THROW 56409, @LimitMessage, 1;
    END

    IF @Existing IS NULL
    BEGIN
        IF (SELECT COUNT(*) FROM [cart].[CartItems] WHERE [CartId] = @CartId AND [IsSavedForLater] = 0) >= @MaxLines
        BEGIN
            DECLARE @LinesMessage NVARCHAR (200) = CONCAT(N'Cart.TooManyItems|Your cart can hold up to ', @MaxLines, N' different items.');
            THROW 56409, @LinesMessage, 1;
        END

        INSERT INTO [cart].[CartItems] ([CartId], [VariantId], [Qty], [IsSavedForLater], [AddedAt], [UpdatedAt])
        VALUES (@CartId, @VariantId, @NewQty, 0, @Now, @Now);
    END
    ELSE
        UPDATE [cart].[CartItems]
        SET [Qty] = @NewQty, [IsSavedForLater] = 0, [UpdatedAt] = @Now,
            [AddedAt] = CASE WHEN @WasSaved = 1 THEN @Now ELSE [AddedAt] END
        WHERE [CartId] = @CartId AND [VariantId] = @VariantId;

    UPDATE [cart].[Carts] SET [UpdatedAt] = @Now WHERE [Id] = @CartId;

    COMMIT;

    SELECT @Token AS [GuestToken], @NewQty AS [Qty];
END
GO

-- Stored Procedures/cart/usp_Cart_Clear.sql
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

-- Stored Procedures/cart/usp_Cart_Get.sql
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

-- Stored Procedures/cart/usp_Cart_MergeGuest.sql
-- On sign-in: moves the guest cart's lines into the user's cart and deletes the guest cart.
-- Same variant in both: quantities are added (up to @MaxQtyPerLine); the line is in the cart if it is in the cart in
-- either. The user's coupon is kept; otherwise the guest's coupon is used. Lines beyond @MaxLines are saved for later.
-- Unknown guest tokens are ignored. Returns the number of lines merged.
CREATE OR ALTER PROCEDURE [cart].[usp_Cart_MergeGuest]
    @UserId        BIGINT,
    @GuestToken    UNIQUEIDENTIFIER,
    @MaxQtyPerLine INT = 10,
    @MaxLines      INT = 50
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    DECLARE @GuestCartId BIGINT, @GuestCoupon VARCHAR (30);
    SELECT @GuestCartId = [Id], @GuestCoupon = [CouponCode] FROM [cart].[Carts] WITH (UPDLOCK, HOLDLOCK)
    WHERE [GuestToken] = @GuestToken;

    IF @GuestCartId IS NULL
    BEGIN
        COMMIT;
        SELECT 0 AS [MergedLines];
        RETURN;
    END

    DECLARE @CartId BIGINT;
    SELECT @CartId = [Id] FROM [cart].[Carts] WITH (UPDLOCK, HOLDLOCK) WHERE [UserId] = @UserId;
    IF @CartId IS NULL
    BEGIN
        INSERT INTO [cart].[Carts] ([UserId], [CreatedAt], [UpdatedAt]) VALUES (@UserId, @Now, @Now);
        SET @CartId = SCOPE_IDENTITY();
    END

    DECLARE @Merged INT = (SELECT COUNT(*) FROM [cart].[CartItems] WHERE [CartId] = @GuestCartId);

    -- Same variant in both carts.
    UPDATE u
    SET [Qty] = CASE WHEN (CASE WHEN u.[IsSavedForLater] = 1 THEN 0 ELSE u.[Qty] END) + (CASE WHEN g.[IsSavedForLater] = 1 THEN 0 ELSE g.[Qty] END) > @MaxQtyPerLine
                     THEN @MaxQtyPerLine
                     WHEN u.[IsSavedForLater] = 1 AND g.[IsSavedForLater] = 1 THEN u.[Qty]
                     ELSE (CASE WHEN u.[IsSavedForLater] = 1 THEN 0 ELSE u.[Qty] END) + (CASE WHEN g.[IsSavedForLater] = 1 THEN 0 ELSE g.[Qty] END) END,
        [IsSavedForLater] = CASE WHEN u.[IsSavedForLater] = 1 AND g.[IsSavedForLater] = 1 THEN 1 ELSE 0 END,
        [UpdatedAt] = @Now
    FROM [cart].[CartItems] u
    JOIN [cart].[CartItems] g ON g.[CartId] = @GuestCartId AND g.[VariantId] = u.[VariantId]
    WHERE u.[CartId] = @CartId;

    -- Guest-only variants.
    INSERT INTO [cart].[CartItems] ([CartId], [VariantId], [Qty], [IsSavedForLater], [AddedAt], [UpdatedAt])
    SELECT @CartId, g.[VariantId], CASE WHEN g.[Qty] > @MaxQtyPerLine THEN @MaxQtyPerLine ELSE g.[Qty] END, g.[IsSavedForLater], g.[AddedAt], @Now
    FROM [cart].[CartItems] g
    WHERE g.[CartId] = @GuestCartId
      AND NOT EXISTS (SELECT 1 FROM [cart].[CartItems] u WHERE u.[CartId] = @CartId AND u.[VariantId] = g.[VariantId]);

    -- Keep the cart within the line limit: the oldest extra lines go to "Saved for later".
    ;WITH [Active] AS
    (
        SELECT [IsSavedForLater], ROW_NUMBER() OVER (ORDER BY [AddedAt] DESC, [Id] DESC) AS [Rn]
        FROM [cart].[CartItems]
        WHERE [CartId] = @CartId AND [IsSavedForLater] = 0
    )
    UPDATE [Active] SET [IsSavedForLater] = 1 WHERE [Rn] > @MaxLines;

    UPDATE [cart].[Carts]
    SET [CouponCode] = ISNULL([CouponCode], @GuestCoupon), [UpdatedAt] = @Now
    WHERE [Id] = @CartId;

    DELETE FROM [cart].[Carts] WHERE [Id] = @GuestCartId; -- lines cascade

    COMMIT;

    SELECT @Merged AS [MergedLines];
END
GO

-- Stored Procedures/cart/usp_Cart_RemoveItem.sql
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

-- Stored Procedures/cart/usp_Cart_RemoveOrdered.sql
-- After an order is placed: takes the ordered quantities out of the user's cart (lines that reach 0 are removed)
-- and removes the coupon. Lines added to the cart after checkout started are left alone.
CREATE OR ALTER PROCEDURE [cart].[usp_Cart_RemoveOrdered]
    @UserId BIGINT,
    @Items  [inventory].[StockQtyTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @CartId BIGINT = (SELECT [Id] FROM [cart].[Carts] WHERE [UserId] = @UserId);
    IF @CartId IS NULL RETURN;

    BEGIN TRAN;

    DELETE c
    FROM [cart].[CartItems] c
    JOIN @Items i ON i.[VariantId] = c.[VariantId]
    WHERE c.[CartId] = @CartId AND c.[IsSavedForLater] = 0 AND c.[Qty] <= i.[Qty];

    UPDATE c
    SET [Qty] = c.[Qty] - i.[Qty], [UpdatedAt] = SYSUTCDATETIME()
    FROM [cart].[CartItems] c
    JOIN @Items i ON i.[VariantId] = c.[VariantId]
    WHERE c.[CartId] = @CartId AND c.[IsSavedForLater] = 0 AND c.[Qty] > i.[Qty];

    UPDATE [cart].[Carts] SET [CouponCode] = NULL, [UpdatedAt] = SYSUTCDATETIME() WHERE [Id] = @CartId;

    COMMIT;
END
GO

-- Stored Procedures/cart/usp_Cart_SetCoupon.sql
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

-- Stored Procedures/cart/usp_Cart_UpdateItem.sql
-- Changes a cart line: a new quantity (@Qty) and/or moves it to or from "Saved for later" (@IsSavedForLater).
-- NULL leaves that value as it is. Throws 56404 if the variant is not in the cart.
CREATE OR ALTER PROCEDURE [cart].[usp_Cart_UpdateItem]
    @UserId          BIGINT           = NULL,
    @GuestToken      UNIQUEIDENTIFIER = NULL,
    @VariantId       BIGINT,
    @Qty             INT              = NULL,
    @IsSavedForLater BIT              = NULL,
    @MaxQtyPerLine   INT              = 10,
    @MaxLines        INT              = 50
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @Qty IS NOT NULL AND @Qty < 1
        THROW 56400, N'Cart.InvalidQuantity|Quantity must be at least 1.', 1;
    IF @Qty IS NOT NULL AND @Qty > @MaxQtyPerLine
    BEGIN
        DECLARE @LimitMessage NVARCHAR (200) = CONCAT(N'Cart.QuantityLimit|You can buy up to ', @MaxQtyPerLine, N' units of an item in one order.');
        THROW 56409, @LimitMessage, 1;
    END

    DECLARE @CartId BIGINT =
        CASE WHEN @UserId IS NOT NULL
             THEN (SELECT [Id] FROM [cart].[Carts] WHERE [UserId] = @UserId)
             ELSE (SELECT [Id] FROM [cart].[Carts] WHERE [GuestToken] = @GuestToken AND @GuestToken IS NOT NULL)
        END;

    BEGIN TRAN;

    DECLARE @WasSaved BIT;
    SELECT @WasSaved = [IsSavedForLater] FROM [cart].[CartItems] WITH (UPDLOCK)
    WHERE [CartId] = @CartId AND [VariantId] = @VariantId;

    IF @WasSaved IS NULL
        THROW 56404, N'Cart.ItemNotFound|This item is not in your cart.', 1;

    IF @WasSaved = 1 AND @IsSavedForLater = 0
       AND (SELECT COUNT(*) FROM [cart].[CartItems] WHERE [CartId] = @CartId AND [IsSavedForLater] = 0) >= @MaxLines
    BEGIN
        DECLARE @LinesMessage NVARCHAR (200) = CONCAT(N'Cart.TooManyItems|Your cart can hold up to ', @MaxLines, N' different items.');
        THROW 56409, @LinesMessage, 1;
    END

    UPDATE [cart].[CartItems]
    SET [Qty] = ISNULL(@Qty, [Qty]),
        [IsSavedForLater] = ISNULL(@IsSavedForLater, [IsSavedForLater]),
        [UpdatedAt] = @Now
    WHERE [CartId] = @CartId AND [VariantId] = @VariantId;

    UPDATE [cart].[Carts] SET [UpdatedAt] = @Now WHERE [Id] = @CartId;

    COMMIT;
END
GO

-- Stored Procedures/cart/usp_RecentlyViewed_Add.sql
-- Records that a signed-in customer opened a product page, keeping only the latest @Keep products.
CREATE OR ALTER PROCEDURE [cart].[usp_RecentlyViewed_Add]
    @UserId    BIGINT,
    @ProductId BIGINT,
    @Keep      INT = 30
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    UPDATE [cart].[RecentlyViewed] WITH (UPDLOCK, HOLDLOCK)
    SET [ViewedAt] = @Now
    WHERE [UserId] = @UserId AND [ProductId] = @ProductId;

    IF @@ROWCOUNT = 0
        INSERT INTO [cart].[RecentlyViewed] ([UserId], [ProductId], [ViewedAt]) VALUES (@UserId, @ProductId, @Now);

    ;WITH [Old] AS
    (
        SELECT ROW_NUMBER() OVER (ORDER BY [ViewedAt] DESC) AS [Rn]
        FROM [cart].[RecentlyViewed]
        WHERE [UserId] = @UserId
    )
    DELETE FROM [Old] WHERE [Rn] > @Keep;

    COMMIT;
END
GO

-- Stored Procedures/cart/usp_RecentlyViewed_List.sql
-- The products a customer viewed most recently (newest first).
CREATE OR ALTER PROCEDURE [cart].[usp_RecentlyViewed_List]
    @UserId BIGINT,
    @Top    INT = 12
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@Top) [ProductId], [ViewedAt]
    FROM [cart].[RecentlyViewed]
    WHERE [UserId] = @UserId
    ORDER BY [ViewedAt] DESC;
END
GO

-- Stored Procedures/cart/usp_Wishlist_Add.sql
-- Adds a product to the customer's wishlist (creates the wishlist if needed). Adding it again does nothing.
CREATE OR ALTER PROCEDURE [cart].[usp_Wishlist_Add]
    @UserId    BIGINT,
    @ProductId BIGINT,
    @MaxItems  INT = 200
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @WishlistId BIGINT;
    SELECT @WishlistId = [Id] FROM [cart].[Wishlists] WITH (UPDLOCK, HOLDLOCK) WHERE [UserId] = @UserId;
    IF @WishlistId IS NULL
    BEGIN
        INSERT INTO [cart].[Wishlists] ([UserId]) VALUES (@UserId);
        SET @WishlistId = SCOPE_IDENTITY();
    END

    IF NOT EXISTS (SELECT 1 FROM [cart].[WishlistItems] WHERE [WishlistId] = @WishlistId AND [ProductId] = @ProductId)
    BEGIN
        IF (SELECT COUNT(*) FROM [cart].[WishlistItems] WHERE [WishlistId] = @WishlistId) >= @MaxItems
        BEGIN
            DECLARE @Message NVARCHAR (200) = CONCAT(N'Cart.WishlistFull|Your wishlist can hold up to ', @MaxItems, N' products. Remove some to add more.');
            THROW 56409, @Message, 1;
        END

        INSERT INTO [cart].[WishlistItems] ([WishlistId], [ProductId]) VALUES (@WishlistId, @ProductId);
    END

    COMMIT;
END
GO

-- Stored Procedures/cart/usp_Wishlist_List.sql
-- The products on a customer's wishlist, newest first. The service loads the product cards from the catalogue.
CREATE OR ALTER PROCEDURE [cart].[usp_Wishlist_List]
    @UserId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT wi.[ProductId], wi.[AddedAt]
    FROM [cart].[Wishlists] w
    JOIN [cart].[WishlistItems] wi ON wi.[WishlistId] = w.[Id]
    WHERE w.[UserId] = @UserId
    ORDER BY wi.[AddedAt] DESC;
END
GO

-- Stored Procedures/cart/usp_Wishlist_Remove.sql
-- Removes a product from the customer's wishlist. Removing one that is not there does nothing.
CREATE OR ALTER PROCEDURE [cart].[usp_Wishlist_Remove]
    @UserId    BIGINT,
    @ProductId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    DELETE wi
    FROM [cart].[WishlistItems] wi
    JOIN [cart].[Wishlists] w ON w.[Id] = wi.[WishlistId]
    WHERE w.[UserId] = @UserId AND wi.[ProductId] = @ProductId;
END
GO

-- Stored Procedures/ordering/usp_CheckoutSession_Create.sql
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

-- Stored Procedures/ordering/usp_CheckoutSession_ExpireStale.sql
-- Background job: marks open or payment-pending sessions past ExpiresAt as Expired. (Their stock reservations are
-- released by inventory.usp_Reservation_ExpireStale.) A payment that arrives later can still place the order if the
-- stock is still there (see usp_Order_Place @AllowClosedSession). Returns how many sessions expired.
CREATE OR ALTER PROCEDURE [ordering].[usp_CheckoutSession_ExpireStale]
    @BatchSize INT = 500
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE TOP (@BatchSize) [ordering].[CheckoutSessions] WITH (READPAST)
    SET [Status] = 4, [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Status] IN (1, 2) AND [ExpiresAt] < SYSUTCDATETIME();

    SELECT @@ROWCOUNT AS [ExpiredCount];
END
GO

-- Stored Procedures/ordering/usp_CheckoutSession_Get.sql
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

-- Stored Procedures/ordering/usp_CheckoutSession_StartPayment.sql
-- The buyer chose online payment: marks the session PaymentPending and keeps it (and its stock) for @ExpiresAt.
-- Can be called again (retry). Fails if the session is completed, cancelled or already expired.
CREATE OR ALTER PROCEDURE [ordering].[usp_CheckoutSession_StartPayment]
    @SessionId UNIQUEIDENTIFIER,
    @UserId    BIGINT,
    @ExpiresAt DATETIME2 (3)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    DECLARE @Status TINYINT, @CurrentExpiry DATETIME2 (3);
    SELECT @Status = [Status], @CurrentExpiry = [ExpiresAt]
    FROM [ordering].[CheckoutSessions] WITH (UPDLOCK, HOLDLOCK)
    WHERE [SessionId] = @SessionId AND [UserId] = @UserId;

    IF @Status IS NULL
        THROW 57404, N'Ordering.SessionNotFound|This checkout was not found. Please start again from your cart.', 1;
    IF @Status = 3
        THROW 57409, N'Ordering.SessionCompleted|This order has already been placed.', 1;
    IF @Status IN (4, 5) OR @CurrentExpiry <= @Now
        THROW 57409, N'Ordering.SessionExpired|This checkout has expired. Please review your cart and try again.', 1;

    UPDATE [ordering].[CheckoutSessions]
    SET [Status] = 2, [PaymentMethod] = 2,
        [ExpiresAt] = CASE WHEN [ExpiresAt] > @ExpiresAt THEN [ExpiresAt] ELSE @ExpiresAt END,
        [UpdatedAt] = @Now
    WHERE [SessionId] = @SessionId;

    COMMIT;
END
GO

-- Stored Procedures/ordering/usp_Order_Get.sql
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

-- Stored Procedures/ordering/usp_Order_List.sql
-- Paged orders. Buyer ("My orders"): @UserId set. Admin: @UserId NULL with optional filters.
-- @Search matches the order number, buyer name or mobile. @FromDate/@ToDate filter PlacedAt (UTC, inclusive/exclusive).
-- Sort: placedAt (default), grandTotal, orderNumber.
CREATE OR ALTER PROCEDURE [ordering].[usp_Order_List]
    @UserId        BIGINT         = NULL,
    @Status        TINYINT        = NULL,
    @PaymentStatus TINYINT        = NULL,
    @PaymentMethod TINYINT        = NULL,
    @Search        NVARCHAR (100) = NULL,
    @FromDate      DATETIME2 (3)  = NULL,
    @ToDate        DATETIME2 (3)  = NULL,
    @PageNumber    INT            = 1,
    @PageSize      INT            = 20,
    @SortBy        VARCHAR (20)   = NULL,
    @SortDir       VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;

    SELECT o.[Id], o.[OrderNumber], o.[UserId], o.[Status], o.[PaymentMethod], o.[PaymentStatus], o.[ItemCount], o.[ItemsTotal],
           o.[DiscountTotal], o.[ShippingTotal], o.[CodFee], o.[GrandTotal], o.[CouponCode], o.[BuyerName], o.[BuyerMobile],
           o.[PlacedAt], o.[PaidAt],
           (SELECT COUNT(*) FROM [ordering].[SellerOrders] so WHERE so.[OrderId] = o.[Id]) AS [SellerCount],
           fi.[ProductName] AS [FirstItemName], fi.[ImageUrl] AS [FirstItemImageUrl],
           (SELECT COUNT(*) FROM [ordering].[OrderItems] oi WHERE oi.[OrderId] = o.[Id]) AS [LineCount],
           a.[City] AS [ShipCity], a.[Pincode] AS [ShipPincode]
    FROM [ordering].[Orders] o
    OUTER APPLY (SELECT TOP (1) oi.[ProductName], oi.[ImageUrl] FROM [ordering].[OrderItems] oi WHERE oi.[OrderId] = o.[Id] ORDER BY oi.[Id]) fi
    LEFT JOIN [ordering].[OrderAddresses] a ON a.[OrderId] = o.[Id] AND a.[Type] = 1
    WHERE (@UserId IS NULL OR o.[UserId] = @UserId)
      AND (@Status IS NULL OR o.[Status] = @Status)
      AND (@PaymentStatus IS NULL OR o.[PaymentStatus] = @PaymentStatus)
      AND (@PaymentMethod IS NULL OR o.[PaymentMethod] = @PaymentMethod)
      AND (@FromDate IS NULL OR o.[PlacedAt] >= @FromDate)
      AND (@ToDate IS NULL OR o.[PlacedAt] < @ToDate)
      AND (@Pattern IS NULL OR o.[OrderNumber] LIKE @Pattern OR o.[BuyerName] LIKE @Pattern OR o.[BuyerMobile] LIKE @Pattern)
    ORDER BY
        CASE WHEN @SortBy = 'grandTotal' AND @Desc = 0 THEN o.[GrandTotal] END ASC,
        CASE WHEN @SortBy = 'grandTotal' AND @Desc = 1 THEN o.[GrandTotal] END DESC,
        CASE WHEN @SortBy = 'orderNumber' AND @Desc = 0 THEN o.[OrderNumber] END ASC,
        CASE WHEN @SortBy = 'orderNumber' AND @Desc = 1 THEN o.[OrderNumber] END DESC,
        CASE WHEN ISNULL(@SortBy, 'placedAt') NOT IN ('grandTotal', 'orderNumber') AND @Desc = 0 THEN o.[PlacedAt] END ASC,
        CASE WHEN ISNULL(@SortBy, 'placedAt') NOT IN ('grandTotal', 'orderNumber') AND @Desc = 1 THEN o.[PlacedAt] END DESC,
        o.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [ordering].[Orders] o
    WHERE (@UserId IS NULL OR o.[UserId] = @UserId)
      AND (@Status IS NULL OR o.[Status] = @Status)
      AND (@PaymentStatus IS NULL OR o.[PaymentStatus] = @PaymentStatus)
      AND (@PaymentMethod IS NULL OR o.[PaymentMethod] = @PaymentMethod)
      AND (@FromDate IS NULL OR o.[PlacedAt] >= @FromDate)
      AND (@ToDate IS NULL OR o.[PlacedAt] < @ToDate)
      AND (@Pattern IS NULL OR o.[OrderNumber] LIKE @Pattern OR o.[BuyerName] LIKE @Pattern OR o.[BuyerMobile] LIKE @Pattern);
END
GO

-- Stored Procedures/ordering/usp_Order_Place.sql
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

-- Stored Procedures/ordering/usp_SellerOrder_List.sql
-- A seller's orders (their part of each order), newest first. @Search matches the order or sub-order number.
-- Only the buyer's city and PIN code are returned in the list (the full address is on the order page).
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_List]
    @SellerId   BIGINT,
    @Status     TINYINT        = NULL,
    @Search     NVARCHAR (100) = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 20,
    @SortBy     VARCHAR (20)   = NULL,
    @SortDir    VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;

    SELECT so.[Id] AS [SellerOrderId], so.[SubOrderNumber], o.[OrderNumber], so.[Status], so.[ItemCount], so.[ItemsTotal],
           so.[DiscountTotal], so.[ShippingFee], so.[Total], o.[PaymentMethod], o.[PaymentStatus], o.[PlacedAt],
           a.[City] AS [ShipCity], a.[Pincode] AS [ShipPincode], fi.[ProductName] AS [FirstItemName], fi.[ImageUrl] AS [FirstItemImageUrl],
           (SELECT COUNT(*) FROM [ordering].[OrderItems] oi WHERE oi.[SellerOrderId] = so.[Id]) AS [LineCount]
    FROM [ordering].[SellerOrders] so
    JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
    LEFT JOIN [ordering].[OrderAddresses] a ON a.[OrderId] = o.[Id] AND a.[Type] = 1
    OUTER APPLY (SELECT TOP (1) oi.[ProductName], oi.[ImageUrl] FROM [ordering].[OrderItems] oi WHERE oi.[SellerOrderId] = so.[Id] ORDER BY oi.[Id]) fi
    WHERE so.[SellerId] = @SellerId
      AND (@Status IS NULL OR so.[Status] = @Status)
      AND (@Pattern IS NULL OR so.[SubOrderNumber] LIKE @Pattern OR o.[OrderNumber] LIKE @Pattern)
    ORDER BY
        CASE WHEN @SortBy = 'total' AND @Desc = 0 THEN so.[Total] END ASC,
        CASE WHEN @SortBy = 'total' AND @Desc = 1 THEN so.[Total] END DESC,
        CASE WHEN ISNULL(@SortBy, 'placedAt') <> 'total' AND @Desc = 0 THEN so.[CreatedAt] END ASC,
        CASE WHEN ISNULL(@SortBy, 'placedAt') <> 'total' AND @Desc = 1 THEN so.[CreatedAt] END DESC,
        so.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [ordering].[SellerOrders] so
    JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
    WHERE so.[SellerId] = @SellerId
      AND (@Status IS NULL OR so.[Status] = @Status)
      AND (@Pattern IS NULL OR so.[SubOrderNumber] LIKE @Pattern OR o.[OrderNumber] LIKE @Pattern);
END
GO

-- Stored Procedures/payments/usp_PaymentIntent_Complete.sql
-- Final state of an intent after a captured payment: 2 = Paid (with the placed OrderId) or 5 = PaidNotPlaced (the money
-- was captured but the order could not be placed; needs a refund). A Paid intent is never changed again, so the call
-- is safe to repeat. Run Paid in the same transaction as the order placement.
CREATE OR ALTER PROCEDURE [payments].[usp_PaymentIntent_Complete]
    @Id        BIGINT,
    @Status    TINYINT,
    @OrderId   BIGINT         = NULL,
    @LastError NVARCHAR (500) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @Status NOT IN (2, 5) OR (@Status = 2 AND @OrderId IS NULL)
        THROW 58400, N'Payments.InvalidStatus|Invalid payment completion.', 1;

    UPDATE [payments].[PaymentIntents]
    SET [Status] = @Status,
        [OrderId] = ISNULL(@OrderId, [OrderId]),
        [PaidAt] = ISNULL([PaidAt], SYSUTCDATETIME()),
        [LastError] = CASE WHEN @Status = 5 THEN @LastError ELSE NULL END,
        [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Id] = @Id AND [Status] <> 2;
END
GO

-- Stored Procedures/payments/usp_PaymentIntent_Create.sql
-- Creates the payment intent for a checkout session, or returns the existing one (idempotent on the session), so
-- clicking "Pay" twice or retrying after a failed attempt reuses the same gateway order.
CREATE OR ALTER PROCEDURE [payments].[usp_PaymentIntent_Create]
    @IntentId          UNIQUEIDENTIFIER,
    @CheckoutSessionId UNIQUEIDENTIFIER,
    @UserId            BIGINT,
    @Gateway           VARCHAR (20),
    @Amount            DECIMAL (12, 2)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Key VARCHAR (64) = CONVERT(VARCHAR (36), @CheckoutSessionId);

    BEGIN TRAN;

    IF NOT EXISTS (SELECT 1 FROM [payments].[PaymentIntents] WITH (UPDLOCK, HOLDLOCK) WHERE [IdempotencyKey] = @Key)
        INSERT INTO [payments].[PaymentIntents] ([IntentId], [CheckoutSessionId], [UserId], [Gateway], [Amount], [Status], [IdempotencyKey])
        VALUES (@IntentId, @CheckoutSessionId, @UserId, @Gateway, @Amount, 1, @Key);

    COMMIT;

    SELECT [Id], [IntentId], [CheckoutSessionId], [UserId], [OrderId], [Gateway], [GatewayOrderId], [Amount], [CurrencyCode], [Status],
           [LastError], [PaidAt], [CreatedAt]
    FROM [payments].[PaymentIntents]
    WHERE [IdempotencyKey] = @Key AND [UserId] = @UserId;
END
GO

-- Stored Procedures/payments/usp_PaymentIntent_Get.sql
-- A payment intent by public id (@IntentId), by gateway order (@Gateway + @GatewayOrderId) or by order (@OrderId).
-- @UserId restricts it to that buyer. Result 1: the intent. Result 2: its payment attempts, newest first.
CREATE OR ALTER PROCEDURE [payments].[usp_PaymentIntent_Get]
    @IntentId       UNIQUEIDENTIFIER = NULL,
    @Gateway        VARCHAR (20)     = NULL,
    @GatewayOrderId VARCHAR (64)     = NULL,
    @OrderId        BIGINT           = NULL,
    @UserId         BIGINT           = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id BIGINT =
        (SELECT TOP (1) [Id] FROM [payments].[PaymentIntents]
         WHERE ((@IntentId IS NOT NULL AND [IntentId] = @IntentId)
             OR (@IntentId IS NULL AND @GatewayOrderId IS NOT NULL AND [Gateway] = @Gateway AND [GatewayOrderId] = @GatewayOrderId)
             OR (@IntentId IS NULL AND @GatewayOrderId IS NULL AND @OrderId IS NOT NULL AND [OrderId] = @OrderId))
           AND (@UserId IS NULL OR [UserId] = @UserId)
         ORDER BY [Id] DESC);

    SELECT [Id], [IntentId], [CheckoutSessionId], [UserId], [OrderId], [Gateway], [GatewayOrderId], [Amount], [CurrencyCode], [Status],
           [LastError], [PaidAt], [CreatedAt]
    FROM [payments].[PaymentIntents]
    WHERE [Id] = @Id;

    SELECT [GatewayPaymentId], [Method], [Amount], [Status], [ErrorCode], [ErrorDescription], [CreatedAt], [UpdatedAt]
    FROM [payments].[PaymentTransactions]
    WHERE [IntentId] = @Id
    ORDER BY [Id] DESC;
END
GO

-- Stored Procedures/payments/usp_PaymentIntent_ListPending.sql
-- Reconciliation job: intents still waiting for payment that are older than @MinAgeSeconds (the webhook may have been
-- missed) and younger than @MaxAgeHours, oldest first. Intents older than @MaxAgeHours are marked Expired.
CREATE OR ALTER PROCEDURE [payments].[usp_PaymentIntent_ListPending]
    @MinAgeSeconds INT = 120,
    @MaxAgeHours   INT = 24,
    @Top           INT = 50
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    UPDATE [payments].[PaymentIntents]
    SET [Status] = 4, [UpdatedAt] = @Now
    WHERE [Status] = 1 AND [CreatedAt] < DATEADD(HOUR, -@MaxAgeHours, @Now);

    SELECT TOP (@Top) [Id], [IntentId], [CheckoutSessionId], [UserId], [OrderId], [Gateway], [GatewayOrderId], [Amount], [CurrencyCode],
           [Status], [LastError], [PaidAt], [CreatedAt]
    FROM [payments].[PaymentIntents]
    WHERE [Status] = 1 AND [GatewayOrderId] IS NOT NULL
      AND [CreatedAt] < DATEADD(SECOND, -@MinAgeSeconds, @Now)
    ORDER BY [CreatedAt];
END
GO

-- Stored Procedures/payments/usp_PaymentIntent_SetGatewayOrder.sql
-- Stores the gateway's order id (e.g. Razorpay "order_...") once it has been created. Never overwrites an existing one.
CREATE OR ALTER PROCEDURE [payments].[usp_PaymentIntent_SetGatewayOrder]
    @Id             BIGINT,
    @GatewayOrderId VARCHAR (64)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [payments].[PaymentIntents]
    SET [GatewayOrderId] = @GatewayOrderId, [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Id] = @Id AND [GatewayOrderId] IS NULL;

    SELECT [GatewayOrderId] FROM [payments].[PaymentIntents] WHERE [Id] = @Id;
END
GO

-- Stored Procedures/payments/usp_PaymentTransaction_Record.sql
-- Records a payment attempt reported by the gateway (webhook or status fetch): 1 = Authorized, 2 = Captured, 3 = Failed.
-- The same payment reported again updates the row; a captured payment is never downgraded.
-- When the attempt failed, the error is also kept on the intent so the buyer can be told why.
CREATE OR ALTER PROCEDURE [payments].[usp_PaymentTransaction_Record]
    @IntentId         BIGINT,
    @GatewayPaymentId VARCHAR (64),
    @Method           VARCHAR (20)    = NULL,
    @Amount           DECIMAL (12, 2),
    @Status           TINYINT,
    @ErrorCode        VARCHAR (60)    = NULL,
    @ErrorDescription NVARCHAR (500)  = NULL,
    @RawResponse      NVARCHAR (MAX)  = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @Status NOT IN (1, 2, 3)
        THROW 58400, N'Payments.InvalidStatus|Invalid payment status.', 1;

    BEGIN TRAN;

    UPDATE [payments].[PaymentTransactions] WITH (UPDLOCK, HOLDLOCK)
    SET [Status] = CASE WHEN [Status] = 2 THEN 2 ELSE @Status END,
        [Method] = ISNULL(@Method, [Method]),
        [Amount] = @Amount,
        [ErrorCode] = CASE WHEN [Status] = 2 THEN [ErrorCode] ELSE @ErrorCode END,
        [ErrorDescription] = CASE WHEN [Status] = 2 THEN [ErrorDescription] ELSE @ErrorDescription END,
        [RawResponse] = ISNULL(@RawResponse, [RawResponse]),
        [UpdatedAt] = @Now
    WHERE [IntentId] = @IntentId AND [GatewayPaymentId] = @GatewayPaymentId;

    IF @@ROWCOUNT = 0
        INSERT INTO [payments].[PaymentTransactions]
            ([IntentId], [GatewayPaymentId], [Method], [Amount], [Status], [ErrorCode], [ErrorDescription], [RawResponse], [CreatedAt])
        VALUES (@IntentId, @GatewayPaymentId, @Method, @Amount, @Status, @ErrorCode, @ErrorDescription, @RawResponse, @Now);

    IF @Status = 3
        UPDATE [payments].[PaymentIntents]
        SET [LastError] = LEFT(ISNULL(@ErrorDescription, N'The payment failed.'), 500), [UpdatedAt] = @Now
        WHERE [Id] = @IntentId AND [Status] = 1;

    COMMIT;
END
GO

-- Stored Procedures/payments/usp_Webhook_MarkProcessed.sql
-- Marks a webhook event as processed, with a short result for support ("order VN2611300001 placed", "ignored" ...).
CREATE OR ALTER PROCEDURE [payments].[usp_Webhook_MarkProcessed]
    @Id     BIGINT,
    @Result NVARCHAR (500)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [payments].[WebhookEvents]
    SET [ProcessedAt] = SYSUTCDATETIME(), [Result] = LEFT(@Result, 500)
    WHERE [Id] = @Id;
END
GO

-- Stored Procedures/payments/usp_Webhook_Record.sql
-- Stores a webhook whose signature was verified. (Gateway, EventId) is unique: a repeat delivery increments Deliveries.
-- ShouldProcess = 1 for a new event, or a repeat of one that was never processed successfully; 0 for a replay of an
-- event that was already processed (the caller just answers 200).
CREATE OR ALTER PROCEDURE [payments].[usp_Webhook_Record]
    @Gateway   VARCHAR (20),
    @EventId   VARCHAR (100),
    @EventType VARCHAR (60),
    @Payload   NVARCHAR (MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @Id BIGINT, @ProcessedAt DATETIME2 (3);
    SELECT @Id = [Id], @ProcessedAt = [ProcessedAt]
    FROM [payments].[WebhookEvents] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Gateway] = @Gateway AND [EventId] = @EventId;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [payments].[WebhookEvents] ([Gateway], [EventId], [EventType], [Payload]) VALUES (@Gateway, @EventId, @EventType, @Payload);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE [payments].[WebhookEvents] SET [Deliveries] = [Deliveries] + 1 WHERE [Id] = @Id;

    COMMIT;

    SELECT @Id AS [Id], CAST(CASE WHEN @ProcessedAt IS NULL THEN 1 ELSE 0 END AS BIT) AS [ShouldProcess];
END
GO

-- Stored Procedures/promotions/usp_CouponUsage_Record.sql
-- Records that an order used a coupon and counts it against the limits (coupon row locked, so parallel orders
-- cannot exceed TotalLimit or PerUserLimit). Recording the same order twice does nothing.
-- @EnforceLimits = 1 (COD: the order can still be refused) throws 60409 when a limit is reached.
-- @EnforceLimits = 0 (online payment already captured) records the use anyway, so a paid order is never refused.
CREATE OR ALTER PROCEDURE [promotions].[usp_CouponUsage_Record]
    @CouponId       INT,
    @UserId         BIGINT,
    @OrderId        BIGINT,
    @DiscountAmount DECIMAL (12, 2),
    @EnforceLimits  BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @TotalLimit INT, @PerUserLimit INT, @UsedCount INT, @Found BIT = 0;
    SELECT @TotalLimit = [TotalLimit], @PerUserLimit = [PerUserLimit], @UsedCount = [UsedCount], @Found = 1
    FROM [promotions].[Coupons] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @CouponId;

    IF @Found = 0
        THROW 60404, N'Promotions.CouponNotFound|Coupon not found.', 1;

    IF EXISTS (SELECT 1 FROM [promotions].[CouponUsages] WHERE [CouponId] = @CouponId AND [OrderId] = @OrderId)
    BEGIN
        COMMIT;
        RETURN;
    END

    IF @EnforceLimits = 1
    BEGIN
        IF @TotalLimit IS NOT NULL AND @UsedCount >= @TotalLimit
            THROW 60409, N'Promotions.CouponExhausted|This coupon has been fully redeemed. Remove it to continue.', 1;
        IF @PerUserLimit IS NOT NULL
           AND (SELECT COUNT(*) FROM [promotions].[CouponUsages] WHERE [CouponId] = @CouponId AND [UserId] = @UserId AND [IsReversed] = 0) >= @PerUserLimit
            THROW 60409, N'Promotions.CouponUsedUp|You have already used this coupon the maximum number of times. Remove it to continue.', 1;
    END

    INSERT INTO [promotions].[CouponUsages] ([CouponId], [UserId], [OrderId], [DiscountAmount]) VALUES (@CouponId, @UserId, @OrderId, @DiscountAmount);
    UPDATE [promotions].[Coupons] SET [UsedCount] = [UsedCount] + 1 WHERE [Id] = @CouponId;

    COMMIT;
END
GO

-- Stored Procedures/promotions/usp_Coupon_Get.sql
-- One coupon with its scope, by @Id or by @Code. @OwnerSellerId restricts to that seller's coupons.
-- @UserId (checkout): also returns how many times this user has used the coupon (orders not cancelled).
-- Result 1: coupon (+ UserUsedCount). Results 2-4: scope category ids, product ids, seller ids.
-- Reads sellers.Sellers for the store name (display).
CREATE OR ALTER PROCEDURE [promotions].[usp_Coupon_Get]
    @Id            INT          = NULL,
    @Code          VARCHAR (30) = NULL,
    @OwnerSellerId BIGINT       = NULL,
    @UserId        BIGINT       = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @CouponId INT =
        (SELECT [Id] FROM [promotions].[Coupons]
         WHERE ((@Id IS NOT NULL AND [Id] = @Id) OR (@Id IS NULL AND [Code] = @Code))
           AND (@OwnerSellerId IS NULL OR [SellerId] = @OwnerSellerId));

    SELECT c.[Id], c.[Code], c.[Title], c.[Description], c.[Type], c.[Value], c.[MaxDiscount], c.[MinOrderValue], c.[StartsAt],
           c.[EndsAt], c.[TotalLimit], c.[PerUserLimit], c.[UsedCount], c.[FundedBy], c.[SellerId], s.[StoreName] AS [SellerName],
           c.[IsPublic], c.[IsActive], c.[CreatedAt], c.[UpdatedAt], c.[RowVer],
           CASE WHEN @UserId IS NULL THEN 0
                ELSE (SELECT COUNT(*) FROM [promotions].[CouponUsages] u WHERE u.[CouponId] = c.[Id] AND u.[UserId] = @UserId AND u.[IsReversed] = 0)
           END AS [UserUsedCount]
    FROM [promotions].[Coupons] c
    LEFT JOIN [sellers].[Sellers] s ON s.[Id] = c.[SellerId]
    WHERE c.[Id] = @CouponId;

    SELECT [CategoryId] FROM [promotions].[CouponCategories] WHERE [CouponId] = @CouponId;
    SELECT [ProductId] FROM [promotions].[CouponProducts] WHERE [CouponId] = @CouponId;
    SELECT [SellerId] FROM [promotions].[CouponSellers] WHERE [CouponId] = @CouponId;
END
GO

-- Stored Procedures/promotions/usp_Coupon_List.sql
-- Paged coupon list for the admin (@SellerId NULL: all; a value: that seller's coupons) and for a seller (own coupons).
-- @State: NULL = all, 'live' (active and running now), 'scheduled', 'expired', 'inactive'.
-- Sort: code, startsAt, endsAt, usedCount, createdAt (default). Reads sellers.Sellers for the store name (display).
CREATE OR ALTER PROCEDURE [promotions].[usp_Coupon_List]
    @SellerId   BIGINT         = NULL,
    @Search     NVARCHAR (100) = NULL,
    @State      VARCHAR (10)   = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 20,
    @SortBy     VARCHAR (20)   = NULL,
    @SortDir    VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;

    SELECT c.[Id], c.[Code], c.[Title], c.[Description], c.[Type], c.[Value], c.[MaxDiscount], c.[MinOrderValue], c.[StartsAt],
           c.[EndsAt], c.[TotalLimit], c.[PerUserLimit], c.[UsedCount], c.[FundedBy], c.[SellerId], s.[StoreName] AS [SellerName],
           c.[IsPublic], c.[IsActive], c.[CreatedAt], c.[UpdatedAt], c.[RowVer],
           CAST(CASE WHEN EXISTS (SELECT 1 FROM [promotions].[CouponCategories] x WHERE x.[CouponId] = c.[Id])
                       OR EXISTS (SELECT 1 FROM [promotions].[CouponProducts] x WHERE x.[CouponId] = c.[Id])
                       OR EXISTS (SELECT 1 FROM [promotions].[CouponSellers] x WHERE x.[CouponId] = c.[Id])
                     THEN 1 ELSE 0 END AS BIT) AS [HasScope]
    FROM [promotions].[Coupons] c
    LEFT JOIN [sellers].[Sellers] s ON s.[Id] = c.[SellerId]
    WHERE (@SellerId IS NULL OR c.[SellerId] = @SellerId)
      AND (@Pattern IS NULL OR c.[Code] LIKE @Pattern OR c.[Title] LIKE @Pattern)
      AND (@State IS NULL
           OR (@State = 'live' AND c.[IsActive] = 1 AND c.[StartsAt] <= @Now AND (c.[EndsAt] IS NULL OR c.[EndsAt] > @Now)
               AND (c.[TotalLimit] IS NULL OR c.[UsedCount] < c.[TotalLimit]))
           OR (@State = 'scheduled' AND c.[IsActive] = 1 AND c.[StartsAt] > @Now)
           OR (@State = 'expired' AND ((c.[EndsAt] IS NOT NULL AND c.[EndsAt] <= @Now) OR (c.[TotalLimit] IS NOT NULL AND c.[UsedCount] >= c.[TotalLimit])))
           OR (@State = 'inactive' AND c.[IsActive] = 0))
    ORDER BY
        CASE WHEN @SortBy = 'code' AND @Desc = 0 THEN c.[Code] END ASC,
        CASE WHEN @SortBy = 'code' AND @Desc = 1 THEN c.[Code] END DESC,
        CASE WHEN @SortBy = 'startsAt' AND @Desc = 0 THEN c.[StartsAt] END ASC,
        CASE WHEN @SortBy = 'startsAt' AND @Desc = 1 THEN c.[StartsAt] END DESC,
        CASE WHEN @SortBy = 'endsAt' AND @Desc = 0 THEN c.[EndsAt] END ASC,
        CASE WHEN @SortBy = 'endsAt' AND @Desc = 1 THEN c.[EndsAt] END DESC,
        CASE WHEN @SortBy = 'usedCount' AND @Desc = 0 THEN c.[UsedCount] END ASC,
        CASE WHEN @SortBy = 'usedCount' AND @Desc = 1 THEN c.[UsedCount] END DESC,
        CASE WHEN ISNULL(@SortBy, 'createdAt') NOT IN ('code', 'startsAt', 'endsAt', 'usedCount') AND @Desc = 0 THEN c.[CreatedAt] END ASC,
        CASE WHEN ISNULL(@SortBy, 'createdAt') NOT IN ('code', 'startsAt', 'endsAt', 'usedCount') AND @Desc = 1 THEN c.[CreatedAt] END DESC,
        c.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [promotions].[Coupons] c
    WHERE (@SellerId IS NULL OR c.[SellerId] = @SellerId)
      AND (@Pattern IS NULL OR c.[Code] LIKE @Pattern OR c.[Title] LIKE @Pattern)
      AND (@State IS NULL
           OR (@State = 'live' AND c.[IsActive] = 1 AND c.[StartsAt] <= @Now AND (c.[EndsAt] IS NULL OR c.[EndsAt] > @Now)
               AND (c.[TotalLimit] IS NULL OR c.[UsedCount] < c.[TotalLimit]))
           OR (@State = 'scheduled' AND c.[IsActive] = 1 AND c.[StartsAt] > @Now)
           OR (@State = 'expired' AND ((c.[EndsAt] IS NOT NULL AND c.[EndsAt] <= @Now) OR (c.[TotalLimit] IS NOT NULL AND c.[UsedCount] >= c.[TotalLimit])))
           OR (@State = 'inactive' AND c.[IsActive] = 0));
END
GO

-- Stored Procedures/promotions/usp_Coupon_ListPublic.sql
-- Coupons shown to shoppers under "Available offers": public, active, running now and not used up.
-- Reads sellers.Sellers for the store name (display).
CREATE OR ALTER PROCEDURE [promotions].[usp_Coupon_ListPublic]
    @Top INT = 20
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    SELECT TOP (@Top) c.[Id], c.[Code], c.[Title], c.[Description], c.[Type], c.[Value], c.[MaxDiscount], c.[MinOrderValue],
           c.[StartsAt], c.[EndsAt], c.[FundedBy], c.[SellerId], s.[StoreName] AS [SellerName]
    FROM [promotions].[Coupons] c
    LEFT JOIN [sellers].[Sellers] s ON s.[Id] = c.[SellerId]
    WHERE c.[IsActive] = 1 AND c.[IsPublic] = 1 AND c.[StartsAt] <= @Now AND (c.[EndsAt] IS NULL OR c.[EndsAt] > @Now)
      AND (c.[TotalLimit] IS NULL OR c.[UsedCount] < c.[TotalLimit])
      AND (c.[SellerId] IS NULL OR s.[Status] = 5)
    ORDER BY c.[FundedBy], c.[MinOrderValue], c.[Id] DESC;
END
GO

-- Stored Procedures/promotions/usp_Coupon_Save.sql
-- Creates (@Id NULL) or updates a coupon and replaces its scope lists. Returns the coupon id.
-- Admin: @OwnerSellerId NULL; FundedBy/SellerId as given. Seller: @OwnerSellerId = the signed-in seller; the coupon is
-- always seller-funded for that seller, and another seller's coupon is reported as not found.
-- The code cannot change once the coupon has been used. Updates check @RowVer.
CREATE OR ALTER PROCEDURE [promotions].[usp_Coupon_Save]
    @Id            INT              = NULL,
    @Code          VARCHAR (30),
    @Title         NVARCHAR (100),
    @Description   NVARCHAR (300)   = NULL,
    @Type          TINYINT,
    @Value         DECIMAL (12, 2),
    @MaxDiscount   DECIMAL (12, 2)  = NULL,
    @MinOrderValue DECIMAL (12, 2)  = 0,
    @StartsAt      DATETIME2 (3),
    @EndsAt        DATETIME2 (3)    = NULL,
    @TotalLimit    INT              = NULL,
    @PerUserLimit  INT              = NULL,
    @FundedBy      TINYINT          = 1,
    @SellerId      BIGINT           = NULL,
    @IsPublic      BIT              = 1,
    @IsActive      BIT              = 1,
    @CategoryIds   [catalog].[IdListTvp] READONLY,
    @ProductIds    [catalog].[IdListTvp] READONLY,
    @SellerIds     [catalog].[IdListTvp] READONLY,
    @OwnerSellerId BIGINT           = NULL,
    @RowVer        BINARY (8)       = NULL,
    @UserId        BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @OwnerSellerId IS NOT NULL
        SELECT @FundedBy = 2, @SellerId = @OwnerSellerId;
    IF @FundedBy = 1
        SET @SellerId = NULL;
    IF @Type = 3
        SELECT @Value = 0, @MaxDiscount = NULL;
    IF @Type = 1
        SET @MaxDiscount = NULL;

    IF @FundedBy = 2 AND @SellerId IS NULL
        THROW 60400, N'Promotions.SellerRequired|Choose the seller who funds this coupon.', 1;
    IF @FundedBy = 2 AND EXISTS (SELECT 1 FROM @SellerIds WHERE [Id] <> @SellerId)
        THROW 60400, N'Promotions.InvalidSellerScope|A seller coupon applies only to that seller''s products.', 1;
    IF @EndsAt IS NOT NULL AND @EndsAt <= @StartsAt
        THROW 60400, N'Promotions.InvalidDates|The end date must be after the start date.', 1;
    IF EXISTS (SELECT 1 FROM [promotions].[Coupons] WHERE [Code] = @Code AND (@Id IS NULL OR [Id] <> @Id))
        THROW 60409, N'Promotions.DuplicateCode|Another coupon already uses this code.', 1;

    BEGIN TRAN;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [promotions].[Coupons]
            ([Code], [Title], [Description], [Type], [Value], [MaxDiscount], [MinOrderValue], [StartsAt], [EndsAt], [TotalLimit],
             [PerUserLimit], [FundedBy], [SellerId], [IsPublic], [IsActive], [CreatedAt], [CreatedBy])
        VALUES
            (@Code, @Title, @Description, @Type, @Value, @MaxDiscount, @MinOrderValue, @StartsAt, @EndsAt, @TotalLimit,
             @PerUserLimit, @FundedBy, @SellerId, @IsPublic, @IsActive, @Now, @UserId);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        DECLARE @CurrentCode VARCHAR (30), @CurrentRowVer BINARY (8), @UsedCount INT, @CurrentSeller BIGINT;
        SELECT @CurrentCode = [Code], @CurrentRowVer = [RowVer], @UsedCount = [UsedCount], @CurrentSeller = [SellerId]
        FROM [promotions].[Coupons] WITH (UPDLOCK, HOLDLOCK)
        WHERE [Id] = @Id;

        IF @CurrentCode IS NULL OR (@OwnerSellerId IS NOT NULL AND ISNULL(@CurrentSeller, 0) <> @OwnerSellerId)
            THROW 60404, N'Promotions.CouponNotFound|Coupon not found.', 1;
        IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
            THROW 60409, N'Promotions.Concurrency|This coupon was changed by someone else. Reload and try again.', 1;
        IF @UsedCount > 0 AND @CurrentCode <> @Code
            THROW 60409, N'Promotions.CodeLocked|The code of a coupon that has been used cannot be changed.', 1;
        IF @TotalLimit IS NOT NULL AND @TotalLimit < @UsedCount
            THROW 60400, N'Promotions.LimitBelowUsage|The total limit cannot be lower than the number of times the coupon was already used.', 1;

        UPDATE [promotions].[Coupons]
        SET [Code] = @Code, [Title] = @Title, [Description] = @Description, [Type] = @Type, [Value] = @Value,
            [MaxDiscount] = @MaxDiscount, [MinOrderValue] = @MinOrderValue, [StartsAt] = @StartsAt, [EndsAt] = @EndsAt,
            [TotalLimit] = @TotalLimit, [PerUserLimit] = @PerUserLimit, [FundedBy] = @FundedBy, [SellerId] = @SellerId,
            [IsPublic] = @IsPublic, [IsActive] = @IsActive, [UpdatedAt] = @Now, [UpdatedBy] = @UserId
        WHERE [Id] = @Id;

        DELETE FROM [promotions].[CouponCategories] WHERE [CouponId] = @Id;
        DELETE FROM [promotions].[CouponProducts] WHERE [CouponId] = @Id;
        DELETE FROM [promotions].[CouponSellers] WHERE [CouponId] = @Id;
    END

    INSERT INTO [promotions].[CouponCategories] ([CouponId], [CategoryId]) SELECT @Id, [Id] FROM @CategoryIds;
    INSERT INTO [promotions].[CouponProducts] ([CouponId], [ProductId]) SELECT @Id, [Id] FROM @ProductIds;
    INSERT INTO [promotions].[CouponSellers] ([CouponId], [SellerId]) SELECT @Id, [Id] FROM @SellerIds;

    COMMIT;

    SELECT @Id AS [Id];
END
GO

-- Stored Procedures/inventory/usp_Stock_Reserve.sql
-- Reserves stock for a checkout session: all lines or none.
-- Each Stock row is changed with a single UPDATE ... WHERE OnHand - Reserved >= Qty under an update lock, so two
-- buyers checking out the last unit at the same moment cannot both get it: the second UPDATE re-reads the row after
-- the first commits and no longer matches. If any line cannot be reserved, nothing is reserved (THROW rolls back).
-- Calling it again while the session's reservation is active is rejected; after it expired or was released it is
-- reserved again (the old rows are replaced).
CREATE OR ALTER PROCEDURE [inventory].[usp_Stock_Reserve]
    @CheckoutSessionId UNIQUEIDENTIFIER,
    @Items             [inventory].[StockQtyTvp] READONLY,
    @ExpiresAt         DATETIME2 (3)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Lines INT = (SELECT COUNT(*) FROM @Items);

    IF @Lines = 0
        THROW 55400, N'Inventory.NothingToReserve|There is nothing to reserve.', 1;
    IF EXISTS (SELECT 1 FROM @Items WHERE [Qty] <= 0)
        THROW 55400, N'Inventory.InvalidQuantity|Quantities must be at least 1.', 1;
    IF @ExpiresAt <= @Now
        THROW 55400, N'Inventory.InvalidExpiry|The reservation must expire in the future.', 1;
    IF EXISTS (SELECT 1 FROM [inventory].[StockReservations] WHERE [CheckoutSessionId] = @CheckoutSessionId AND [Status] IN (1, 2))
        THROW 55409, N'Inventory.AlreadyReserved|Stock is already reserved for this checkout.', 1;

    BEGIN TRAN;

    -- Reserving again after the session's reservation expired (slow online payment): replace the old rows.
    DELETE FROM [inventory].[StockReservations] WHERE [CheckoutSessionId] = @CheckoutSessionId AND [Status] IN (3, 4);

    UPDATE s
    SET [Reserved] = s.[Reserved] + i.[Qty],
        [UpdatedAt] = @Now
    FROM [inventory].[Stock] s WITH (UPDLOCK, ROWLOCK)
    JOIN @Items i ON i.[VariantId] = s.[VariantId]
    WHERE s.[OnHand] - s.[Reserved] >= i.[Qty];

    IF @@ROWCOUNT <> @Lines
        THROW 55409, N'Inventory.InsufficientStock|Sorry, one of the items in your cart just sold out or has fewer units left. Please review your cart.', 1;

    INSERT INTO [inventory].[StockReservations] ([VariantId], [Qty], [CheckoutSessionId], [ExpiresAt], [Status], [CreatedAt])
    SELECT i.[VariantId], i.[Qty], @CheckoutSessionId, @ExpiresAt, 1, @Now
    FROM @Items i;

    COMMIT;
END
GO

-- Stored Procedures/inventory/usp_Reservation_Release.sql
-- Gives back the stock held by a checkout session (the buyer started a new checkout or the session was cancelled).
-- Only active reservations are released; calling it twice is harmless.
CREATE OR ALTER PROCEDURE [inventory].[usp_Reservation_Release]
    @CheckoutSessionId UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Released TABLE ([VariantId] BIGINT PRIMARY KEY, [Qty] INT);

    BEGIN TRAN;

    UPDATE r
    SET [Status] = 3, [UpdatedAt] = @Now
    OUTPUT inserted.[VariantId], inserted.[Qty] INTO @Released ([VariantId], [Qty])
    FROM [inventory].[StockReservations] r WITH (UPDLOCK, ROWLOCK)
    WHERE r.[CheckoutSessionId] = @CheckoutSessionId AND r.[Status] = 1;

    UPDATE s
    SET [Reserved] = CASE WHEN s.[Reserved] >= x.[Qty] THEN s.[Reserved] - x.[Qty] ELSE 0 END,
        [UpdatedAt] = @Now
    FROM [inventory].[Stock] s
    JOIN @Released x ON x.[VariantId] = s.[VariantId];

    COMMIT;
END
GO

-- Stored Procedures/inventory/usp_Reservation_Extend.sql
-- Keeps a session's stock reserved for longer (the buyer has started an online payment). Never shortens it.
-- Returns the number of active reservation rows; 0 means they already expired (the caller then reserves again).
CREATE OR ALTER PROCEDURE [inventory].[usp_Reservation_Extend]
    @CheckoutSessionId UNIQUEIDENTIFIER,
    @ExpiresAt         DATETIME2 (3)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [inventory].[StockReservations]
    SET [ExpiresAt] = CASE WHEN [ExpiresAt] > @ExpiresAt THEN [ExpiresAt] ELSE @ExpiresAt END,
        [UpdatedAt] = SYSUTCDATETIME()
    WHERE [CheckoutSessionId] = @CheckoutSessionId AND [Status] = 1;

    SELECT @@ROWCOUNT AS [ActiveLines];
END
GO

-- Stored Procedures/inventory/usp_Reservation_Commit.sql
-- Turns a checkout session's reservation into a sale when the order is placed: on-hand and reserved stock both go
-- down by the ordered quantity, and a movement (Reason 4 = Order, RefType 'Order') is recorded per variant.
-- A line whose reservation already expired (e.g. a slow online payment) is taken straight from available stock
-- if there is enough; otherwise the whole call fails with 55409 and nothing changes.
-- Run it in the same transaction as ordering.usp_Order_Place, and only when the order is new.
CREATE OR ALTER PROCEDURE [inventory].[usp_Reservation_Commit]
    @CheckoutSessionId UNIQUEIDENTIFIER,
    @Items             [inventory].[StockQtyTvp] READONLY,
    @OrderId           BIGINT,
    @ByUserId          BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Lines INT = (SELECT COUNT(*) FROM @Items);

    IF @Lines = 0
        THROW 55400, N'Inventory.NothingToCommit|The order has no items.', 1;

    BEGIN TRAN;

    -- Active reservations of this session, per variant (locked).
    DECLARE @Held TABLE ([VariantId] BIGINT PRIMARY KEY, [Qty] INT);
    INSERT INTO @Held ([VariantId], [Qty])
    SELECT r.[VariantId], r.[Qty]
    FROM [inventory].[StockReservations] r WITH (UPDLOCK, ROWLOCK)
    WHERE r.[CheckoutSessionId] = @CheckoutSessionId AND r.[Status] = 1;

    -- Lines covered by the reservation: deduct from on-hand and from reserved.
    -- Lines not (fully) covered: the uncovered part must still be available.
    DECLARE @Plan TABLE ([VariantId] BIGINT PRIMARY KEY, [Qty] INT, [HeldQty] INT, [ReleaseQty] INT);
    INSERT INTO @Plan ([VariantId], [Qty], [HeldQty], [ReleaseQty])
    SELECT i.[VariantId], i.[Qty],
           CASE WHEN ISNULL(h.[Qty], 0) >= i.[Qty] THEN i.[Qty] ELSE ISNULL(h.[Qty], 0) END,
           ISNULL(h.[Qty], 0)
    FROM @Items i
    LEFT JOIN @Held h ON h.[VariantId] = i.[VariantId];

    -- Reserved stock is released in full (ReleaseQty) and the ordered quantity is taken from on-hand.
    UPDATE s
    SET [OnHand] = s.[OnHand] - p.[Qty],
        [Reserved] = s.[Reserved] - p.[ReleaseQty],
        [UpdatedAt] = @Now,
        [UpdatedBy] = @ByUserId
    FROM [inventory].[Stock] s WITH (UPDLOCK, ROWLOCK)
    JOIN @Plan p ON p.[VariantId] = s.[VariantId]
    WHERE s.[Reserved] >= p.[ReleaseQty]
      AND (s.[OnHand] - s.[Reserved]) + p.[ReleaseQty] >= p.[Qty];

    IF @@ROWCOUNT <> @Lines
        THROW 55409, N'Inventory.InsufficientStock|Sorry, one of the items sold out before the order could be placed.', 1;

    -- Reservations for variants no longer in the order are simply released (already counted in ReleaseQty only for
    -- ordered variants), so release the rest separately.
    UPDATE s
    SET [Reserved] = CASE WHEN s.[Reserved] >= h.[Qty] THEN s.[Reserved] - h.[Qty] ELSE 0 END, [UpdatedAt] = @Now
    FROM [inventory].[Stock] s
    JOIN @Held h ON h.[VariantId] = s.[VariantId]
    WHERE NOT EXISTS (SELECT 1 FROM @Items i WHERE i.[VariantId] = h.[VariantId]);

    UPDATE [inventory].[StockReservations]
    SET [Status] = 2, [UpdatedAt] = @Now
    WHERE [CheckoutSessionId] = @CheckoutSessionId AND [Status] = 1;

    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [RefType], [RefId], [ByUserId], [At])
    SELECT p.[VariantId], -p.[Qty], s.[OnHand], 4, 'Order', @OrderId, @ByUserId, @Now
    FROM @Plan p
    JOIN [inventory].[Stock] s ON s.[VariantId] = p.[VariantId];

    COMMIT;
END
GO

-- Stored Procedures/inventory/usp_Reservation_ExpireStale.sql
-- Background job (every minute): releases reservations whose ExpiresAt has passed, so abandoned checkouts do not
-- hold stock. Processes up to @BatchSize rows per call and returns how many were expired.
CREATE OR ALTER PROCEDURE [inventory].[usp_Reservation_ExpireStale]
    @BatchSize INT = 500
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Expired TABLE ([Id] BIGINT PRIMARY KEY, [VariantId] BIGINT, [Qty] INT);

    BEGIN TRAN;

    UPDATE TOP (@BatchSize) r
    SET [Status] = 4, [UpdatedAt] = @Now
    OUTPUT inserted.[Id], inserted.[VariantId], inserted.[Qty] INTO @Expired ([Id], [VariantId], [Qty])
    FROM [inventory].[StockReservations] r WITH (UPDLOCK, READPAST)
    WHERE r.[Status] = 1 AND r.[ExpiresAt] < @Now;

    UPDATE s
    SET [Reserved] = CASE WHEN s.[Reserved] >= x.[Qty] THEN s.[Reserved] - x.[Qty] ELSE 0 END,
        [UpdatedAt] = @Now
    FROM [inventory].[Stock] s
    JOIN (SELECT [VariantId], SUM([Qty]) AS [Qty] FROM @Expired GROUP BY [VariantId]) x ON x.[VariantId] = s.[VariantId];

    COMMIT;

    SELECT COUNT(*) AS [ExpiredCount] FROM @Expired;
END
GO

-- Stored Procedures/catalog/usp_Product_GetCards.sql
-- Product cards for the given ids, in the given order (wishlist, recently viewed). Only products a buyer can see now
-- (live, approved seller, active category) are returned; others are skipped.
-- Reads sellers.Sellers and inventory.Stock: public catalogue read.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_GetCards]
    @ProductIds [catalog].[IdListTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.[Id], p.[ProductCode], p.[Slug], p.[Name], p.[ShortDescription], p.[CategoryId], c.[Name] AS [CategoryName],
           c.[Slug] AS [CategorySlug], p.[BrandId], b.[Name] AS [BrandName], p.[SellerId], s.[StoreName] AS [SellerName],
           s.[Slug] AS [SellerSlug], s.[IsOfficialStore], p.[MinPrice] AS [Price], p.[MinPriceMrp] AS [Mrp],
           p.[MaxDiscountPercent], p.[VariantCount], p.[DefaultVariantId], p.[PrimaryImageUrl], p.[ImageNote],
           p.[AvgRating], p.[RatingCount], p.[IsFeatured],
           CAST(CASE WHEN EXISTS (SELECT 1 FROM [catalog].[ProductVariants] pv
                                  JOIN [inventory].[Stock] st ON st.[VariantId] = pv.[Id]
                                  WHERE pv.[ProductId] = p.[Id] AND pv.[IsDeleted] = 0 AND pv.[IsActive] = 1 AND st.[Available] > 0)
                     THEN 1 ELSE 0 END AS BIT) AS [InStock],
           p.[ApprovedAt]
    FROM @ProductIds i
    JOIN [catalog].[Products] p ON p.[Id] = i.[Id]
    JOIN [catalog].[Categories] c ON c.[Id] = p.[CategoryId] AND c.[IsActive] = 1
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId] AND s.[Status] = 5
    LEFT JOIN [catalog].[Brands] b ON b.[Id] = p.[BrandId]
    WHERE p.[Status] = 3 AND p.[IsDeleted] = 0
    ORDER BY i.[Ordinal];
END
GO

-- Stored Procedures/sellers/usp_Seller_GetContacts.sql
-- Who to notify for each seller (new order alerts): store name, owner mobile and email.
-- Reads identity.Users and people.Persons for the contact details (display/notification read, see README).
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_GetContacts]
    @SellerIds [catalog].[IdListTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;

    SELECT s.[Id] AS [SellerId], s.[SellerCode], s.[StoreName], s.[Slug],
           u.[MobileE164] AS [OwnerMobileE164],
           COALESCE(s.[SupportEmail], p.[Email], u.[Email]) AS [Email],
           p.[FirstName] AS [OwnerFirstName]
    FROM @SellerIds i
    JOIN [sellers].[Sellers] s ON s.[Id] = i.[Id]
    JOIN [identity].[Users] u ON u.[Id] = s.[OwnerUserId]
    LEFT JOIN [people].[Persons] p ON p.[Id] = u.[PersonId]
    ORDER BY i.[Ordinal];
END
GO

PRINT N'--- Seed data ---';
GO

-- Seed/promotions.Permissions_Coupons.sql

-- Seed (Phase 4): the promotions.manage admin permission (granted to Admin and SuperAdmin) and three sample
-- platform coupons for testing. Safe to re-run: rows are inserted only when missing.
-- Admins must sign in again after this runs so their token carries the new permission.
IF NOT EXISTS (SELECT 1 FROM [identity].[Permissions] WHERE [Code] = 'promotions.manage')
    INSERT INTO [identity].[Permissions] ([Code], [Description]) VALUES ('promotions.manage', N'Create and manage coupons');
GO

INSERT INTO [identity].[RolePermissions] ([RoleId], [PermissionId])
SELECT r.[RoleId], p.[Id]
FROM [identity].[Permissions] p
CROSS JOIN (VALUES (3), (4)) AS r ([RoleId])
WHERE p.[Code] = 'promotions.manage'
  AND NOT EXISTS (SELECT 1 FROM [identity].[RolePermissions] rp WHERE rp.[RoleId] = r.[RoleId] AND rp.[PermissionId] = p.[Id]);
GO

-- Sample coupons (platform funded, public). Change or deactivate them from Admin > Coupons.
INSERT INTO [promotions].[Coupons] ([Code], [Title], [Description], [Type], [Value], [MaxDiscount], [MinOrderValue], [StartsAt], [EndsAt],
                                    [TotalLimit], [PerUserLimit], [FundedBy], [IsPublic], [IsActive])
SELECT s.[Code], s.[Title], s.[Description], s.[Type], s.[Value], s.[MaxDiscount], s.[MinOrderValue], SYSUTCDATETIME(), NULL,
       s.[TotalLimit], s.[PerUserLimit], 1, 1, 1
FROM (VALUES
    ('WELCOME100', N'₹100 off your order', N'Flat ₹100 off on orders of ₹999 or more.', 1, 100.00, NULL, 999.00, NULL, 1),
    ('SAVE10',     N'10% off, up to ₹500', N'10% off on orders of ₹1,500 or more. Maximum discount ₹500.', 2, 10.00, 500.00, 1500.00, 1000, 3),
    ('FREESHIP',   N'Free delivery',       N'Free delivery on any order.', 3, 0.00, NULL, 0.00, NULL, NULL)
) AS s ([Code], [Title], [Description], [Type], [Value], [MaxDiscount], [MinOrderValue], [TotalLimit], [PerUserLimit])
WHERE NOT EXISTS (SELECT 1 FROM [promotions].[Coupons] c WHERE c.[Code] = s.[Code]);
GO

PRINT N'Phase 4 deployment complete.';
GO
