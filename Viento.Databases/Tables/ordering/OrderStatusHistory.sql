-- Every status change of an order, a seller order or an item (whichever ids are set).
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
GO

CREATE NONCLUSTERED INDEX [IX_OrderStatusHistory_Order]
    ON [ordering].[OrderStatusHistory] ([OrderId] ASC, [At] ASC);
GO
