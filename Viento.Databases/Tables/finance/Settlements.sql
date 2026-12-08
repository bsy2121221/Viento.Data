-- A payout to a seller: every unsettled ledger entry available on or before PeriodTo, grouped together.
-- SettlementNumber (ST00000001) is derived from Id. Status: 1 = Pending (generated, waiting for the bank transfer),
-- 2 = Paid (UtrNumber and PaidAt recorded), 3 = Cancelled (its entries are released for the next settlement).
-- Gross = sales and other credits; Deductions = refunds, commission, GST on commission, TCS and debit adjustments
-- (positive number); NetAmount = Gross - Deductions (> 0). The bank details are a snapshot of the seller's primary
-- account when the settlement was generated (last 4 digits only).
CREATE TABLE [finance].[Settlements]
(
    [Id]               BIGINT          IDENTITY (1, 1) NOT NULL,
    [SettlementNumber] AS ('ST' + RIGHT('0000000' + CAST([Id] AS VARCHAR (19)), 8)) PERSISTED,
    [SellerId]         BIGINT          NOT NULL,
    [PeriodFrom]       DATETIME2 (3)   NULL,
    [PeriodTo]         DATETIME2 (3)   NOT NULL,
    [EntryCount]       INT             NOT NULL,
    [OrderCount]       INT             NOT NULL,
    [Gross]            DECIMAL (12, 2) NOT NULL,
    [Deductions]       DECIMAL (12, 2) NOT NULL,
    [NetAmount]        DECIMAL (12, 2) NOT NULL,
    [Status]           TINYINT         NOT NULL CONSTRAINT [DF_Settlements_Status] DEFAULT (1),
    [BankHolderName]   NVARCHAR (150)  NULL,
    [BankAccountLast4] CHAR (4)        NULL,
    [BankIfsc]         CHAR (11)       NULL,
    [BankName]         NVARCHAR (100)  NULL,
    [UtrNumber]        VARCHAR (40)    NULL,
    [PaidAt]           DATETIME2 (3)   NULL,
    [Note]             NVARCHAR (500)  NULL,
    [CreatedAt]        DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Settlements_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]        BIGINT          NULL,
    [UpdatedAt]        DATETIME2 (3)   NULL,
    [UpdatedBy]        BIGINT          NULL,
    [RowVer]           ROWVERSION      NOT NULL,
    CONSTRAINT [PK_Settlements] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_Settlements_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
    CONSTRAINT [CK_Settlements_Status] CHECK ([Status] IN (1, 2, 3)),
    CONSTRAINT [CK_Settlements_Amounts] CHECK ([Gross] >= 0 AND [Deductions] >= 0 AND [NetAmount] = [Gross] - [Deductions] AND [NetAmount] > 0),
    CONSTRAINT [CK_Settlements_Paid] CHECK ([Status] <> 2 OR ([UtrNumber] IS NOT NULL AND [PaidAt] IS NOT NULL))
);
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_Settlements_SettlementNumber]
    ON [finance].[Settlements] ([SettlementNumber] ASC);
GO

CREATE NONCLUSTERED INDEX [IX_Settlements_Seller]
    ON [finance].[Settlements] ([SellerId] ASC, [CreatedAt] DESC)
    INCLUDE ([Status], [NetAmount]);
GO

CREATE NONCLUSTERED INDEX [IX_Settlements_Status]
    ON [finance].[Settlements] ([Status] ASC, [CreatedAt] ASC);
GO

-- A UTR is the bank's reference for one transfer: it cannot be used for two paid settlements.
CREATE UNIQUE NONCLUSTERED INDEX [UX_Settlements_Utr]
    ON [finance].[Settlements] ([UtrNumber] ASC)
    WHERE ([UtrNumber] IS NOT NULL AND [Status] = 2);
GO
