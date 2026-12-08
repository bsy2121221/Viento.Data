-- Cash collected by the courier on delivery of a cash-on-delivery parcel (one row per seller order).
-- RemittedAt / RemittanceRef are filled in when the courier pays the cash to VIENTO (finance, Phase 7).
CREATE TABLE [payments].[CodCollections]
(
    [Id]            BIGINT          IDENTITY (1, 1) NOT NULL,
    [SellerOrderId] BIGINT          NOT NULL,
    [OrderId]       BIGINT          NOT NULL,
    [Amount]        DECIMAL (12, 2) NOT NULL,
    [CollectedAt]   DATETIME2 (3)   NOT NULL,
    [RemittedAt]    DATETIME2 (3)   NULL,
    [RemittanceRef] VARCHAR (60)    NULL,
    CONSTRAINT [PK_CodCollections] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UQ_CodCollections_SellerOrder] UNIQUE NONCLUSTERED ([SellerOrderId] ASC),
    CONSTRAINT [CK_CodCollections_Amount] CHECK ([Amount] >= 0)
);
GO

-- Cash the courier still has to remit (Phase 7 reconciliation).
CREATE NONCLUSTERED INDEX [IX_CodCollections_Unremitted]
    ON [payments].[CodCollections] ([CollectedAt] ASC)
    INCLUDE ([Amount])
    WHERE ([RemittedAt] IS NULL);
GO
