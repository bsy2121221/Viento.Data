-- A buyer's order. It is split into one ordering.SellerOrders row per seller.
-- OrderNumber: "VN" + yyMMdd + daily running number (VN2611300001). One order per checkout session (CheckoutSessionId
-- is unique), which makes placement idempotent: a repeated webhook or retry returns the same order.
-- Status (summary of the seller orders): see ordering.OrderItems. PaymentMethod: 1 = COD, 2 = Online.
-- PaymentStatus: 1 = Pending (COD, collected on delivery), 2 = Paid, 3 = Refunded, 4 = PartiallyRefunded.
-- Amounts: prices include GST. GrandTotal = ItemsTotal - DiscountTotal + ShippingTotal + CodFee. TaxTotal is the
-- GST contained in the item amounts (for information and invoices).
-- RefundedTotal = completed refunds (Phase 5); PaymentStatus becomes Refunded / PartiallyRefunded from it.
-- Buyer* columns are a snapshot of the buyer's contact details when the order was placed.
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
    [RefundedTotal]     DECIMAL (12, 2)  NOT NULL CONSTRAINT [DF_Orders_RefundedTotal] DEFAULT (0),
    [DeliveredAt]       DATETIME2 (3)    NULL,
    [CancelledAt]       DATETIME2 (3)    NULL,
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
GO

CREATE NONCLUSTERED INDEX [IX_Orders_UserPlacedAt]
    ON [ordering].[Orders] ([UserId] ASC, [PlacedAt] DESC);
GO

CREATE NONCLUSTERED INDEX [IX_Orders_PlacedAt]
    ON [ordering].[Orders] ([PlacedAt] DESC)
    INCLUDE ([Status], [PaymentStatus], [PaymentMethod], [GrandTotal]);
GO
