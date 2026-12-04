-- The lines (and quantities) in a return request. RefundAmount = the line total for the returned quantity (0 for an
-- exchange). Exchange: ExchangeVariantId is the replacement (the same variant, or another size/colour of the same
-- product at the same price).
CREATE TABLE [ordering].[ReturnItems]
(
    [Id]                  BIGINT          IDENTITY (1, 1) NOT NULL,
    [ReturnRequestId]     BIGINT          NOT NULL,
    [OrderItemId]         BIGINT          NOT NULL,
    [Qty]                 INT             NOT NULL,
    [RefundAmount]        DECIMAL (12, 2) NOT NULL,
    [ExchangeVariantId]   BIGINT          NULL,
    [ExchangeVariantText] NVARCHAR (120)  NULL,
    CONSTRAINT [PK_ReturnItems] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_ReturnItems_ReturnRequests] FOREIGN KEY ([ReturnRequestId]) REFERENCES [ordering].[ReturnRequests] ([Id]),
    CONSTRAINT [FK_ReturnItems_OrderItems] FOREIGN KEY ([OrderItemId]) REFERENCES [ordering].[OrderItems] ([Id]),
    CONSTRAINT [UQ_ReturnItems_Line] UNIQUE NONCLUSTERED ([ReturnRequestId] ASC, [OrderItemId] ASC),
    CONSTRAINT [CK_ReturnItems_Amounts] CHECK ([Qty] > 0 AND [RefundAmount] >= 0)
);
GO

CREATE NONCLUSTERED INDEX [IX_ReturnItems_OrderItem]
    ON [ordering].[ReturnItems] ([OrderItemId] ASC);
GO
