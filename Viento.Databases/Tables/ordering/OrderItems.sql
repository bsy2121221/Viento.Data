-- An order line, with a snapshot of the product as it was sold (name, SKU, image, HSN, GST rate, prices).
-- Status (also used by SellerOrders and Orders): 1 = Placed, 2 = Confirmed, 3 = Packed, 4 = ReadyToShip, 5 = Shipped,
-- 6 = OutForDelivery, 7 = Delivered, 8 = Cancelled, 9 = ReturnRequested, 10 = Returned, 11 = RTO (returned to origin).
-- An active line follows its seller order's status; Cancelled lines stay 8; a delivered line in an open return is 9,
-- and 10 once its whole quantity has been returned and refunded. ReturnedQty = quantity in returns not rejected/cancelled.
-- LineTotal = UnitPrice * Qty - Discount (GST inclusive). TaxAmount = GST contained in LineTotal.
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
    [ReturnedQty]      INT             NOT NULL CONSTRAINT [DF_OrderItems_ReturnedQty] DEFAULT (0),
    [CancelledAt]      DATETIME2 (3)   NULL,
    [CreatedAt]        DATETIME2 (3)   NOT NULL CONSTRAINT [DF_OrderItems_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [UpdatedAt]        DATETIME2 (3)   NULL,
    CONSTRAINT [PK_OrderItems] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_OrderItems_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
    CONSTRAINT [FK_OrderItems_SellerOrders] FOREIGN KEY ([SellerOrderId]) REFERENCES [ordering].[SellerOrders] ([Id]),
    CONSTRAINT [FK_OrderItems_Variants] FOREIGN KEY ([VariantId]) REFERENCES [catalog].[ProductVariants] ([Id]),
    CONSTRAINT [CK_OrderItems_Status] CHECK ([Status] BETWEEN 1 AND 11),
    CONSTRAINT [CK_OrderItems_Qty] CHECK ([Qty] > 0),
    CONSTRAINT [CK_OrderItems_Amounts] CHECK ([UnitPrice] > 0 AND [Mrp] >= [UnitPrice] AND [Discount] >= 0 AND [TaxAmount] >= 0
                                              AND [LineTotal] = [UnitPrice] * [Qty] - [Discount] AND [LineTotal] >= 0),
    CONSTRAINT [CK_OrderItems_ReturnedQty] CHECK ([ReturnedQty] >= 0 AND [ReturnedQty] <= [Qty])
);
GO

CREATE NONCLUSTERED INDEX [IX_OrderItems_Order]
    ON [ordering].[OrderItems] ([OrderId] ASC);
GO

CREATE NONCLUSTERED INDEX [IX_OrderItems_SellerOrder]
    ON [ordering].[OrderItems] ([SellerOrderId] ASC);
GO
