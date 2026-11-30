-- The part of an order fulfilled by one seller (one per seller in the order). SubOrderNumber = OrderNumber + "-" + n.
-- Status: see ordering.OrderItems. Total = ItemsTotal - DiscountTotal + ShippingFee.
-- DiscountTotal is split by who funds it: PlatformDiscount (VIENTO coupon) and SellerDiscount (seller coupon).
-- Commission, Tcs and NetPayable are filled in by Finance (Phase 7) and stay NULL until then.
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
GO

CREATE NONCLUSTERED INDEX [IX_SellerOrders_SellerCreatedAt]
    ON [ordering].[SellerOrders] ([SellerId] ASC, [CreatedAt] DESC)
    INCLUDE ([Status], [Total]);
GO
