-- Phase 5: new columns on tables created in Phase 4 (ordering.Orders, ordering.SellerOrders, ordering.OrderItems).
-- The table files in Tables/ordering already contain them; this upgrade adds them to an existing database.
-- Safe to run more than once: each column, constraint and index is added only when missing.
IF COL_LENGTH(N'[ordering].[Orders]', N'RefundedTotal') IS NULL
BEGIN
    ALTER TABLE [ordering].[Orders] ADD [RefundedTotal] DECIMAL (12, 2) NOT NULL CONSTRAINT [DF_Orders_RefundedTotal] DEFAULT (0);
    PRINT N'Added [ordering].[Orders].[RefundedTotal]';
END
GO

IF COL_LENGTH(N'[ordering].[Orders]', N'DeliveredAt') IS NULL
BEGIN
    ALTER TABLE [ordering].[Orders] ADD [DeliveredAt] DATETIME2 (3) NULL, [CancelledAt] DATETIME2 (3) NULL;
    PRINT N'Added [ordering].[Orders].[DeliveredAt], [CancelledAt]';
END
GO

IF COL_LENGTH(N'[ordering].[SellerOrders]', N'WeightGrams') IS NULL
BEGIN
    ALTER TABLE [ordering].[SellerOrders] ADD
        [WeightGrams]   INT            NULL,
        [LengthCm]      DECIMAL (6, 1) NULL,
        [BreadthCm]     DECIMAL (6, 1) NULL,
        [HeightCm]      DECIMAL (6, 1) NULL,
        [AcceptedAt]    DATETIME2 (3)  NULL,
        [PackedAt]      DATETIME2 (3)  NULL,
        [ReadyToShipAt] DATETIME2 (3)  NULL,
        [ShippedAt]     DATETIME2 (3)  NULL,
        [DeliveredAt]   DATETIME2 (3)  NULL,
        [CancelledAt]   DATETIME2 (3)  NULL;
    PRINT N'Added fulfilment columns to [ordering].[SellerOrders]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SellerOrders_Placed' AND object_id = OBJECT_ID(N'[ordering].[SellerOrders]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_SellerOrders_Placed]
        ON [ordering].[SellerOrders] ([Status] ASC, [CreatedAt] ASC)
        WHERE ([Status] = 1);
    PRINT N'Created index IX_SellerOrders_Placed';
END
GO

IF COL_LENGTH(N'[ordering].[OrderItems]', N'ReturnedQty') IS NULL
BEGIN
    ALTER TABLE [ordering].[OrderItems] ADD
        [ReturnedQty] INT           NOT NULL CONSTRAINT [DF_OrderItems_ReturnedQty] DEFAULT (0),
        [CancelledAt] DATETIME2 (3) NULL;
    PRINT N'Added [ordering].[OrderItems].[ReturnedQty], [CancelledAt]';
END
GO

IF OBJECT_ID(N'[ordering].[CK_OrderItems_ReturnedQty]', N'C') IS NULL
BEGIN
    ALTER TABLE [ordering].[OrderItems] ADD CONSTRAINT [CK_OrderItems_ReturnedQty] CHECK ([ReturnedQty] >= 0 AND [ReturnedQty] <= [Qty]);
    PRINT N'Added constraint CK_OrderItems_ReturnedQty';
END
GO
