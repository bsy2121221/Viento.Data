-- The seller's money account. Every amount VIENTO owes a seller (+) or deducts (-) is one row; the balance is the sum.
-- EntryType: 1 = Sale, 2 = Refund, 3 = Commission, 4 = CommissionGst, 5 = Tcs, 6 = ShippingFee (credit for
-- self-shipped parcels, or a shipping charge), 7 = Adjustment (by an admin, + or -), 8 = Payout (money sent; the
-- settlement it belongs to).
-- RefType / RefId: 'SellerOrder' (ordering.SellerOrders.Id), 'Settlement' (Payout rows), 'Manual' (adjustments).
-- AvailableOn: the entry can be settled from this time (return window closed + Finance:SettlementDelayDays).
-- SettlementId: the settlement that paid (or is paying) the entry; NULL = not settled yet.
CREATE TABLE [finance].[SellerLedger]
(
    [Id]             BIGINT          IDENTITY (1, 1) NOT NULL,
    [SellerId]       BIGINT          NOT NULL,
    [EntryType]      TINYINT         NOT NULL,
    [Amount]         DECIMAL (12, 2) NOT NULL,
    [Description]    NVARCHAR (300)  NOT NULL,
    [RefType]        VARCHAR (20)    NOT NULL,
    [RefId]          BIGINT          NULL,
    [SellerOrderId]  BIGINT          NULL,
    [OrderNumber]    VARCHAR (16)    NULL,
    [SubOrderNumber] VARCHAR (20)    NULL,
    [AvailableOn]    DATETIME2 (3)   NOT NULL,
    [SettlementId]   BIGINT          NULL,
    [CreatedAt]      DATETIME2 (3)   NOT NULL CONSTRAINT [DF_SellerLedger_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]      BIGINT          NULL,
    CONSTRAINT [PK_SellerLedger] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_SellerLedger_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
    CONSTRAINT [FK_SellerLedger_Settlements] FOREIGN KEY ([SettlementId]) REFERENCES [finance].[Settlements] ([Id]),
    CONSTRAINT [CK_SellerLedger_EntryType] CHECK ([EntryType] BETWEEN 1 AND 8),
    CONSTRAINT [CK_SellerLedger_RefType] CHECK ([RefType] IN ('SellerOrder', 'Settlement', 'Manual')),
    CONSTRAINT [CK_SellerLedger_Sign] CHECK ([Amount] <> 0
                                             AND ([EntryType] NOT IN (1) OR [Amount] > 0)
                                             AND ([EntryType] NOT IN (2, 3, 4, 5, 8) OR [Amount] < 0))
);
GO

-- The seller's statement (newest first) and the unsettled balance.
CREATE NONCLUSTERED INDEX [IX_SellerLedger_Seller]
    ON [finance].[SellerLedger] ([SellerId] ASC, [CreatedAt] DESC)
    INCLUDE ([EntryType], [Amount], [AvailableOn], [SettlementId]);
GO

-- Settlement generation: unsettled entries by availability.
CREATE NONCLUSTERED INDEX [IX_SellerLedger_Unsettled]
    ON [finance].[SellerLedger] ([SellerId] ASC, [AvailableOn] ASC)
    INCLUDE ([Amount], [EntryType], [SellerOrderId])
    WHERE ([SettlementId] IS NULL);
GO

CREATE NONCLUSTERED INDEX [IX_SellerLedger_Settlement]
    ON [finance].[SellerLedger] ([SettlementId] ASC)
    WHERE ([SettlementId] IS NOT NULL);
GO

-- One entry of each type per seller order (posting is idempotent).
CREATE UNIQUE NONCLUSTERED INDEX [UX_SellerLedger_SellerOrderType]
    ON [finance].[SellerLedger] ([SellerOrderId] ASC, [EntryType] ASC)
    WHERE ([SellerOrderId] IS NOT NULL AND [RefType] = 'SellerOrder');
GO
