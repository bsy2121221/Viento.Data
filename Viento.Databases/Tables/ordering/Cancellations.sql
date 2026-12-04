-- One row per cancelled order line (a line is always cancelled in full). RequestId groups the lines cancelled together
-- by one action, and is also the refund's idempotency key.
-- RequestedBy: 1 = Customer, 2 = Seller, 3 = Admin, 4 = System (the seller did not accept in time).
-- Amount = the line total that is no longer payable (refunded when the order was paid online).
CREATE TABLE [ordering].[Cancellations]
(
    [Id]            BIGINT           IDENTITY (1, 1) NOT NULL,
    [RequestId]     UNIQUEIDENTIFIER NOT NULL,
    [OrderId]       BIGINT           NOT NULL,
    [SellerOrderId] BIGINT           NOT NULL,
    [OrderItemId]   BIGINT           NOT NULL,
    [Qty]           INT              NOT NULL,
    [Amount]        DECIMAL (12, 2)  NOT NULL,
    [RequestedBy]   TINYINT          NOT NULL,
    [ReasonCode]    VARCHAR (30)     NOT NULL,
    [Reason]        NVARCHAR (500)   NULL,
    [ByUserId]      BIGINT           NULL,
    [At]            DATETIME2 (3)    NOT NULL CONSTRAINT [DF_Cancellations_At] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_Cancellations] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_Cancellations_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
    CONSTRAINT [FK_Cancellations_SellerOrders] FOREIGN KEY ([SellerOrderId]) REFERENCES [ordering].[SellerOrders] ([Id]),
    CONSTRAINT [FK_Cancellations_OrderItems] FOREIGN KEY ([OrderItemId]) REFERENCES [ordering].[OrderItems] ([Id]),
    CONSTRAINT [UQ_Cancellations_OrderItem] UNIQUE NONCLUSTERED ([OrderItemId] ASC),
    CONSTRAINT [CK_Cancellations_RequestedBy] CHECK ([RequestedBy] BETWEEN 1 AND 4),
    CONSTRAINT [CK_Cancellations_Amounts] CHECK ([Qty] > 0 AND [Amount] >= 0)
);
GO

CREATE NONCLUSTERED INDEX [IX_Cancellations_Order]
    ON [ordering].[Cancellations] ([OrderId] ASC);
GO
