-- Phase 7: indexes on tables created in earlier phases, for the finance job and the reports.
-- The table files already contain them; this upgrade adds them to an existing database. Safe to run more than once.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SellerOrders_AwaitingPosting' AND object_id = OBJECT_ID(N'[ordering].[SellerOrders]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_SellerOrders_AwaitingPosting]
        ON [ordering].[SellerOrders] ([DeliveredAt] ASC)
        WHERE ([Status] = 7 AND [NetPayable] IS NULL);
    PRINT N'Created index IX_SellerOrders_AwaitingPosting';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_CodCollections_Unremitted' AND object_id = OBJECT_ID(N'[payments].[CodCollections]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_CodCollections_Unremitted]
        ON [payments].[CodCollections] ([CollectedAt] ASC)
        INCLUDE ([Amount])
        WHERE ([RemittedAt] IS NULL);
    PRINT N'Created index IX_CodCollections_Unremitted';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PaymentTransactions_CreatedAt' AND object_id = OBJECT_ID(N'[payments].[PaymentTransactions]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_PaymentTransactions_CreatedAt]
        ON [payments].[PaymentTransactions] ([CreatedAt] ASC)
        INCLUDE ([IntentId], [Amount], [Status], [Method]);
    PRINT N'Created index IX_PaymentTransactions_CreatedAt';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Refunds_CompletedAt' AND object_id = OBJECT_ID(N'[payments].[Refunds]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Refunds_CompletedAt]
        ON [payments].[Refunds] ([CompletedAt] ASC)
        INCLUDE ([Amount], [Method], [Gateway], [RefType])
        WHERE ([Status] = 3);
    PRINT N'Created index IX_Refunds_CompletedAt';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ReturnRequests_RequestedAt' AND object_id = OBJECT_ID(N'[ordering].[ReturnRequests]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ReturnRequests_RequestedAt]
        ON [ordering].[ReturnRequests] ([RequestedAt] ASC)
        INCLUDE ([SellerId], [Type], [Status], [ReasonCode], [RefundAmount]);
    PRINT N'Created index IX_ReturnRequests_RequestedAt';
END
GO
