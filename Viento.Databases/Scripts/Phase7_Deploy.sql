/* =====================================================================
   VIENTO - Phase 7 deployment script (Finance: commission, seller ledger, TCS, settlements and payouts;
   Dashboards and reports; Audit log)
   Run in SSMS against the Viento database, after the Phase 0 to 6 deploy scripts.
   Safe to run more than once: tables, indexes and types are created only if missing, procedures use
   CREATE OR ALTER, and seed rows are inserted only when missing (admin edits to templates and commission rules are kept).
   Generated from the individual files in this project; edit those, not this file.
   ===================================================================== */
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF SCHEMA_ID(N'finance') IS NULL
    EXEC (N'CREATE SCHEMA [finance] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'reporting') IS NULL
    EXEC (N'CREATE SCHEMA [reporting] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'audit') IS NULL
    EXEC (N'CREATE SCHEMA [audit] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'ordering') IS NULL
    EXEC (N'CREATE SCHEMA [ordering] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'payments') IS NULL
    EXEC (N'CREATE SCHEMA [payments] AUTHORIZATION [dbo];');
GO

PRINT N'--- Tables ---';
GO

-- Tables/finance/CommissionRules.sql
-- How much commission VIENTO keeps on a sale. Scope: 1 = Default (every sale), 2 = Category (CategoryId; also applies
-- to its sub-categories unless they have their own rule), 3 = Seller (SellerId; CategoryId optional = that seller in
-- that category only).
-- The rule used for an order line is the most specific one active on the day the order was placed:
-- seller + category > seller > category (nearest in the tree) > catalog.Categories.CommissionPercent > default.
-- Percent applies to the line value; FixedFee is charged once per seller order (from the seller rule, else the default
-- rule). EffectiveTo is exclusive (NULL = open ended).
IF OBJECT_ID(N'[finance].[CommissionRules]', N'U') IS NULL
BEGIN
    CREATE TABLE [finance].[CommissionRules]
    (
        [Id]            INT             IDENTITY (1, 1) NOT NULL,
        [Scope]         TINYINT         NOT NULL,
        [CategoryId]    INT             NULL,
        [SellerId]      BIGINT          NULL,
        [Percent]       DECIMAL (5, 2)  NOT NULL,
        [FixedFee]      DECIMAL (12, 2) NOT NULL CONSTRAINT [DF_CommissionRules_FixedFee] DEFAULT (0),
        [EffectiveFrom] DATETIME2 (3)   NOT NULL,
        [EffectiveTo]   DATETIME2 (3)   NULL,
        [IsActive]      BIT             NOT NULL CONSTRAINT [DF_CommissionRules_IsActive] DEFAULT (1),
        [Note]          NVARCHAR (300)  NULL,
        [CreatedAt]     DATETIME2 (3)   NOT NULL CONSTRAINT [DF_CommissionRules_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy]     BIGINT          NULL,
        [UpdatedAt]     DATETIME2 (3)   NULL,
        [UpdatedBy]     BIGINT          NULL,
        [RowVer]        ROWVERSION      NOT NULL,
        CONSTRAINT [PK_CommissionRules] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_CommissionRules_Categories] FOREIGN KEY ([CategoryId]) REFERENCES [catalog].[Categories] ([Id]),
        CONSTRAINT [FK_CommissionRules_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [CK_CommissionRules_Scope] CHECK (([Scope] = 1 AND [CategoryId] IS NULL AND [SellerId] IS NULL)
                                                  OR ([Scope] = 2 AND [CategoryId] IS NOT NULL AND [SellerId] IS NULL)
                                                  OR ([Scope] = 3 AND [SellerId] IS NOT NULL)),
        CONSTRAINT [CK_CommissionRules_Amounts] CHECK ([Percent] BETWEEN 0 AND 50 AND [FixedFee] BETWEEN 0 AND 10000),
        CONSTRAINT [CK_CommissionRules_Dates] CHECK ([EffectiveTo] IS NULL OR [EffectiveTo] > [EffectiveFrom])
    );
    PRINT N'Created [finance].[CommissionRules]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_CommissionRules_Scope' AND object_id = OBJECT_ID(N'[finance].[CommissionRules]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_CommissionRules_Scope]
        ON [finance].[CommissionRules] ([Scope] ASC, [SellerId] ASC, [CategoryId] ASC, [EffectiveFrom] DESC);
    PRINT N'Created index IX_CommissionRules_Scope';
END
GO

-- Tables/finance/Settlements.sql
-- A payout to a seller: every unsettled ledger entry available on or before PeriodTo, grouped together.
-- SettlementNumber (ST00000001) is derived from Id. Status: 1 = Pending (generated, waiting for the bank transfer),
-- 2 = Paid (UtrNumber and PaidAt recorded), 3 = Cancelled (its entries are released for the next settlement).
-- Gross = sales and other credits; Deductions = refunds, commission, GST on commission, TCS and debit adjustments
-- (positive number); NetAmount = Gross - Deductions (> 0). The bank details are a snapshot of the seller's primary
-- account when the settlement was generated (last 4 digits only).
IF OBJECT_ID(N'[finance].[Settlements]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [finance].[Settlements]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Settlements_SettlementNumber' AND object_id = OBJECT_ID(N'[finance].[Settlements]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_Settlements_SettlementNumber]
        ON [finance].[Settlements] ([SettlementNumber] ASC);
    PRINT N'Created index UX_Settlements_SettlementNumber';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Settlements_Seller' AND object_id = OBJECT_ID(N'[finance].[Settlements]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Settlements_Seller]
        ON [finance].[Settlements] ([SellerId] ASC, [CreatedAt] DESC)
        INCLUDE ([Status], [NetAmount]);
    PRINT N'Created index IX_Settlements_Seller';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Settlements_Status' AND object_id = OBJECT_ID(N'[finance].[Settlements]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Settlements_Status]
        ON [finance].[Settlements] ([Status] ASC, [CreatedAt] ASC);
    PRINT N'Created index IX_Settlements_Status';
END
GO

-- A UTR is the bank's reference for one transfer: it cannot be used for two paid settlements.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Settlements_Utr' AND object_id = OBJECT_ID(N'[finance].[Settlements]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_Settlements_Utr]
        ON [finance].[Settlements] ([UtrNumber] ASC)
        WHERE ([UtrNumber] IS NOT NULL AND [Status] = 2);
    PRINT N'Created index UX_Settlements_Utr';
END
GO

-- Tables/finance/SellerLedger.sql
-- The seller's money account. Every amount VIENTO owes a seller (+) or deducts (-) is one row; the balance is the sum.
-- EntryType: 1 = Sale, 2 = Refund, 3 = Commission, 4 = CommissionGst, 5 = Tcs, 6 = ShippingFee (credit for
-- self-shipped parcels, or a shipping charge), 7 = Adjustment (by an admin, + or -), 8 = Payout (money sent; the
-- settlement it belongs to).
-- RefType / RefId: 'SellerOrder' (ordering.SellerOrders.Id), 'Settlement' (Payout rows), 'Manual' (adjustments).
-- AvailableOn: the entry can be settled from this time (return window closed + Finance:SettlementDelayDays).
-- SettlementId: the settlement that paid (or is paying) the entry; NULL = not settled yet.
IF OBJECT_ID(N'[finance].[SellerLedger]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [finance].[SellerLedger]';
END
GO

-- The seller's statement (newest first) and the unsettled balance.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SellerLedger_Seller' AND object_id = OBJECT_ID(N'[finance].[SellerLedger]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_SellerLedger_Seller]
        ON [finance].[SellerLedger] ([SellerId] ASC, [CreatedAt] DESC)
        INCLUDE ([EntryType], [Amount], [AvailableOn], [SettlementId]);
    PRINT N'Created index IX_SellerLedger_Seller';
END
GO

-- Settlement generation: unsettled entries by availability.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SellerLedger_Unsettled' AND object_id = OBJECT_ID(N'[finance].[SellerLedger]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_SellerLedger_Unsettled]
        ON [finance].[SellerLedger] ([SellerId] ASC, [AvailableOn] ASC)
        INCLUDE ([Amount], [EntryType], [SellerOrderId])
        WHERE ([SettlementId] IS NULL);
    PRINT N'Created index IX_SellerLedger_Unsettled';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SellerLedger_Settlement' AND object_id = OBJECT_ID(N'[finance].[SellerLedger]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_SellerLedger_Settlement]
        ON [finance].[SellerLedger] ([SettlementId] ASC)
        WHERE ([SettlementId] IS NOT NULL);
    PRINT N'Created index IX_SellerLedger_Settlement';
END
GO

-- One entry of each type per seller order (posting is idempotent).
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_SellerLedger_SellerOrderType' AND object_id = OBJECT_ID(N'[finance].[SellerLedger]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_SellerLedger_SellerOrderType]
        ON [finance].[SellerLedger] ([SellerOrderId] ASC, [EntryType] ASC)
        WHERE ([SellerOrderId] IS NOT NULL AND [RefType] = 'SellerOrder');
    PRINT N'Created index UX_SellerLedger_SellerOrderType';
END
GO

-- Tables/finance/SellerOrderPostings.sql
-- One row per seller order whose money has been posted to the seller ledger (after delivery, once the return window
-- has closed and no return is open). The primary key makes posting idempotent: a seller order is posted once.
-- Amounts (all positive numbers, the sign is in the ledger):
--   SaleAmount     = value of the delivered lines (what the buyer paid + the VIENTO-funded discount on them)
--   RefundAmount   = value of the returned and refunded quantity
--   Commission     = percent commission on the net value + the fixed fee; CommissionGst = GST charged on it
--   Tcs            = GST TCS (section 52) on the net taxable value (net value excluding GST)
--   ShippingCredit = the buyer's delivery fee passed to the seller (self-shipped parcels only)
--   NetAmount      = SaleAmount - RefundAmount - Commission - CommissionGst - Tcs + ShippingCredit (can be negative)
-- Detail is the calculation per line (JSON) for statements and support.
IF OBJECT_ID(N'[finance].[SellerOrderPostings]', N'U') IS NULL
BEGIN
    CREATE TABLE [finance].[SellerOrderPostings]
    (
        [SellerOrderId]     BIGINT          NOT NULL,
        [SellerId]          BIGINT          NOT NULL,
        [OrderId]           BIGINT          NOT NULL,
        [OrderNumber]       VARCHAR (16)    NOT NULL,
        [SubOrderNumber]    VARCHAR (20)    NOT NULL,
        [PlacedAt]          DATETIME2 (3)   NOT NULL,
        [DeliveredAt]       DATETIME2 (3)   NOT NULL,
        [ReturnWindowEndAt] DATETIME2 (3)   NOT NULL,
        [SaleAmount]        DECIMAL (12, 2) NOT NULL,
        [RefundAmount]      DECIMAL (12, 2) NOT NULL,
        [TaxableValue]      DECIMAL (12, 2) NOT NULL,
        [Commission]        DECIMAL (12, 2) NOT NULL,
        [CommissionGst]     DECIMAL (12, 2) NOT NULL,
        [Tcs]               DECIMAL (12, 2) NOT NULL,
        [ShippingCredit]    DECIMAL (12, 2) NOT NULL,
        [NetAmount]         DECIMAL (12, 2) NOT NULL,
        [TcsPercent]        DECIMAL (5, 2)  NOT NULL,
        [Detail]            NVARCHAR (MAX)  NULL,
        [PostedAt]          DATETIME2 (3)   NOT NULL CONSTRAINT [DF_SellerOrderPostings_PostedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_SellerOrderPostings] PRIMARY KEY CLUSTERED ([SellerOrderId] ASC),
        CONSTRAINT [FK_SellerOrderPostings_SellerOrders] FOREIGN KEY ([SellerOrderId]) REFERENCES [ordering].[SellerOrders] ([Id]),
        CONSTRAINT [FK_SellerOrderPostings_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [CK_SellerOrderPostings_Amounts] CHECK ([SaleAmount] >= 0 AND [RefundAmount] >= 0 AND [RefundAmount] <= [SaleAmount]
                                                         AND [TaxableValue] >= 0 AND [Commission] >= 0 AND [CommissionGst] >= 0
                                                         AND [Tcs] >= 0 AND [ShippingCredit] >= 0
                                                         AND [NetAmount] = [SaleAmount] - [RefundAmount] - [Commission] - [CommissionGst]
                                                                           - [Tcs] + [ShippingCredit])
    );
    PRINT N'Created [finance].[SellerOrderPostings]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SellerOrderPostings_SellerPostedAt' AND object_id = OBJECT_ID(N'[finance].[SellerOrderPostings]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_SellerOrderPostings_SellerPostedAt]
        ON [finance].[SellerOrderPostings] ([SellerId] ASC, [PostedAt] DESC);
    PRINT N'Created index IX_SellerOrderPostings_SellerPostedAt';
END
GO

-- Commission and TCS reports by month.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SellerOrderPostings_PostedAt' AND object_id = OBJECT_ID(N'[finance].[SellerOrderPostings]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_SellerOrderPostings_PostedAt]
        ON [finance].[SellerOrderPostings] ([PostedAt] ASC)
        INCLUDE ([SellerId], [SaleAmount], [RefundAmount], [TaxableValue], [Commission], [CommissionGst], [Tcs], [ShippingCredit], [NetAmount]);
    PRINT N'Created index IX_SellerOrderPostings_PostedAt';
END
GO

-- Tables/audit/AuditLog.sql
-- Who changed what in the admin panel (and important finance actions). Written by the API for every admin request
-- that changes data, plus explicit entries with old/new values for finance actions. Never updated or deleted.
-- Action: e.g. 'POST admin/settlements/{id}/mark-paid' or 'finance.settlement.paid'. EntityType / EntityId: what was
-- touched (e.g. 'settlements', '12'). OldValues / NewValues: JSON (no secrets: bank numbers, OTPs and tokens are never
-- written). StatusCode: the HTTP status the API returned (NULL for explicit entries). IpHash: keyed hash, not the IP.
IF OBJECT_ID(N'[audit].[AuditLog]', N'U') IS NULL
BEGIN
    CREATE TABLE [audit].[AuditLog]
    (
        [Id]            BIGINT          IDENTITY (1, 1) NOT NULL,
        [UserId]        BIGINT          NULL,
        [UserName]      NVARCHAR (150)  NULL,
        [Action]        VARCHAR (200)   NOT NULL,
        [EntityType]    VARCHAR (60)    NULL,
        [EntityId]      VARCHAR (60)    NULL,
        [OldValues]     NVARCHAR (MAX)  NULL,
        [NewValues]     NVARCHAR (MAX)  NULL,
        [StatusCode]    SMALLINT        NULL,
        [CorrelationId] VARCHAR (64)    NULL,
        [IpHash]        CHAR (64)       NULL,
        [At]            DATETIME2 (3)   NOT NULL CONSTRAINT [DF_AuditLog_At] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_AuditLog] PRIMARY KEY CLUSTERED ([Id] ASC)
    );
    PRINT N'Created [audit].[AuditLog]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_AuditLog_At' AND object_id = OBJECT_ID(N'[audit].[AuditLog]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_AuditLog_At]
        ON [audit].[AuditLog] ([At] DESC);
    PRINT N'Created index IX_AuditLog_At';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_AuditLog_User' AND object_id = OBJECT_ID(N'[audit].[AuditLog]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_AuditLog_User]
        ON [audit].[AuditLog] ([UserId] ASC, [At] DESC);
    PRINT N'Created index IX_AuditLog_User';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_AuditLog_Entity' AND object_id = OBJECT_ID(N'[audit].[AuditLog]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_AuditLog_Entity]
        ON [audit].[AuditLog] ([EntityType] ASC, [EntityId] ASC, [At] DESC);
    PRINT N'Created index IX_AuditLog_Entity';
END
GO

PRINT N'--- Indexes on existing tables ---';
GO

-- Upgrade/Phase7_ExistingTables.sql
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

PRINT N'--- Table types ---';
GO

-- Types/finance/LedgerEntryTvp.sql
-- The ledger entries for one seller order, calculated by the API (finance.usp_Ledger_PostSellerOrder).
IF TYPE_ID(N'[finance].[LedgerEntryTvp]') IS NULL
BEGIN
    CREATE TYPE [finance].[LedgerEntryTvp] AS TABLE
    (
        [EntryType]   TINYINT         NOT NULL,
        [Amount]      DECIMAL (12, 2) NOT NULL,
        [Description] NVARCHAR (300)  NOT NULL
    );
    PRINT N'Created type [finance].[LedgerEntryTvp]';
END
GO

PRINT N'--- Stored procedures ---';
GO

-- Stored Procedures/finance/usp_CommissionRule_List.sql
-- Commission rules for the admin screen and for the commission calculator (@ActiveOnly = 1: every active rule, the
-- API picks the one in force on the order date). Filters: @Scope, @SellerId, @CategoryId.
-- Reads catalog.Categories and sellers.Sellers for the names (display read, see README).
CREATE OR ALTER PROCEDURE [finance].[usp_CommissionRule_List]
    @ActiveOnly BIT     = 0,
    @Scope      TINYINT = NULL,
    @SellerId   BIGINT  = NULL,
    @CategoryId INT     = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT r.[Id], r.[Scope], r.[CategoryId], c.[Name] AS [CategoryName], r.[SellerId], s.[StoreName] AS [SellerName],
           s.[SellerCode], r.[Percent], r.[FixedFee], r.[EffectiveFrom], r.[EffectiveTo], r.[IsActive], r.[Note],
           r.[CreatedAt], r.[UpdatedAt], r.[RowVer]
    FROM [finance].[CommissionRules] r
    LEFT JOIN [catalog].[Categories] c ON c.[Id] = r.[CategoryId]
    LEFT JOIN [sellers].[Sellers] s ON s.[Id] = r.[SellerId]
    WHERE (@ActiveOnly = 0 OR r.[IsActive] = 1)
      AND (@Scope IS NULL OR r.[Scope] = @Scope)
      AND (@SellerId IS NULL OR r.[SellerId] = @SellerId)
      AND (@CategoryId IS NULL OR r.[CategoryId] = @CategoryId)
    ORDER BY r.[Scope], s.[StoreName], c.[Name], r.[EffectiveFrom] DESC, r.[Id] DESC;
END
GO

-- Stored Procedures/finance/usp_CommissionRule_Save.sql
-- Creates (@Id NULL) or updates a commission rule. Two active rules for the same scope, seller and category may not
-- overlap in time (62409). Updating needs the RowVer that was read (62409 when someone else changed it).
-- Changing a rule never changes seller orders already posted: their commission is stored in finance.SellerOrderPostings.
CREATE OR ALTER PROCEDURE [finance].[usp_CommissionRule_Save]
    @Id            INT             = NULL,
    @Scope         TINYINT,
    @CategoryId    INT             = NULL,
    @SellerId      BIGINT          = NULL,
    @Percent       DECIMAL (5, 2),
    @FixedFee      DECIMAL (12, 2) = 0,
    @EffectiveFrom DATETIME2 (3),
    @EffectiveTo   DATETIME2 (3)   = NULL,
    @IsActive      BIT             = 1,
    @Note          NVARCHAR (300)  = NULL,
    @ByUserId      BIGINT,
    @RowVer        BINARY (8)      = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Scope NOT IN (1, 2, 3)
        THROW 62400, N'Finance.InvalidScope|Choose default, category or seller.', 1;
    IF (@Scope = 1 AND (@CategoryId IS NOT NULL OR @SellerId IS NOT NULL))
       OR (@Scope = 2 AND (@CategoryId IS NULL OR @SellerId IS NOT NULL))
       OR (@Scope = 3 AND @SellerId IS NULL)
        THROW 62400, N'Finance.InvalidScope|A category rule needs a category; a seller rule needs a seller.', 1;
    IF @Percent NOT BETWEEN 0 AND 50 OR ISNULL(@FixedFee, 0) NOT BETWEEN 0 AND 10000
        THROW 62400, N'Finance.InvalidCommission|Commission must be 0-50% with a fixed fee of 0-10,000.', 1;
    IF @EffectiveTo IS NOT NULL AND @EffectiveTo <= @EffectiveFrom
        THROW 62400, N'Finance.InvalidDates|The end date must be after the start date.', 1;
    IF @CategoryId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [Id] = @CategoryId)
        THROW 62404, N'Finance.CategoryNotFound|Category not found.', 1;
    IF @SellerId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [sellers].[Sellers] WHERE [Id] = @SellerId)
        THROW 62404, N'Finance.SellerNotFound|Seller not found.', 1;

    BEGIN TRAN;

    IF @IsActive = 1 AND EXISTS (
        SELECT 1 FROM [finance].[CommissionRules] r WITH (UPDLOCK, HOLDLOCK)
        WHERE r.[IsActive] = 1 AND (@Id IS NULL OR r.[Id] <> @Id)
          AND r.[Scope] = @Scope
          AND ISNULL(r.[SellerId], 0) = ISNULL(@SellerId, 0)
          AND ISNULL(r.[CategoryId], 0) = ISNULL(@CategoryId, 0)
          AND r.[EffectiveFrom] < ISNULL(@EffectiveTo, '9999-12-31')
          AND ISNULL(r.[EffectiveTo], '9999-12-31') > @EffectiveFrom)
        THROW 62409, N'Finance.RuleOverlaps|Another active rule for the same seller/category covers these dates. End it first.', 1;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [finance].[CommissionRules] ([Scope], [CategoryId], [SellerId], [Percent], [FixedFee], [EffectiveFrom],
                                                 [EffectiveTo], [IsActive], [Note], [CreatedBy])
        VALUES (@Scope, @CategoryId, @SellerId, @Percent, ISNULL(@FixedFee, 0), @EffectiveFrom, @EffectiveTo, @IsActive, @Note, @ByUserId);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        UPDATE [finance].[CommissionRules]
        SET [Scope] = @Scope, [CategoryId] = @CategoryId, [SellerId] = @SellerId, [Percent] = @Percent,
            [FixedFee] = ISNULL(@FixedFee, 0), [EffectiveFrom] = @EffectiveFrom, [EffectiveTo] = @EffectiveTo,
            [IsActive] = @IsActive, [Note] = @Note, [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @ByUserId
        WHERE [Id] = @Id AND (@RowVer IS NULL OR [RowVer] = @RowVer);

        IF @@ROWCOUNT = 0
        BEGIN
            IF EXISTS (SELECT 1 FROM [finance].[CommissionRules] WHERE [Id] = @Id)
                THROW 62409, N'Finance.Concurrency|This rule was changed by someone else. Reload and try again.', 1;
            THROW 62404, N'Finance.RuleNotFound|Commission rule not found.', 1;
        END
    END

    COMMIT;

    SELECT @Id AS [Id];
END
GO

-- Stored Procedures/finance/usp_CommissionRule_Delete.sql
-- Deletes a commission rule. Posted seller orders keep their stored commission. To stop a rule from a date while
-- keeping its history, set EffectiveTo instead.
CREATE OR ALTER PROCEDURE [finance].[usp_CommissionRule_Delete]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM [finance].[CommissionRules] WHERE [Id] = @Id;
    IF @@ROWCOUNT = 0
        THROW 62404, N'Finance.RuleNotFound|Commission rule not found.', 1;
END
GO

-- Stored Procedures/finance/usp_Ledger_PostSellerOrder.sql
-- Posts the money of one delivered seller order to the seller ledger (called by the finance job in the same unit of
-- work as ordering.usp_SellerOrder_SetFinance). The API calculates the amounts and the entries; this procedure checks
-- that they add up and writes them once: a seller order that is already posted returns Posted = 0 and changes nothing.
CREATE OR ALTER PROCEDURE [finance].[usp_Ledger_PostSellerOrder]
    @SellerOrderId     BIGINT,
    @SellerId          BIGINT,
    @OrderId           BIGINT,
    @OrderNumber       VARCHAR (16),
    @SubOrderNumber    VARCHAR (20),
    @PlacedAt          DATETIME2 (3),
    @DeliveredAt       DATETIME2 (3),
    @ReturnWindowEndAt DATETIME2 (3),
    @SaleAmount        DECIMAL (12, 2),
    @RefundAmount      DECIMAL (12, 2),
    @TaxableValue      DECIMAL (12, 2),
    @Commission        DECIMAL (12, 2),
    @CommissionGst     DECIMAL (12, 2),
    @Tcs               DECIMAL (12, 2),
    @ShippingCredit    DECIMAL (12, 2),
    @NetAmount         DECIMAL (12, 2),
    @TcsPercent        DECIMAL (5, 2),
    @AvailableOn       DATETIME2 (3),
    @Detail            NVARCHAR (MAX) = NULL,
    @Entries           [finance].[LedgerEntryTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @NetAmount <> @SaleAmount - @RefundAmount - @Commission - @CommissionGst - @Tcs + @ShippingCredit
        THROW 62400, N'Finance.TotalsMismatch|The posting amounts do not add up.', 1;
    IF ISNULL((SELECT SUM([Amount]) FROM @Entries), 0) <> @NetAmount
        THROW 62400, N'Finance.EntriesMismatch|The ledger entries do not add up to the net amount.', 1;
    IF EXISTS (SELECT 1 FROM @Entries WHERE [Amount] = 0 OR [EntryType] NOT IN (1, 2, 3, 4, 5, 6)
               OR ([EntryType] = 1 AND [Amount] < 0) OR ([EntryType] IN (2, 3, 4, 5) AND [Amount] > 0))
        THROW 62400, N'Finance.InvalidEntry|A ledger entry has the wrong type or sign.', 1;
    IF EXISTS (SELECT [EntryType] FROM @Entries GROUP BY [EntryType] HAVING COUNT(*) > 1)
        THROW 62400, N'Finance.DuplicateEntry|One entry of each type per seller order.', 1;

    BEGIN TRAN;

    IF EXISTS (SELECT 1 FROM [finance].[SellerOrderPostings] WITH (UPDLOCK, HOLDLOCK) WHERE [SellerOrderId] = @SellerOrderId)
    BEGIN
        COMMIT;
        SELECT CAST(0 AS BIT) AS [Posted], @SellerOrderId AS [SellerOrderId];
        RETURN;
    END

    INSERT INTO [finance].[SellerOrderPostings] ([SellerOrderId], [SellerId], [OrderId], [OrderNumber], [SubOrderNumber], [PlacedAt],
        [DeliveredAt], [ReturnWindowEndAt], [SaleAmount], [RefundAmount], [TaxableValue], [Commission], [CommissionGst], [Tcs],
        [ShippingCredit], [NetAmount], [TcsPercent], [Detail])
    VALUES (@SellerOrderId, @SellerId, @OrderId, @OrderNumber, @SubOrderNumber, @PlacedAt, @DeliveredAt, @ReturnWindowEndAt,
        @SaleAmount, @RefundAmount, @TaxableValue, @Commission, @CommissionGst, @Tcs, @ShippingCredit, @NetAmount, @TcsPercent, @Detail);

    INSERT INTO [finance].[SellerLedger] ([SellerId], [EntryType], [Amount], [Description], [RefType], [RefId], [SellerOrderId],
                                          [OrderNumber], [SubOrderNumber], [AvailableOn])
    SELECT @SellerId, e.[EntryType], e.[Amount], e.[Description], 'SellerOrder', @SellerOrderId, @SellerOrderId,
           @OrderNumber, @SubOrderNumber, @AvailableOn
    FROM @Entries e
    ORDER BY e.[EntryType];

    COMMIT;

    SELECT CAST(1 AS BIT) AS [Posted], @SellerOrderId AS [SellerOrderId];
END
GO

-- Stored Procedures/finance/usp_Ledger_List.sql
-- Ledger entries, newest first, with the seller's running balance (the balance after each entry).
-- @SellerId: one seller (seller statement / admin seller view); NULL = all sellers.
-- @EntryType filters one type. @Settled: 1 = in a settlement, 0 = not settled yet, NULL = all.
-- @From / @To (UTC, @To exclusive) filter CreatedAt. @Search matches the order, sub-order or settlement number.
-- Reads sellers.Sellers for the store name (display read).
CREATE OR ALTER PROCEDURE [finance].[usp_Ledger_List]
    @SellerId   BIGINT         = NULL,
    @EntryType  TINYINT        = NULL,
    @Settled    BIT            = NULL,
    @From       DATETIME2 (3)  = NULL,
    @To         DATETIME2 (3)  = NULL,
    @Search     NVARCHAR (40)  = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 50,
    @SortBy     VARCHAR (20)   = NULL,
    @SortDir    VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (50) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                          ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Asc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 1 ELSE 0 END;

    ;WITH l AS
    (
        SELECT e.[Id], e.[SellerId], e.[EntryType], e.[Amount], e.[Description], e.[RefType], e.[RefId], e.[SellerOrderId],
               e.[OrderNumber], e.[SubOrderNumber], e.[AvailableOn], e.[SettlementId], e.[CreatedAt],
               SUM(e.[Amount]) OVER (PARTITION BY e.[SellerId] ORDER BY e.[Id] ROWS UNBOUNDED PRECEDING) AS [Balance]
        FROM [finance].[SellerLedger] e
        WHERE (@SellerId IS NULL OR e.[SellerId] = @SellerId)
    )
    SELECT l.[Id], l.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], l.[EntryType], l.[Amount], l.[Balance],
           l.[Description], l.[RefType], l.[RefId], l.[SellerOrderId], l.[OrderNumber], l.[SubOrderNumber], l.[AvailableOn],
           l.[SettlementId], st.[SettlementNumber], st.[Status] AS [SettlementStatus], l.[CreatedAt]
    FROM l
    JOIN [sellers].[Sellers] s ON s.[Id] = l.[SellerId]
    LEFT JOIN [finance].[Settlements] st ON st.[Id] = l.[SettlementId]
    WHERE (@EntryType IS NULL OR l.[EntryType] = @EntryType)
      AND (@Settled IS NULL OR (@Settled = 1 AND l.[SettlementId] IS NOT NULL) OR (@Settled = 0 AND l.[SettlementId] IS NULL))
      AND (@From IS NULL OR l.[CreatedAt] >= @From)
      AND (@To IS NULL OR l.[CreatedAt] < @To)
      AND (@Pattern IS NULL OR l.[OrderNumber] LIKE @Pattern OR l.[SubOrderNumber] LIKE @Pattern OR st.[SettlementNumber] LIKE @Pattern)
    ORDER BY
        CASE WHEN @Asc = 1 THEN l.[Id] END ASC,
        CASE WHEN @Asc = 0 THEN l.[Id] END DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [finance].[SellerLedger] l
    LEFT JOIN [finance].[Settlements] st ON st.[Id] = l.[SettlementId]
    WHERE (@SellerId IS NULL OR l.[SellerId] = @SellerId)
      AND (@EntryType IS NULL OR l.[EntryType] = @EntryType)
      AND (@Settled IS NULL OR (@Settled = 1 AND l.[SettlementId] IS NOT NULL) OR (@Settled = 0 AND l.[SettlementId] IS NULL))
      AND (@From IS NULL OR l.[CreatedAt] >= @From)
      AND (@To IS NULL OR l.[CreatedAt] < @To)
      AND (@Pattern IS NULL OR l.[OrderNumber] LIKE @Pattern OR l.[SubOrderNumber] LIKE @Pattern OR st.[SettlementNumber] LIKE @Pattern);
END
GO

-- Stored Procedures/finance/usp_Ledger_Balance.sql
-- A seller's money summary at @Now (UTC):
--   Available    = unsettled entries that can be settled now (AvailableOn <= @Now)
--   OnHold       = unsettled entries still inside the hold period (AvailableOn > @Now), with the next release date
--   InSettlement = generated settlements waiting for the bank transfer
--   PaidTotal    = all paid settlements; LastPaid* = the latest one
--   Lifetime sales, refunds, commission and TCS from the postings.
--   AwaitingPosting* = delivered seller orders still inside the return window (not in the ledger yet); reads
--   ordering.SellerOrders (finance read, see README).
CREATE OR ALTER PROCEDURE [finance].[usp_Ledger_Balance]
    @SellerId BIGINT,
    @Now      DATETIME2 (3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Now = ISNULL(@Now, SYSUTCDATETIME());

    SELECT
        @SellerId AS [SellerId],
        ISNULL((SELECT SUM([Amount]) FROM [finance].[SellerLedger] WHERE [SellerId] = @SellerId AND [SettlementId] IS NULL AND [AvailableOn] <= @Now), 0) AS [Available],
        ISNULL((SELECT SUM([Amount]) FROM [finance].[SellerLedger] WHERE [SellerId] = @SellerId AND [SettlementId] IS NULL AND [AvailableOn] > @Now), 0) AS [OnHold],
        (SELECT MIN([AvailableOn]) FROM [finance].[SellerLedger] WHERE [SellerId] = @SellerId AND [SettlementId] IS NULL AND [AvailableOn] > @Now) AS [NextReleaseAt],
        ISNULL((SELECT SUM([NetAmount]) FROM [finance].[Settlements] WHERE [SellerId] = @SellerId AND [Status] = 1), 0) AS [InSettlement],
        (SELECT COUNT(*) FROM [finance].[Settlements] WHERE [SellerId] = @SellerId AND [Status] = 1) AS [PendingSettlementCount],
        ISNULL((SELECT SUM([NetAmount]) FROM [finance].[Settlements] WHERE [SellerId] = @SellerId AND [Status] = 2), 0) AS [PaidTotal],
        p.[NetAmount] AS [LastPaidAmount], p.[PaidAt] AS [LastPaidAt], p.[SettlementNumber] AS [LastSettlementNumber],
        ISNULL(t.[SaleAmount], 0) AS [LifetimeSales], ISNULL(t.[RefundAmount], 0) AS [LifetimeRefunds],
        ISNULL(t.[Commission], 0) AS [LifetimeCommission], ISNULL(t.[CommissionGst], 0) AS [LifetimeCommissionGst],
        ISNULL(t.[Tcs], 0) AS [LifetimeTcs], ISNULL(t.[PostedOrders], 0) AS [PostedOrders],
        (SELECT COUNT(*) FROM [ordering].[SellerOrders] WHERE [SellerId] = @SellerId AND [Status] = 7 AND [NetPayable] IS NULL) AS [AwaitingPostingOrders],
        ISNULL((SELECT SUM([Total]) FROM [ordering].[SellerOrders] WHERE [SellerId] = @SellerId AND [Status] = 7 AND [NetPayable] IS NULL), 0) AS [AwaitingPostingValue]
    FROM (SELECT 1 AS [x]) d
    OUTER APPLY (SELECT TOP (1) [NetAmount], [PaidAt], [SettlementNumber] FROM [finance].[Settlements]
                 WHERE [SellerId] = @SellerId AND [Status] = 2 ORDER BY [PaidAt] DESC, [Id] DESC) p
    OUTER APPLY (SELECT SUM([SaleAmount]) AS [SaleAmount], SUM([RefundAmount]) AS [RefundAmount], SUM([Commission]) AS [Commission],
                        SUM([CommissionGst]) AS [CommissionGst], SUM([Tcs]) AS [Tcs], COUNT(*) AS [PostedOrders]
                 FROM [finance].[SellerOrderPostings] WHERE [SellerId] = @SellerId) t;
END
GO

-- Stored Procedures/finance/usp_Adjustment_Create.sql
-- A manual ledger entry by a finance admin (credit +, debit -), for example a goodwill credit, a penalty or a correction.
-- It can go into the next settlement straight away (or from @AvailableOn). Returns the new entry id.
CREATE OR ALTER PROCEDURE [finance].[usp_Adjustment_Create]
    @SellerId       BIGINT,
    @Amount         DECIMAL (12, 2),
    @Description    NVARCHAR (300),
    @SubOrderNumber VARCHAR (20)  = NULL,
    @AvailableOn    DATETIME2 (3) = NULL,
    @ByUserId       BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    IF @Amount = 0 OR ABS(@Amount) > 1000000
        THROW 62400, N'Finance.InvalidAmount|Enter an amount other than zero (up to 10 lakh).', 1;
    IF LEN(LTRIM(RTRIM(ISNULL(@Description, N'')))) < 3
        THROW 62400, N'Finance.ReasonRequired|Enter the reason for the adjustment.', 1;
    IF NOT EXISTS (SELECT 1 FROM [sellers].[Sellers] WHERE [Id] = @SellerId)
        THROW 62404, N'Finance.SellerNotFound|Seller not found.', 1;

    INSERT INTO [finance].[SellerLedger] ([SellerId], [EntryType], [Amount], [Description], [RefType], [RefId], [SubOrderNumber],
                                          [AvailableOn], [CreatedBy])
    VALUES (@SellerId, 7, @Amount, LTRIM(RTRIM(@Description)), 'Manual', NULL, NULLIF(LTRIM(RTRIM(@SubOrderNumber)), ''),
            ISNULL(@AvailableOn, SYSUTCDATETIME()), @ByUserId);

    SELECT CAST(SCOPE_IDENTITY() AS BIGINT) AS [Id];
END
GO

-- Stored Procedures/finance/usp_Posting_List.sql
-- Posted seller orders (the per-order breakdown of sale, refund, commission, GST on commission, TCS and net).
-- @SellerId: one seller; @From / @To (UTC, @To exclusive) filter PostedAt; @Search matches the order / sub-order number.
-- Reads sellers.Sellers for the store name (display read).
CREATE OR ALTER PROCEDURE [finance].[usp_Posting_List]
    @SellerId   BIGINT        = NULL,
    @From       DATETIME2 (3) = NULL,
    @To         DATETIME2 (3) = NULL,
    @Search     NVARCHAR (40) = NULL,
    @PageNumber INT           = 1,
    @PageSize   INT           = 50,
    @SortBy     VARCHAR (20)  = NULL,
    @SortDir    VARCHAR (4)   = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (50) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                          ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Asc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 1 ELSE 0 END;

    SELECT p.[SellerOrderId], p.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], p.[OrderNumber], p.[SubOrderNumber],
           p.[PlacedAt], p.[DeliveredAt], p.[ReturnWindowEndAt], p.[SaleAmount], p.[RefundAmount], p.[TaxableValue], p.[Commission],
           p.[CommissionGst], p.[Tcs], p.[TcsPercent], p.[ShippingCredit], p.[NetAmount], p.[Detail], p.[PostedAt]
    FROM [finance].[SellerOrderPostings] p
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    WHERE (@SellerId IS NULL OR p.[SellerId] = @SellerId)
      AND (@From IS NULL OR p.[PostedAt] >= @From)
      AND (@To IS NULL OR p.[PostedAt] < @To)
      AND (@Pattern IS NULL OR p.[OrderNumber] LIKE @Pattern OR p.[SubOrderNumber] LIKE @Pattern)
    ORDER BY
        CASE WHEN @Asc = 1 THEN p.[PostedAt] END ASC,
        CASE WHEN @Asc = 0 THEN p.[PostedAt] END DESC,
        p.[SellerOrderId] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [finance].[SellerOrderPostings] p
    WHERE (@SellerId IS NULL OR p.[SellerId] = @SellerId)
      AND (@From IS NULL OR p.[PostedAt] >= @From)
      AND (@To IS NULL OR p.[PostedAt] < @To)
      AND (@Pattern IS NULL OR p.[OrderNumber] LIKE @Pattern OR p.[SubOrderNumber] LIKE @Pattern);
END
GO

-- Stored Procedures/finance/usp_Statement_Get.sql
-- A seller's account statement for [@From, @To) (UTC): 1) the opening balance (all entries before @From), the period
-- totals by entry type and the closing balance, 2) every entry of the period, oldest first, with the running balance,
-- 3) the seller (name, code, GSTIN, PAN) for the statement header.
-- Reads sellers.Sellers and sellers.SellerBusinessDetails for the header (display read, see README).
CREATE OR ALTER PROCEDURE [finance].[usp_Statement_Get]
    @SellerId BIGINT,
    @From     DATETIME2 (3),
    @To       DATETIME2 (3)
AS
BEGIN
    SET NOCOUNT ON;

    IF @To <= @From
        THROW 62400, N'Finance.InvalidPeriod|The end date must be after the start date.', 1;

    DECLARE @Opening DECIMAL (14, 2) = ISNULL((SELECT SUM([Amount]) FROM [finance].[SellerLedger]
                                               WHERE [SellerId] = @SellerId AND [CreatedAt] < @From), 0);

    SELECT @Opening AS [OpeningBalance],
           ISNULL(SUM(CASE WHEN [EntryType] = 1 THEN [Amount] END), 0) AS [Sales],
           ISNULL(SUM(CASE WHEN [EntryType] = 2 THEN [Amount] END), 0) AS [Refunds],
           ISNULL(SUM(CASE WHEN [EntryType] = 3 THEN [Amount] END), 0) AS [Commission],
           ISNULL(SUM(CASE WHEN [EntryType] = 4 THEN [Amount] END), 0) AS [CommissionGst],
           ISNULL(SUM(CASE WHEN [EntryType] = 5 THEN [Amount] END), 0) AS [Tcs],
           ISNULL(SUM(CASE WHEN [EntryType] = 6 THEN [Amount] END), 0) AS [Shipping],
           ISNULL(SUM(CASE WHEN [EntryType] = 7 THEN [Amount] END), 0) AS [Adjustments],
           ISNULL(SUM(CASE WHEN [EntryType] = 8 THEN [Amount] END), 0) AS [Payouts],
           @Opening + ISNULL(SUM([Amount]), 0) AS [ClosingBalance],
           COUNT(*) AS [EntryCount]
    FROM [finance].[SellerLedger]
    WHERE [SellerId] = @SellerId AND [CreatedAt] >= @From AND [CreatedAt] < @To;

    SELECT l.[Id], l.[SellerId], l.[EntryType], l.[Amount],
           @Opening + SUM(l.[Amount]) OVER (ORDER BY l.[CreatedAt], l.[Id] ROWS UNBOUNDED PRECEDING) AS [Balance],
           l.[Description], l.[RefType], l.[RefId], l.[SellerOrderId], l.[OrderNumber], l.[SubOrderNumber], l.[AvailableOn],
           l.[SettlementId], st.[SettlementNumber], st.[Status] AS [SettlementStatus], l.[CreatedAt]
    FROM [finance].[SellerLedger] l
    LEFT JOIN [finance].[Settlements] st ON st.[Id] = l.[SettlementId]
    WHERE l.[SellerId] = @SellerId AND l.[CreatedAt] >= @From AND l.[CreatedAt] < @To
    ORDER BY l.[CreatedAt], l.[Id];

    SELECT s.[Id] AS [SellerId], s.[SellerCode], s.[StoreName], bd.[LegalName], bd.[Gstin], bd.[Pan]
    FROM [sellers].[Sellers] s
    LEFT JOIN [sellers].[SellerBusinessDetails] bd ON bd.[SellerId] = s.[Id]
    WHERE s.[Id] = @SellerId;
END
GO

-- Stored Procedures/finance/usp_Settlement_Get.sql
-- One settlement (by @Id or @SettlementNumber) with its ledger entries and, per seller order, the posted breakdown.
-- @SellerId restricts the read to that seller (seller panel). Result sets: 1) the settlement, 2) its entries,
-- 3) the seller order postings it pays. Reads sellers.Sellers for the store name (display read).
CREATE OR ALTER PROCEDURE [finance].[usp_Settlement_Get]
    @Id               BIGINT      = NULL,
    @SettlementNumber VARCHAR (12) = NULL,
    @SellerId         BIGINT      = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @Id IS NULL
        SELECT @Id = [Id] FROM [finance].[Settlements] WHERE [SettlementNumber] = @SettlementNumber;

    SELECT st.[Id], st.[SettlementNumber], st.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], st.[PeriodFrom], st.[PeriodTo],
           st.[EntryCount], st.[OrderCount], st.[Gross], st.[Deductions], st.[NetAmount], st.[Status], st.[BankHolderName],
           st.[BankAccountLast4], st.[BankIfsc], st.[BankName], st.[UtrNumber], st.[PaidAt], st.[Note], st.[CreatedAt],
           st.[UpdatedAt], st.[RowVer]
    FROM [finance].[Settlements] st
    JOIN [sellers].[Sellers] s ON s.[Id] = st.[SellerId]
    WHERE st.[Id] = @Id AND (@SellerId IS NULL OR st.[SellerId] = @SellerId);

    SELECT l.[Id], l.[SellerId], l.[EntryType], l.[Amount], l.[Description], l.[RefType], l.[RefId], l.[SellerOrderId],
           l.[OrderNumber], l.[SubOrderNumber], l.[AvailableOn], l.[SettlementId], l.[CreatedAt]
    FROM [finance].[SellerLedger] l
    JOIN [finance].[Settlements] st ON st.[Id] = l.[SettlementId]
    WHERE l.[SettlementId] = @Id AND (@SellerId IS NULL OR st.[SellerId] = @SellerId)
    ORDER BY l.[SubOrderNumber], l.[EntryType], l.[Id];

    SELECT p.[SellerOrderId], p.[OrderNumber], p.[SubOrderNumber], p.[PlacedAt], p.[DeliveredAt], p.[ReturnWindowEndAt],
           p.[SaleAmount], p.[RefundAmount], p.[TaxableValue], p.[Commission], p.[CommissionGst], p.[Tcs], p.[ShippingCredit],
           p.[NetAmount], p.[PostedAt]
    FROM [finance].[SellerOrderPostings] p
    JOIN [finance].[Settlements] st ON st.[Id] = @Id AND st.[SellerId] = p.[SellerId]
    WHERE (@SellerId IS NULL OR st.[SellerId] = @SellerId)
      AND p.[SellerOrderId] IN (SELECT l.[SellerOrderId] FROM [finance].[SellerLedger] l WHERE l.[SettlementId] = @Id AND l.[SellerOrderId] IS NOT NULL)
    ORDER BY p.[DeliveredAt], p.[SellerOrderId];
END
GO

-- Stored Procedures/finance/usp_Settlement_Generate.sql
-- Settlement run: for each seller (or only @SellerId) groups every unsettled ledger entry available on or before
-- @PeriodTo into one new Pending settlement, when the total is at least @MinAmount (smaller or negative balances are
-- carried forward). Safe to run again: entries already in a settlement are never picked twice.
-- Only Approved sellers (suspended sellers' payouts are held) with an active payout bank account are settled; the
-- official store is skipped unless @IncludeOfficialStore = 1 (its money is VIENTO's own).
-- Reads sellers.Sellers and sellers.SellerBankAccounts (status check and bank snapshot, see README).
-- Returns the settlements created.
CREATE OR ALTER PROCEDURE [finance].[usp_Settlement_Generate]
    @PeriodTo            DATETIME2 (3),
    @SellerId            BIGINT          = NULL,
    @MinAmount           DECIMAL (12, 2) = 1,
    @IncludeOfficialStore BIT            = 0,
    @Note                NVARCHAR (500)  = NULL,
    @ByUserId            BIGINT          = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @PeriodTo > SYSUTCDATETIME()
        SET @PeriodTo = SYSUTCDATETIME();
    IF @MinAmount IS NULL OR @MinAmount < 1
        SET @MinAmount = 1;

    DECLARE @Created TABLE ([Id] BIGINT PRIMARY KEY);
    DECLARE @Candidates TABLE ([SellerId] BIGINT PRIMARY KEY);

    BEGIN TRAN;

    INSERT INTO @Candidates ([SellerId])
    SELECT l.[SellerId]
    FROM [finance].[SellerLedger] l WITH (UPDLOCK, HOLDLOCK)
    JOIN [sellers].[Sellers] s ON s.[Id] = l.[SellerId]
    WHERE l.[SettlementId] IS NULL
      AND l.[AvailableOn] <= @PeriodTo
      AND (@SellerId IS NULL OR l.[SellerId] = @SellerId)
      AND s.[Status] = 5
      AND (@IncludeOfficialStore = 1 OR s.[IsOfficialStore] = 0)
      AND EXISTS (SELECT 1 FROM [sellers].[SellerBankAccounts] b WHERE b.[SellerId] = s.[Id] AND b.[IsDeleted] = 0)
    GROUP BY l.[SellerId]
    HAVING SUM(l.[Amount]) >= @MinAmount;

    DECLARE @Seller BIGINT, @Id BIGINT;
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT [SellerId] FROM @Candidates ORDER BY [SellerId];
    OPEN c;
    FETCH NEXT FROM c INTO @Seller;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        INSERT INTO [finance].[Settlements] ([SellerId], [PeriodFrom], [PeriodTo], [EntryCount], [OrderCount], [Gross], [Deductions],
                                             [NetAmount], [BankHolderName], [BankAccountLast4], [BankIfsc], [BankName], [Note], [CreatedBy])
        SELECT @Seller, MIN(l.[AvailableOn]), @PeriodTo, COUNT(*), COUNT(DISTINCT l.[SellerOrderId]),
               SUM(CASE WHEN l.[Amount] > 0 THEN l.[Amount] ELSE 0 END),
               -SUM(CASE WHEN l.[Amount] < 0 THEN l.[Amount] ELSE 0 END),
               SUM(l.[Amount]), b.[HolderName], b.[AccountNoLast4], b.[Ifsc], b.[BankName], @Note, @ByUserId
        FROM [finance].[SellerLedger] l
        OUTER APPLY (SELECT TOP (1) ba.[HolderName], ba.[AccountNoLast4], ba.[Ifsc], ba.[BankName]
                     FROM [sellers].[SellerBankAccounts] ba
                     WHERE ba.[SellerId] = @Seller AND ba.[IsDeleted] = 0
                     ORDER BY ba.[IsPrimary] DESC, ba.[IsVerified] DESC, ba.[Id] DESC) b
        WHERE l.[SellerId] = @Seller AND l.[SettlementId] IS NULL AND l.[AvailableOn] <= @PeriodTo
        GROUP BY b.[HolderName], b.[AccountNoLast4], b.[Ifsc], b.[BankName];

        SET @Id = SCOPE_IDENTITY();

        UPDATE [finance].[SellerLedger]
        SET [SettlementId] = @Id
        WHERE [SellerId] = @Seller AND [SettlementId] IS NULL AND [AvailableOn] <= @PeriodTo;

        INSERT INTO @Created ([Id]) VALUES (@Id);
        FETCH NEXT FROM c INTO @Seller;
    END
    CLOSE c;
    DEALLOCATE c;

    COMMIT;

    SELECT st.[Id], st.[SettlementNumber], st.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], st.[PeriodFrom], st.[PeriodTo],
           st.[EntryCount], st.[OrderCount], st.[Gross], st.[Deductions], st.[NetAmount], st.[Status], st.[BankAccountLast4], st.[BankIfsc], st.[CreatedAt]
    FROM @Created c2
    JOIN [finance].[Settlements] st ON st.[Id] = c2.[Id]
    JOIN [sellers].[Sellers] s ON s.[Id] = st.[SellerId]
    ORDER BY st.[Id];
END
GO

-- Stored Procedures/finance/usp_Settlement_List.sql
-- Paged settlements. @SellerId: one seller (seller panel) or a filter for admins. @Status: 1 Pending, 2 Paid,
-- 3 Cancelled. @From / @To (UTC, @To exclusive) filter CreatedAt. @Search matches the settlement number, UTR,
-- seller code or store name. Sort: createdAt (default), netAmount, paidAt.
-- Reads sellers.Sellers for the store name (display read).
CREATE OR ALTER PROCEDURE [finance].[usp_Settlement_List]
    @SellerId   BIGINT        = NULL,
    @Status     TINYINT       = NULL,
    @From       DATETIME2 (3) = NULL,
    @To         DATETIME2 (3) = NULL,
    @Search     NVARCHAR (60) = NULL,
    @PageNumber INT           = 1,
    @PageSize   INT           = 20,
    @SortBy     VARCHAR (20)  = NULL,
    @SortDir    VARCHAR (4)   = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (70) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                          ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;

    SELECT st.[Id], st.[SettlementNumber], st.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], st.[PeriodFrom], st.[PeriodTo],
           st.[EntryCount], st.[OrderCount], st.[Gross], st.[Deductions], st.[NetAmount], st.[Status], st.[BankAccountLast4],
           st.[BankIfsc], st.[UtrNumber], st.[PaidAt], st.[CreatedAt]
    FROM [finance].[Settlements] st
    JOIN [sellers].[Sellers] s ON s.[Id] = st.[SellerId]
    WHERE (@SellerId IS NULL OR st.[SellerId] = @SellerId)
      AND (@Status IS NULL OR st.[Status] = @Status)
      AND (@From IS NULL OR st.[CreatedAt] >= @From)
      AND (@To IS NULL OR st.[CreatedAt] < @To)
      AND (@Pattern IS NULL OR st.[SettlementNumber] LIKE @Pattern OR st.[UtrNumber] LIKE @Pattern
           OR s.[SellerCode] LIKE @Pattern OR s.[StoreName] LIKE @Pattern)
    ORDER BY
        CASE WHEN @SortBy = 'netAmount' AND @Desc = 0 THEN st.[NetAmount] END ASC,
        CASE WHEN @SortBy = 'netAmount' AND @Desc = 1 THEN st.[NetAmount] END DESC,
        CASE WHEN @SortBy = 'paidAt' AND @Desc = 0 THEN st.[PaidAt] END ASC,
        CASE WHEN @SortBy = 'paidAt' AND @Desc = 1 THEN st.[PaidAt] END DESC,
        CASE WHEN ISNULL(@SortBy, '') NOT IN ('netAmount', 'paidAt') AND @Desc = 0 THEN st.[Id] END ASC,
        CASE WHEN ISNULL(@SortBy, '') NOT IN ('netAmount', 'paidAt') AND @Desc = 1 THEN st.[Id] END DESC,
        st.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [finance].[Settlements] st
    JOIN [sellers].[Sellers] s ON s.[Id] = st.[SellerId]
    WHERE (@SellerId IS NULL OR st.[SellerId] = @SellerId)
      AND (@Status IS NULL OR st.[Status] = @Status)
      AND (@From IS NULL OR st.[CreatedAt] >= @From)
      AND (@To IS NULL OR st.[CreatedAt] < @To)
      AND (@Pattern IS NULL OR st.[SettlementNumber] LIKE @Pattern OR st.[UtrNumber] LIKE @Pattern
           OR s.[SellerCode] LIKE @Pattern OR s.[StoreName] LIKE @Pattern);
END
GO

-- Stored Procedures/finance/usp_Settlement_MarkPaid.sql
-- Records the bank transfer of a Pending settlement: status Paid with the UTR and payment date, and a Payout entry
-- (-NetAmount) in the seller ledger, so the ledger balance goes back down by what was paid.
-- The same UTR cannot be used for another paid settlement (62409). @RowVer: the version that was read (62409 if changed).
-- Returns the settlement row (for the notification).
CREATE OR ALTER PROCEDURE [finance].[usp_Settlement_MarkPaid]
    @Id        BIGINT,
    @UtrNumber VARCHAR (40),
    @PaidAt    DATETIME2 (3),
    @Note      NVARCHAR (500) = NULL,
    @ByUserId  BIGINT,
    @RowVer    BINARY (8)     = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @UtrNumber = UPPER(LTRIM(RTRIM(@UtrNumber)));
    IF @UtrNumber IS NULL OR LEN(@UtrNumber) < 6
        THROW 62400, N'Finance.UtrRequired|Enter the bank UTR / reference number of the transfer.', 1;
    IF @PaidAt IS NULL OR @PaidAt > DATEADD(MINUTE, 10, SYSUTCDATETIME())
        THROW 62400, N'Finance.InvalidPaidAt|The payment date cannot be in the future.', 1;

    DECLARE @Status TINYINT, @SellerId BIGINT, @Net DECIMAL (12, 2), @Number VARCHAR (12), @Ver BINARY (8);

    BEGIN TRAN;

    SELECT @Status = [Status], @SellerId = [SellerId], @Net = [NetAmount], @Number = [SettlementNumber], @Ver = [RowVer]
    FROM [finance].[Settlements] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @Id;

    IF @Status IS NULL
        THROW 62404, N'Finance.SettlementNotFound|Settlement not found.', 1;
    IF @RowVer IS NOT NULL AND @RowVer <> @Ver
        THROW 62409, N'Finance.Concurrency|This settlement was changed by someone else. Reload and try again.', 1;
    IF @Status <> 1
        THROW 62409, N'Finance.SettlementNotPending|Only a pending settlement can be marked as paid.', 1;
    IF EXISTS (SELECT 1 FROM [finance].[Settlements] WHERE [UtrNumber] = @UtrNumber AND [Status] = 2)
        THROW 62409, N'Finance.DuplicateUtr|This UTR is already recorded on another paid settlement.', 1;

    UPDATE [finance].[Settlements]
    SET [Status] = 2, [UtrNumber] = @UtrNumber, [PaidAt] = @PaidAt,
        [Note] = COALESCE(NULLIF(LTRIM(RTRIM(@Note)), N''), [Note]),
        [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @ByUserId
    WHERE [Id] = @Id;

    INSERT INTO [finance].[SellerLedger] ([SellerId], [EntryType], [Amount], [Description], [RefType], [RefId], [AvailableOn],
                                          [SettlementId], [CreatedBy])
    VALUES (@SellerId, 8, -@Net, N'Payout ' + @Number + N' (UTR ' + @UtrNumber + N')', 'Settlement', @Id, @PaidAt, @Id, @ByUserId);

    COMMIT;

    EXEC [finance].[usp_Settlement_Get] @Id = @Id;
END
GO

-- Stored Procedures/finance/usp_Settlement_Cancel.sql
-- Cancels a Pending settlement (e.g. wrong bank details or an entry under dispute). Its ledger entries are released
-- and go into the next settlement run. A paid settlement cannot be cancelled (post an adjustment instead).
CREATE OR ALTER PROCEDURE [finance].[usp_Settlement_Cancel]
    @Id       BIGINT,
    @Reason   NVARCHAR (500),
    @ByUserId BIGINT,
    @RowVer   BINARY (8) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF LEN(LTRIM(RTRIM(ISNULL(@Reason, N'')))) < 3
        THROW 62400, N'Finance.ReasonRequired|Enter why the settlement is cancelled.', 1;

    DECLARE @Status TINYINT, @Ver BINARY (8);

    BEGIN TRAN;

    SELECT @Status = [Status], @Ver = [RowVer] FROM [finance].[Settlements] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id;

    IF @Status IS NULL
        THROW 62404, N'Finance.SettlementNotFound|Settlement not found.', 1;
    IF @RowVer IS NOT NULL AND @RowVer <> @Ver
        THROW 62409, N'Finance.Concurrency|This settlement was changed by someone else. Reload and try again.', 1;
    IF @Status <> 1
        THROW 62409, N'Finance.SettlementNotPending|Only a pending settlement can be cancelled.', 1;

    UPDATE [finance].[SellerLedger] SET [SettlementId] = NULL WHERE [SettlementId] = @Id;

    UPDATE [finance].[Settlements]
    SET [Status] = 3, [Note] = LTRIM(RTRIM(@Reason)), [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @ByUserId
    WHERE [Id] = @Id;

    COMMIT;

    EXEC [finance].[usp_Settlement_Get] @Id = @Id;
END
GO

-- Stored Procedures/finance/usp_Finance_Overview.sql
-- Admin finance overview at @Now (UTC): what VIENTO owes sellers and what is waiting.
-- Result 1: totals. Result 2: the sellers with the largest unsettled balance (@Top).
-- Reads sellers.Sellers and ordering.SellerOrders (delivered orders not yet posted) for display (see README).
CREATE OR ALTER PROCEDURE [finance].[usp_Finance_Overview]
    @Now DATETIME2 (3) = NULL,
    @Top INT           = 10
AS
BEGIN
    SET NOCOUNT ON;
    SET @Now = ISNULL(@Now, SYSUTCDATETIME());

    SELECT
        ISNULL((SELECT SUM([Amount]) FROM [finance].[SellerLedger] WHERE [SettlementId] IS NULL AND [AvailableOn] <= @Now), 0) AS [AvailableToSettle],
        ISNULL((SELECT SUM([Amount]) FROM [finance].[SellerLedger] WHERE [SettlementId] IS NULL AND [AvailableOn] > @Now), 0) AS [OnHold],
        ISNULL((SELECT SUM([NetAmount]) FROM [finance].[Settlements] WHERE [Status] = 1), 0) AS [PendingPayoutAmount],
        (SELECT COUNT(*) FROM [finance].[Settlements] WHERE [Status] = 1) AS [PendingPayoutCount],
        ISNULL((SELECT SUM([NetAmount]) FROM [finance].[Settlements] WHERE [Status] = 2 AND [PaidAt] >= DATEADD(DAY, -30, @Now)), 0) AS [PaidLast30Days],
        (SELECT COUNT(*) FROM [ordering].[SellerOrders] WHERE [Status] = 7 AND [NetPayable] IS NULL) AS [DeliveredAwaitingPosting],
        ISNULL((SELECT SUM([Commission]) FROM [finance].[SellerOrderPostings] WHERE [PostedAt] >= DATEADD(DAY, -30, @Now)), 0) AS [CommissionLast30Days],
        ISNULL((SELECT SUM([Tcs]) FROM [finance].[SellerOrderPostings] WHERE [PostedAt] >= DATEADD(DAY, -30, @Now)), 0) AS [TcsLast30Days];

    SELECT TOP (@Top) l.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName],
           SUM(CASE WHEN l.[AvailableOn] <= @Now THEN l.[Amount] ELSE 0 END) AS [Available],
           SUM(CASE WHEN l.[AvailableOn] > @Now THEN l.[Amount] ELSE 0 END) AS [OnHold],
           MIN(CASE WHEN l.[AvailableOn] > @Now THEN l.[AvailableOn] END) AS [NextReleaseAt]
    FROM [finance].[SellerLedger] l
    JOIN [sellers].[Sellers] s ON s.[Id] = l.[SellerId]
    WHERE l.[SettlementId] IS NULL
    GROUP BY l.[SellerId], s.[SellerCode], s.[StoreName]
    ORDER BY SUM(l.[Amount]) DESC;
END
GO

-- Stored Procedures/ordering/usp_SellerOrder_ListForPosting.sql
-- Delivered seller orders ready for the seller ledger (finance job): money not posted yet (NetPayable IS NULL), the
-- return window closed (DeliveredAt + the longest ReturnPolicyDays of its active lines, + @GraceHours) and no return or
-- exchange still open. @SellerOrderId: only that one (admin "post now"; the window and open-return checks still apply).
-- Result sets: 1) seller orders, 2) their lines, 3) refunded return quantities per line (returns with Status Refunded).
-- Reads catalog.Products (category for the commission rule) and shipping.Shipments (self-shipped or not); finance read,
-- see README.
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_ListForPosting]
    @Now           DATETIME2 (3) = NULL,
    @GraceHours    INT           = 24,
    @Top           INT           = 200,
    @SellerOrderId BIGINT        = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Now = ISNULL(@Now, SYSUTCDATETIME());

    DECLARE @Ready TABLE ([Id] BIGINT PRIMARY KEY, [ReturnWindowEndAt] DATETIME2 (3) NOT NULL);

    INSERT INTO @Ready ([Id], [ReturnWindowEndAt])
    SELECT TOP (@Top) so.[Id], DATEADD(DAY, w.[Days], so.[DeliveredAt])
    FROM [ordering].[SellerOrders] so
    CROSS APPLY (SELECT ISNULL(MAX(CAST(oi.[ReturnPolicyDays] AS INT)), 0) AS [Days]
                 FROM [ordering].[OrderItems] oi
                 WHERE oi.[SellerOrderId] = so.[Id] AND oi.[Status] <> 8) w
    WHERE so.[Status] = 7
      AND so.[NetPayable] IS NULL
      AND so.[DeliveredAt] IS NOT NULL
      AND (@SellerOrderId IS NULL OR so.[Id] = @SellerOrderId)
      AND DATEADD(HOUR, @GraceHours, DATEADD(DAY, w.[Days], so.[DeliveredAt])) <= @Now
      AND NOT EXISTS (SELECT 1 FROM [ordering].[ReturnRequests] r
                      WHERE r.[SellerOrderId] = so.[Id] AND r.[Status] IN (1, 2, 4, 5, 6, 9))
    ORDER BY so.[DeliveredAt], so.[Id];

    SELECT so.[Id], so.[SellerId], so.[OrderId], o.[OrderNumber], so.[SubOrderNumber], o.[PlacedAt], o.[PaymentMethod],
           so.[DeliveredAt], r.[ReturnWindowEndAt], so.[ItemsTotal], so.[DiscountTotal], so.[PlatformDiscount], so.[SellerDiscount],
           so.[ShippingFee], so.[Total],
           CAST(CASE WHEN EXISTS (SELECT 1 FROM [shipping].[Shipments] sh
                                  WHERE sh.[SellerOrderId] = so.[Id] AND sh.[Direction] = 1 AND sh.[Mode] = 2 AND sh.[Status] = 5)
                     THEN 1 ELSE 0 END AS BIT) AS [IsSelfShipped]
    FROM @Ready r
    JOIN [ordering].[SellerOrders] so ON so.[Id] = r.[Id]
    JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
    ORDER BY so.[DeliveredAt], so.[Id];

    SELECT oi.[Id], oi.[SellerOrderId], oi.[ProductId], p.[CategoryId], oi.[ProductName], oi.[VariantText], oi.[Sku], oi.[GstRate],
           oi.[UnitPrice], oi.[Qty], oi.[Discount], oi.[TaxAmount], oi.[LineTotal], oi.[Status], oi.[ReturnedQty]
    FROM @Ready r
    JOIN [ordering].[OrderItems] oi ON oi.[SellerOrderId] = r.[Id]
    LEFT JOIN [catalog].[Products] p ON p.[Id] = oi.[ProductId]
    ORDER BY oi.[SellerOrderId], oi.[Id];

    SELECT ri.[OrderItemId], SUM(ri.[Qty]) AS [Qty], SUM(ri.[RefundAmount]) AS [RefundAmount]
    FROM @Ready r
    JOIN [ordering].[ReturnRequests] rr ON rr.[SellerOrderId] = r.[Id] AND rr.[Type] = 1 AND rr.[Status] = 7
    JOIN [ordering].[ReturnItems] ri ON ri.[ReturnRequestId] = rr.[Id]
    GROUP BY ri.[OrderItemId];
END
GO

-- Stored Procedures/ordering/usp_SellerOrder_SetFinance.sql
-- Stores the finance result on a delivered seller order (Commission incl. its GST, TCS and the amount payable to the
-- seller). Called in the same unit of work as finance.usp_Ledger_PostSellerOrder. NetPayable set = posted: a second
-- call for the same seller order fails with 57409 so the ledger can never be posted twice.
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_SetFinance]
    @SellerOrderId BIGINT,
    @Commission    DECIMAL (12, 2),
    @Tcs           DECIMAL (12, 2),
    @NetPayable    DECIMAL (12, 2)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [ordering].[SellerOrders]
    SET [Commission] = @Commission, [Tcs] = @Tcs, [NetPayable] = @NetPayable, [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Id] = @SellerOrderId AND [Status] = 7 AND [NetPayable] IS NULL;

    IF @@ROWCOUNT = 0
    BEGIN
        IF EXISTS (SELECT 1 FROM [ordering].[SellerOrders] WHERE [Id] = @SellerOrderId AND [NetPayable] IS NOT NULL)
            THROW 57409, N'Ordering.AlreadyPosted|This seller order has already been posted to the seller ledger.', 1;
        THROW 57409, N'Ordering.NotDelivered|Only a delivered seller order can be posted to the seller ledger.', 1;
    END
END
GO

-- Stored Procedures/payments/usp_CodCollection_List.sql
-- Cash collected by couriers on cash-on-delivery parcels. @Remitted: 0 = still with the courier, 1 = remitted,
-- NULL = all. @From / @To (UTC, @To exclusive) filter CollectedAt. @Search matches the order / sub-order number or the
-- remittance reference. Result 3: totals for the filter.
-- Reads ordering.SellerOrders / Orders and shipping.Shipments for the numbers and courier (display read, see README).
CREATE OR ALTER PROCEDURE [payments].[usp_CodCollection_List]
    @Remitted   BIT           = NULL,
    @From       DATETIME2 (3) = NULL,
    @To         DATETIME2 (3) = NULL,
    @Search     NVARCHAR (60) = NULL,
    @PageNumber INT           = 1,
    @PageSize   INT           = 50,
    @SortBy     VARCHAR (20)  = NULL,
    @SortDir    VARCHAR (4)   = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (70) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                          ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Asc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 1 ELSE 0 END;

    SELECT c.[Id], c.[SellerOrderId], c.[OrderId], o.[OrderNumber], so.[SubOrderNumber], c.[Amount], c.[CollectedAt], c.[RemittedAt],
           c.[RemittanceRef], sh.[CourierName], sh.[Awb]
    FROM [payments].[CodCollections] c
    JOIN [ordering].[SellerOrders] so ON so.[Id] = c.[SellerOrderId]
    JOIN [ordering].[Orders] o ON o.[Id] = c.[OrderId]
    OUTER APPLY (SELECT TOP (1) s.[CourierName], s.[Awb] FROM [shipping].[Shipments] s
                 WHERE s.[SellerOrderId] = c.[SellerOrderId] AND s.[Direction] = 1 ORDER BY s.[Id] DESC) sh
    WHERE (@Remitted IS NULL OR (@Remitted = 1 AND c.[RemittedAt] IS NOT NULL) OR (@Remitted = 0 AND c.[RemittedAt] IS NULL))
      AND (@From IS NULL OR c.[CollectedAt] >= @From)
      AND (@To IS NULL OR c.[CollectedAt] < @To)
      AND (@Pattern IS NULL OR o.[OrderNumber] LIKE @Pattern OR so.[SubOrderNumber] LIKE @Pattern OR c.[RemittanceRef] LIKE @Pattern)
    ORDER BY
        CASE WHEN @Asc = 1 THEN c.[CollectedAt] END ASC,
        CASE WHEN @Asc = 0 THEN c.[CollectedAt] END DESC,
        c.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [payments].[CodCollections] c
    JOIN [ordering].[SellerOrders] so ON so.[Id] = c.[SellerOrderId]
    JOIN [ordering].[Orders] o ON o.[Id] = c.[OrderId]
    WHERE (@Remitted IS NULL OR (@Remitted = 1 AND c.[RemittedAt] IS NOT NULL) OR (@Remitted = 0 AND c.[RemittedAt] IS NULL))
      AND (@From IS NULL OR c.[CollectedAt] >= @From)
      AND (@To IS NULL OR c.[CollectedAt] < @To)
      AND (@Pattern IS NULL OR o.[OrderNumber] LIKE @Pattern OR so.[SubOrderNumber] LIKE @Pattern OR c.[RemittanceRef] LIKE @Pattern);

    SELECT ISNULL(SUM(c.[Amount]), 0) AS [Collected],
           ISNULL(SUM(CASE WHEN c.[RemittedAt] IS NOT NULL THEN c.[Amount] END), 0) AS [Remitted],
           ISNULL(SUM(CASE WHEN c.[RemittedAt] IS NULL THEN c.[Amount] END), 0) AS [Outstanding],
           COUNT(CASE WHEN c.[RemittedAt] IS NULL THEN 1 END) AS [OutstandingCount]
    FROM [payments].[CodCollections] c
    WHERE (@From IS NULL OR c.[CollectedAt] >= @From)
      AND (@To IS NULL OR c.[CollectedAt] < @To);
END
GO

-- Stored Procedures/payments/usp_CodCollection_MarkRemitted.sql
-- Records that the courier paid VIENTO the cash for these COD collections (one remittance reference, e.g. the courier's
-- remittance id or the bank UTR). Collections already remitted are left as they are. Returns how many were updated and
-- their total.
CREATE OR ALTER PROCEDURE [payments].[usp_CodCollection_MarkRemitted]
    @Ids           [catalog].[IdListTvp] READONLY,
    @RemittanceRef VARCHAR (60),
    @RemittedAt    DATETIME2 (3)
AS
BEGIN
    SET NOCOUNT ON;

    SET @RemittanceRef = UPPER(LTRIM(RTRIM(@RemittanceRef)));
    IF @RemittanceRef IS NULL OR LEN(@RemittanceRef) < 4
        THROW 58400, N'Payments.RemittanceRefRequired|Enter the courier remittance reference or bank UTR.', 1;
    IF @RemittedAt IS NULL OR @RemittedAt > DATEADD(MINUTE, 10, SYSUTCDATETIME())
        THROW 58400, N'Payments.InvalidRemittedAt|The remittance date cannot be in the future.', 1;
    IF NOT EXISTS (SELECT 1 FROM @Ids)
        THROW 58400, N'Payments.NothingSelected|Select at least one collection.', 1;

    DECLARE @Updated TABLE ([Amount] DECIMAL (12, 2));

    UPDATE c
    SET [RemittedAt] = @RemittedAt, [RemittanceRef] = @RemittanceRef
    OUTPUT inserted.[Amount] INTO @Updated ([Amount])
    FROM [payments].[CodCollections] c
    JOIN @Ids i ON i.[Id] = c.[Id]
    WHERE c.[RemittedAt] IS NULL;

    SELECT COUNT(*) AS [Updated], ISNULL(SUM([Amount]), 0) AS [Amount] FROM @Updated;
END
GO

-- Stored Procedures/audit/usp_Audit_Write.sql
-- Appends one audit entry. Long values are cut to keep the log small (the API never passes secrets).
CREATE OR ALTER PROCEDURE [audit].[usp_Audit_Write]
    @UserId        BIGINT         = NULL,
    @UserName      NVARCHAR (150) = NULL,
    @Action        VARCHAR (200),
    @EntityType    VARCHAR (60)   = NULL,
    @EntityId      VARCHAR (60)   = NULL,
    @OldValues     NVARCHAR (MAX) = NULL,
    @NewValues     NVARCHAR (MAX) = NULL,
    @StatusCode    SMALLINT       = NULL,
    @CorrelationId VARCHAR (64)   = NULL,
    @IpHash        CHAR (64)      = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO [audit].[AuditLog] ([UserId], [UserName], [Action], [EntityType], [EntityId], [OldValues], [NewValues], [StatusCode],
                                    [CorrelationId], [IpHash])
    VALUES (@UserId, LEFT(@UserName, 150), LEFT(@Action, 200), LEFT(@EntityType, 60), LEFT(@EntityId, 60),
            LEFT(@OldValues, 8000), LEFT(@NewValues, 8000), @StatusCode, LEFT(@CorrelationId, 64), @IpHash);
END
GO

-- Stored Procedures/audit/usp_Audit_List.sql
-- The audit log viewer, newest first. Filters: @UserId, @EntityType, @EntityId, @Action (contains), @From / @To (UTC,
-- @To exclusive), @FailedOnly (StatusCode >= 400), @Search (user name, action, entity id or correlation id).
CREATE OR ALTER PROCEDURE [audit].[usp_Audit_List]
    @UserId     BIGINT         = NULL,
    @EntityType VARCHAR (60)   = NULL,
    @EntityId   VARCHAR (60)   = NULL,
    @Action     VARCHAR (100)  = NULL,
    @From       DATETIME2 (3)  = NULL,
    @To         DATETIME2 (3)  = NULL,
    @FailedOnly BIT            = 0,
    @Search     NVARCHAR (100) = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 50,
    @SortBy     VARCHAR (20)   = NULL,
    @SortDir    VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @ActionPattern VARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Action)), '') IS NULL THEN NULL
                                                ELSE '%' + REPLACE(REPLACE(LTRIM(RTRIM(@Action)), '[', '[[]'), '%', '[%]') + '%' END;
    DECLARE @Asc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 1 ELSE 0 END;

    SELECT a.[Id], a.[UserId], a.[UserName], a.[Action], a.[EntityType], a.[EntityId], a.[OldValues], a.[NewValues], a.[StatusCode],
           a.[CorrelationId], a.[At]
    FROM [audit].[AuditLog] a
    WHERE (@UserId IS NULL OR a.[UserId] = @UserId)
      AND (@EntityType IS NULL OR a.[EntityType] = @EntityType)
      AND (@EntityId IS NULL OR a.[EntityId] = @EntityId)
      AND (@ActionPattern IS NULL OR a.[Action] LIKE @ActionPattern)
      AND (@From IS NULL OR a.[At] >= @From)
      AND (@To IS NULL OR a.[At] < @To)
      AND (@FailedOnly = 0 OR a.[StatusCode] >= 400)
      AND (@Pattern IS NULL OR a.[UserName] LIKE @Pattern OR a.[Action] LIKE @Pattern OR a.[EntityId] LIKE @Pattern
           OR a.[CorrelationId] LIKE @Pattern)
    ORDER BY
        CASE WHEN @Asc = 1 THEN a.[Id] END ASC,
        CASE WHEN @Asc = 0 THEN a.[Id] END DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [audit].[AuditLog] a
    WHERE (@UserId IS NULL OR a.[UserId] = @UserId)
      AND (@EntityType IS NULL OR a.[EntityType] = @EntityType)
      AND (@EntityId IS NULL OR a.[EntityId] = @EntityId)
      AND (@ActionPattern IS NULL OR a.[Action] LIKE @ActionPattern)
      AND (@From IS NULL OR a.[At] >= @From)
      AND (@To IS NULL OR a.[At] < @To)
      AND (@FailedOnly = 0 OR a.[StatusCode] >= 400)
      AND (@Pattern IS NULL OR a.[UserName] LIKE @Pattern OR a.[Action] LIKE @Pattern OR a.[EntityId] LIKE @Pattern
           OR a.[CorrelationId] LIKE @Pattern);
END
GO

-- Stored Procedures/reporting/usp_Admin_Dashboard.sql
-- Admin dashboard for orders placed in [@From, @To) (UTC). Days are grouped in local time (@UtcOffsetMinutes, IST = 330).
-- Result sets:
--   1) KPIs: orders, units, GMV (what buyers were charged), cancelled and returned value, net sales, average order value,
--      buyers and first-time buyers, active sellers, return rate (units), commission + GST and TCS posted in the period
--   2) per day: orders, GMV
--   3) seller orders by status
--   4) by payment method (1 COD, 2 Online)
--   5) top 5 products by revenue, 6) top 5 sellers by GMV
--   7) work waiting now (sellers to review, products to approve, open returns, tickets, refunds, settlements ...)
-- Reporting procedure: reads every module (read only).
CREATE OR ALTER PROCEDURE [reporting].[usp_Admin_Dashboard]
    @From             DATETIME2 (3),
    @To               DATETIME2 (3),
    @UtcOffsetMinutes INT = 330
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @O TABLE ([Id] BIGINT PRIMARY KEY, [UserId] BIGINT, [PaymentMethod] TINYINT, [GrandTotal] DECIMAL (12, 2),
                      [ItemCount] INT, [PlacedAt] DATETIME2 (3));
    INSERT INTO @O
    SELECT o.[Id], o.[UserId], o.[PaymentMethod], o.[GrandTotal], o.[ItemCount], o.[PlacedAt]
    FROM [ordering].[Orders] o
    WHERE o.[PlacedAt] >= @From AND o.[PlacedAt] < @To;

    DECLARE @Gmv DECIMAL (14, 2) = ISNULL((SELECT SUM([GrandTotal]) FROM @O), 0);
    DECLARE @Orders INT = (SELECT COUNT(*) FROM @O);
    DECLARE @Cancelled DECIMAL (14, 2) = ISNULL((SELECT SUM(c.[Amount]) FROM [ordering].[Cancellations] c JOIN @O o ON o.[Id] = c.[OrderId]), 0);
    DECLARE @Returned DECIMAL (14, 2) = ISNULL((SELECT SUM(r.[RefundAmount]) FROM [ordering].[ReturnRequests] r JOIN @O o ON o.[Id] = r.[OrderId]
                                                WHERE r.[Type] = 1 AND r.[Status] NOT IN (3, 8)), 0);
    DECLARE @DeliveredUnits INT = ISNULL((SELECT SUM(oi.[Qty]) FROM [ordering].[OrderItems] oi JOIN @O o ON o.[Id] = oi.[OrderId]
                                          WHERE oi.[Status] IN (7, 9, 10)), 0);
    DECLARE @ReturnedUnits INT = ISNULL((SELECT SUM(ri.[Qty]) FROM [ordering].[ReturnItems] ri
                                         JOIN [ordering].[ReturnRequests] r ON r.[Id] = ri.[ReturnRequestId]
                                         JOIN @O o ON o.[Id] = r.[OrderId]
                                         WHERE r.[Status] NOT IN (3, 8)), 0);

    SELECT @Orders AS [Orders],
           ISNULL((SELECT SUM(oi.[Qty]) FROM [ordering].[OrderItems] oi JOIN @O o ON o.[Id] = oi.[OrderId] WHERE oi.[Status] <> 8), 0) AS [Units],
           @Gmv AS [Gmv], @Cancelled AS [CancelledValue], @Returned AS [ReturnedValue],
           @Gmv - @Cancelled - @Returned AS [NetSales],
           CASE WHEN @Orders = 0 THEN 0 ELSE CAST(@Gmv / @Orders AS DECIMAL (12, 2)) END AS [AverageOrderValue],
           (SELECT COUNT(DISTINCT [UserId]) FROM @O) AS [Buyers],
           (SELECT COUNT(*) FROM (SELECT o.[UserId] FROM @O o GROUP BY o.[UserId]
                                  HAVING NOT EXISTS (SELECT 1 FROM [ordering].[Orders] p WHERE p.[UserId] = o.[UserId] AND p.[PlacedAt] < @From)) f) AS [NewBuyers],
           (SELECT COUNT(DISTINCT so.[SellerId]) FROM [ordering].[SellerOrders] so JOIN @O o ON o.[Id] = so.[OrderId]) AS [ActiveSellers],
           @DeliveredUnits AS [DeliveredUnits], @ReturnedUnits AS [ReturnedUnits],
           CASE WHEN @DeliveredUnits = 0 THEN 0 ELSE CAST(100.0 * @ReturnedUnits / @DeliveredUnits AS DECIMAL (6, 2)) END AS [ReturnRatePercent],
           ISNULL((SELECT SUM([Commission]) FROM [finance].[SellerOrderPostings] WHERE [PostedAt] >= @From AND [PostedAt] < @To), 0) AS [CommissionEarned],
           ISNULL((SELECT SUM([Tcs]) FROM [finance].[SellerOrderPostings] WHERE [PostedAt] >= @From AND [PostedAt] < @To), 0) AS [TcsCollected];

    SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, o.[PlacedAt]) AS DATE) AS [Day], COUNT(*) AS [Orders], SUM(o.[GrandTotal]) AS [Gmv]
    FROM @O o
    GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, o.[PlacedAt]) AS DATE)
    ORDER BY [Day];

    SELECT so.[Status], COUNT(*) AS [Count]
    FROM [ordering].[SellerOrders] so JOIN @O o ON o.[Id] = so.[OrderId]
    GROUP BY so.[Status]
    ORDER BY so.[Status];

    SELECT o.[PaymentMethod], COUNT(*) AS [Orders], SUM(o.[GrandTotal]) AS [Amount]
    FROM @O o
    GROUP BY o.[PaymentMethod]
    ORDER BY o.[PaymentMethod];

    SELECT TOP (5) oi.[ProductId], MAX(oi.[ProductName]) AS [ProductName], MAX(oi.[ProductSlug]) AS [ProductSlug],
           MAX(oi.[ImageUrl]) AS [ImageUrl], SUM(oi.[Qty]) AS [Units], SUM(oi.[LineTotal]) AS [Revenue]
    FROM [ordering].[OrderItems] oi JOIN @O o ON o.[Id] = oi.[OrderId]
    WHERE oi.[Status] <> 8
    GROUP BY oi.[ProductId]
    ORDER BY SUM(oi.[LineTotal]) DESC, oi.[ProductId];

    SELECT TOP (5) so.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], COUNT(*) AS [Orders],
           SUM(CASE WHEN so.[Status] <> 8 THEN so.[Total] ELSE 0 END) AS [Gmv], s.[Rating]
    FROM [ordering].[SellerOrders] so
    JOIN @O o ON o.[Id] = so.[OrderId]
    JOIN [sellers].[Sellers] s ON s.[Id] = so.[SellerId]
    GROUP BY so.[SellerId], s.[SellerCode], s.[StoreName], s.[Rating]
    ORDER BY SUM(CASE WHEN so.[Status] <> 8 THEN so.[Total] ELSE 0 END) DESC, so.[SellerId];

    SELECT
        (SELECT COUNT(*) FROM [sellers].[Sellers] WHERE [Status] IN (2, 3)) AS [SellersToReview],
        (SELECT COUNT(*) FROM [catalog].[Products] WHERE [Status] = 2) AS [ProductsToApprove],
        (SELECT COUNT(*) FROM [ordering].[SellerOrders] WHERE [Status] = 1) AS [OrdersAwaitingAcceptance],
        (SELECT COUNT(*) FROM [ordering].[ReturnRequests] WHERE [Status] IN (1, 2, 4, 5, 6, 9)) AS [OpenReturns],
        (SELECT COUNT(*) FROM [payments].[Refunds] WHERE [Status] IN (1, 4)) AS [RefundsToProcess],
        (SELECT COUNT(*) FROM [payments].[PaymentIntents] WHERE [Status] = 5) AS [PaidNotPlaced],
        (SELECT COUNT(*) FROM [support].[Tickets] WHERE [Status] IN (1, 2)) AS [OpenTickets],
        (SELECT COUNT(*) FROM [reviews].[Reviews] WHERE [Status] = 1 AND [IsDeleted] = 0) AS [ReviewsToModerate],
        (SELECT COUNT(*) FROM [finance].[Settlements] WHERE [Status] = 1) AS [SettlementsToPay],
        ISNULL((SELECT SUM([NetAmount]) FROM [finance].[Settlements] WHERE [Status] = 1), 0) AS [SettlementsToPayAmount],
        ISNULL((SELECT SUM([Amount]) FROM [payments].[CodCollections] WHERE [RemittedAt] IS NULL), 0) AS [CodNotRemitted];
END
GO

-- Stored Procedures/reporting/usp_Sales_Daily.sql
-- Sales by local day (@UtcOffsetMinutes) for orders placed in [@From, @To) (UTC).
-- @SellerId NULL: the whole marketplace from ordering.Orders (GMV = grand total incl. delivery and COD fees).
-- @SellerId set: that seller's parcels from ordering.SellerOrders (no COD fee; the seller's share of the order).
-- Cancelled = value of lines cancelled; Returned = refund value of returns (not rejected/cancelled) on those orders.
CREATE OR ALTER PROCEDURE [reporting].[usp_Sales_Daily]
    @From             DATETIME2 (3),
    @To               DATETIME2 (3),
    @SellerId         BIGINT = NULL,
    @UtcOffsetMinutes INT    = 330
AS
BEGIN
    SET NOCOUNT ON;

    IF @SellerId IS NULL
        SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, o.[PlacedAt]) AS DATE) AS [Day],
               COUNT(*) AS [Orders], SUM(o.[ItemCount]) AS [Units], SUM(o.[ItemsTotal]) AS [ItemsValue],
               SUM(o.[DiscountTotal]) AS [Discount], SUM(o.[ShippingTotal]) AS [Shipping], SUM(o.[CodFee]) AS [CodFee],
               SUM(o.[GrandTotal]) AS [Gmv], SUM(o.[TaxTotal]) AS [Tax],
               SUM(ISNULL(c.[Amount], 0)) AS [Cancelled], SUM(ISNULL(r.[Amount], 0)) AS [Returned],
               SUM(o.[GrandTotal]) - SUM(ISNULL(c.[Amount], 0)) - SUM(ISNULL(r.[Amount], 0)) AS [NetSales],
               SUM(CASE WHEN o.[PaymentMethod] = 1 THEN 1 ELSE 0 END) AS [CodOrders]
        FROM [ordering].[Orders] o
        OUTER APPLY (SELECT SUM(x.[Amount]) AS [Amount] FROM [ordering].[Cancellations] x WHERE x.[OrderId] = o.[Id]) c
        OUTER APPLY (SELECT SUM(x.[RefundAmount]) AS [Amount] FROM [ordering].[ReturnRequests] x
                     WHERE x.[OrderId] = o.[Id] AND x.[Type] = 1 AND x.[Status] NOT IN (3, 8)) r
        WHERE o.[PlacedAt] >= @From AND o.[PlacedAt] < @To
        GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, o.[PlacedAt]) AS DATE)
        ORDER BY [Day];
    ELSE
        SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, so.[CreatedAt]) AS DATE) AS [Day],
               COUNT(*) AS [Orders], SUM(so.[ItemCount]) AS [Units], SUM(so.[ItemsTotal]) AS [ItemsValue],
               SUM(so.[DiscountTotal]) AS [Discount], SUM(so.[ShippingFee]) AS [Shipping], CAST(0 AS DECIMAL (12, 2)) AS [CodFee],
               SUM(so.[Total]) AS [Gmv], SUM(so.[TaxTotal]) AS [Tax],
               SUM(ISNULL(c.[Amount], 0)) AS [Cancelled], SUM(ISNULL(r.[Amount], 0)) AS [Returned],
               SUM(so.[Total]) - SUM(ISNULL(c.[Amount], 0)) - SUM(ISNULL(r.[Amount], 0)) AS [NetSales],
               SUM(CASE WHEN o.[PaymentMethod] = 1 THEN 1 ELSE 0 END) AS [CodOrders]
        FROM [ordering].[SellerOrders] so
        JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
        OUTER APPLY (SELECT SUM(x.[Amount]) AS [Amount] FROM [ordering].[Cancellations] x WHERE x.[SellerOrderId] = so.[Id]) c
        OUTER APPLY (SELECT SUM(x.[RefundAmount]) AS [Amount] FROM [ordering].[ReturnRequests] x
                     WHERE x.[SellerOrderId] = so.[Id] AND x.[Type] = 1 AND x.[Status] NOT IN (3, 8)) r
        WHERE so.[SellerId] = @SellerId AND so.[CreatedAt] >= @From AND so.[CreatedAt] < @To
        GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, so.[CreatedAt]) AS DATE)
        ORDER BY [Day];
END
GO

-- Stored Procedures/reporting/usp_TopProducts.sql
-- Best-selling products for orders placed in [@From, @To) (UTC), cancelled lines excluded. @SellerId: one seller.
-- @SortBy: 'units' or revenue (default). Returned = units returned (requests not rejected/cancelled).
CREATE OR ALTER PROCEDURE [reporting].[usp_TopProducts]
    @From     DATETIME2 (3),
    @To       DATETIME2 (3),
    @SellerId BIGINT      = NULL,
    @Top      INT         = 20,
    @SortBy   VARCHAR (10) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@Top) oi.[ProductId], MAX(oi.[ProductName]) AS [ProductName], MAX(oi.[ProductSlug]) AS [ProductSlug],
           MAX(oi.[ImageUrl]) AS [ImageUrl], so.[SellerId], MAX(s.[StoreName]) AS [SellerName],
           COUNT(DISTINCT oi.[OrderId]) AS [Orders], SUM(oi.[Qty]) AS [Units], SUM(oi.[LineTotal]) AS [Revenue],
           SUM(oi.[ReturnedQty]) AS [ReturnedUnits]
    FROM [ordering].[OrderItems] oi
    JOIN [ordering].[SellerOrders] so ON so.[Id] = oi.[SellerOrderId]
    JOIN [sellers].[Sellers] s ON s.[Id] = so.[SellerId]
    WHERE oi.[CreatedAt] >= @From AND oi.[CreatedAt] < @To
      AND oi.[Status] <> 8
      AND (@SellerId IS NULL OR so.[SellerId] = @SellerId)
    GROUP BY oi.[ProductId], so.[SellerId]
    ORDER BY CASE WHEN @SortBy = 'units' THEN SUM(oi.[Qty]) END DESC,
             SUM(oi.[LineTotal]) DESC, oi.[ProductId];
END
GO

-- Stored Procedures/reporting/usp_TopSellers.sql
-- Sellers ranked by GMV (their parcels' totals, cancelled parcels excluded) for orders placed in [@From, @To) (UTC),
-- with cancellation and return counts and the current rating.
CREATE OR ALTER PROCEDURE [reporting].[usp_TopSellers]
    @From DATETIME2 (3),
    @To   DATETIME2 (3),
    @Top  INT = 20
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@Top) so.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], s.[Rating], s.[IsOfficialStore],
           COUNT(*) AS [Orders],
           SUM(CASE WHEN so.[Status] = 8 THEN 1 ELSE 0 END) AS [Cancelled],
           SUM(CASE WHEN so.[Status] = 11 THEN 1 ELSE 0 END) AS [Rto],
           SUM(CASE WHEN so.[Status] = 7 THEN 1 ELSE 0 END) AS [Delivered],
           SUM(CASE WHEN so.[Status] <> 8 THEN so.[ItemCount] ELSE 0 END) AS [Units],
           SUM(CASE WHEN so.[Status] <> 8 THEN so.[Total] ELSE 0 END) AS [Gmv],
           (SELECT COUNT(*) FROM [ordering].[ReturnRequests] r
            WHERE r.[SellerId] = so.[SellerId] AND r.[RequestedAt] >= @From AND r.[RequestedAt] < @To AND r.[Status] NOT IN (3, 8)) AS [Returns]
    FROM [ordering].[SellerOrders] so
    JOIN [sellers].[Sellers] s ON s.[Id] = so.[SellerId]
    WHERE so.[CreatedAt] >= @From AND so.[CreatedAt] < @To
    GROUP BY so.[SellerId], s.[SellerCode], s.[StoreName], s.[Rating], s.[IsOfficialStore]
    ORDER BY SUM(CASE WHEN so.[Status] <> 8 THEN so.[Total] ELSE 0 END) DESC, so.[SellerId];
END
GO

-- Stored Procedures/reporting/usp_Returns_Report.sql
-- Returns and exchanges requested in [@From, @To) (UTC); @SellerId: one seller.
-- Result sets: 1) totals (requests, returns, exchanges, rejected, refund value, units returned, units delivered in the
-- same period and the return rate), 2) by reason, 3) by top-level category, 4) by seller (top 20).
-- Rejected (3) and buyer-cancelled (8) requests are counted separately and left out of the units and value.
CREATE OR ALTER PROCEDURE [reporting].[usp_Returns_Report]
    @From     DATETIME2 (3),
    @To       DATETIME2 (3),
    @SellerId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @R TABLE ([Id] BIGINT PRIMARY KEY, [SellerId] BIGINT, [Type] TINYINT, [Status] TINYINT, [ReasonCode] VARCHAR (30),
                      [RefundAmount] DECIMAL (12, 2), [Active] BIT);
    INSERT INTO @R
    SELECT r.[Id], r.[SellerId], r.[Type], r.[Status], r.[ReasonCode], r.[RefundAmount],
           CASE WHEN r.[Status] IN (3, 8) THEN 0 ELSE 1 END
    FROM [ordering].[ReturnRequests] r
    WHERE r.[RequestedAt] >= @From AND r.[RequestedAt] < @To
      AND (@SellerId IS NULL OR r.[SellerId] = @SellerId);

    DECLARE @Delivered INT = ISNULL((SELECT SUM(oi.[Qty])
                                     FROM [ordering].[SellerOrders] so
                                     JOIN [ordering].[OrderItems] oi ON oi.[SellerOrderId] = so.[Id]
                                     WHERE so.[DeliveredAt] >= @From AND so.[DeliveredAt] < @To
                                       AND (@SellerId IS NULL OR so.[SellerId] = @SellerId)
                                       AND oi.[Status] IN (7, 9, 10)), 0);
    DECLARE @Units INT = ISNULL((SELECT SUM(ri.[Qty]) FROM [ordering].[ReturnItems] ri JOIN @R r ON r.[Id] = ri.[ReturnRequestId]
                                 WHERE r.[Active] = 1), 0);

    SELECT COUNT(*) AS [Requests],
           SUM(CASE WHEN [Type] = 1 AND [Active] = 1 THEN 1 ELSE 0 END) AS [Returns],
           SUM(CASE WHEN [Type] = 2 AND [Active] = 1 THEN 1 ELSE 0 END) AS [Exchanges],
           SUM(CASE WHEN [Status] = 3 THEN 1 ELSE 0 END) AS [Rejected],
           SUM(CASE WHEN [Status] = 8 THEN 1 ELSE 0 END) AS [CancelledByBuyer],
           SUM(CASE WHEN [Status] IN (1, 2, 4, 5, 6, 9) THEN 1 ELSE 0 END) AS [Open],
           ISNULL(SUM(CASE WHEN [Type] = 1 AND [Active] = 1 THEN [RefundAmount] END), 0) AS [RefundValue],
           @Units AS [UnitsReturned], @Delivered AS [UnitsDelivered],
           CASE WHEN @Delivered = 0 THEN 0 ELSE CAST(100.0 * @Units / @Delivered AS DECIMAL (6, 2)) END AS [ReturnRatePercent]
    FROM @R;

    SELECT r.[ReasonCode], COUNT(*) AS [Requests], SUM(CASE WHEN r.[Type] = 2 THEN 1 ELSE 0 END) AS [Exchanges],
           ISNULL(SUM(ri.[Qty]), 0) AS [Units], ISNULL(SUM(CASE WHEN r.[Type] = 1 THEN r.[RefundAmount] END), 0) AS [RefundValue]
    FROM @R r
    OUTER APPLY (SELECT SUM(x.[Qty]) AS [Qty] FROM [ordering].[ReturnItems] x WHERE x.[ReturnRequestId] = r.[Id]) ri
    WHERE r.[Active] = 1
    GROUP BY r.[ReasonCode]
    ORDER BY COUNT(*) DESC, r.[ReasonCode];

    SELECT ISNULL(top1.[Id], c.[Id]) AS [CategoryId], ISNULL(top1.[Name], c.[Name]) AS [CategoryName],
           COUNT(DISTINCT r.[Id]) AS [Requests], SUM(ri.[Qty]) AS [Units], SUM(ri.[RefundAmount]) AS [RefundValue]
    FROM @R r
    JOIN [ordering].[ReturnItems] ri ON ri.[ReturnRequestId] = r.[Id]
    JOIN [ordering].[OrderItems] oi ON oi.[Id] = ri.[OrderItemId]
    JOIN [catalog].[Products] p ON p.[Id] = oi.[ProductId]
    JOIN [catalog].[Categories] c ON c.[Id] = p.[CategoryId]
    LEFT JOIN [catalog].[Categories] par ON par.[Id] = c.[ParentId]
    LEFT JOIN [catalog].[Categories] top1 ON top1.[Id] = ISNULL(par.[ParentId], c.[ParentId])
    WHERE r.[Active] = 1
    GROUP BY ISNULL(top1.[Id], c.[Id]), ISNULL(top1.[Name], c.[Name])
    ORDER BY SUM(ri.[Qty]) DESC;

    SELECT TOP (20) r.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], COUNT(*) AS [Requests],
           SUM(CASE WHEN r.[Active] = 1 THEN 1 ELSE 0 END) AS [Accepted],
           ISNULL(SUM(CASE WHEN r.[Type] = 1 AND r.[Active] = 1 THEN r.[RefundAmount] END), 0) AS [RefundValue]
    FROM @R r
    JOIN [sellers].[Sellers] s ON s.[Id] = r.[SellerId]
    GROUP BY r.[SellerId], s.[SellerCode], s.[StoreName]
    ORDER BY COUNT(*) DESC, r.[SellerId];
END
GO

-- Stored Procedures/reporting/usp_Payments_Reconciliation.sql
-- Payments reconciliation for [@From, @To) (UTC), by local day (@UtcOffsetMinutes). Compare result 2 with the payment
-- gateway's settlement report (captured payments by payment id) and the courier COD remittance reports.
-- Result sets:
--   1) totals for the period
--   2) per day: captured online payments (count, amount), online orders paid (from ordering), gateway refunds and bank
--      refunds completed, COD collected and COD remitted
--   3) captured payments (one row per gateway payment id) with the order they paid; Issue says what does not match
--   4) exceptions: captured but no order, order paid online without a captured payment, amount mismatches, failed
--      refunds, COD cash not remitted after @CodRemitDays days
-- Reporting procedure: reads payments and ordering (read only).
CREATE OR ALTER PROCEDURE [reporting].[usp_Payments_Reconciliation]
    @From             DATETIME2 (3),
    @To               DATETIME2 (3),
    @UtcOffsetMinutes INT = 330,
    @CodRemitDays     INT = 15
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    -- Captured payments in the period (by capture time).
    DECLARE @Cap TABLE ([TransactionId] BIGINT PRIMARY KEY, [IntentId] BIGINT, [GatewayPaymentId] VARCHAR (64), [Method] VARCHAR (20),
                        [Amount] DECIMAL (12, 2), [CapturedAt] DATETIME2 (3), [Gateway] VARCHAR (20), [IntentAmount] DECIMAL (12, 2),
                        [IntentStatus] TINYINT, [OrderId] BIGINT);
    INSERT INTO @Cap
    SELECT t.[Id], t.[IntentId], t.[GatewayPaymentId], t.[Method], t.[Amount], ISNULL(t.[UpdatedAt], t.[CreatedAt]), i.[Gateway],
           i.[Amount], i.[Status], i.[OrderId]
    FROM [payments].[PaymentTransactions] t
    JOIN [payments].[PaymentIntents] i ON i.[Id] = t.[IntentId]
    WHERE t.[Status] = 2 AND ISNULL(t.[UpdatedAt], t.[CreatedAt]) >= @From AND ISNULL(t.[UpdatedAt], t.[CreatedAt]) < @To;

    DECLARE @Paid TABLE ([OrderId] BIGINT PRIMARY KEY, [OrderNumber] VARCHAR (16), [GrandTotal] DECIMAL (12, 2), [PaidAt] DATETIME2 (3));
    INSERT INTO @Paid
    SELECT o.[Id], o.[OrderNumber], o.[GrandTotal], o.[PaidAt]
    FROM [ordering].[Orders] o
    WHERE o.[PaymentMethod] = 2 AND o.[PaidAt] >= @From AND o.[PaidAt] < @To;

    DECLARE @Ref TABLE ([Id] BIGINT PRIMARY KEY, [Method] TINYINT, [Amount] DECIMAL (12, 2), [CompletedAt] DATETIME2 (3));
    INSERT INTO @Ref
    SELECT r.[Id], r.[Method], r.[Amount], r.[CompletedAt]
    FROM [payments].[Refunds] r
    WHERE r.[Status] = 3 AND r.[CompletedAt] >= @From AND r.[CompletedAt] < @To;

    SELECT (SELECT COUNT(*) FROM @Cap) AS [CapturedCount],
           ISNULL((SELECT SUM([Amount]) FROM @Cap), 0) AS [CapturedAmount],
           (SELECT COUNT(*) FROM @Paid) AS [OnlineOrders],
           ISNULL((SELECT SUM([GrandTotal]) FROM @Paid), 0) AS [OnlineOrdersAmount],
           ISNULL((SELECT SUM([Amount]) FROM @Ref WHERE [Method] = 1), 0) AS [GatewayRefunds],
           ISNULL((SELECT SUM([Amount]) FROM @Ref WHERE [Method] = 2), 0) AS [BankRefunds],
           ISNULL((SELECT SUM([Amount]) FROM [payments].[CodCollections] WHERE [CollectedAt] >= @From AND [CollectedAt] < @To), 0) AS [CodCollected],
           ISNULL((SELECT SUM([Amount]) FROM [payments].[CodCollections] WHERE [RemittedAt] >= @From AND [RemittedAt] < @To), 0) AS [CodRemitted],
           ISNULL((SELECT SUM([Amount]) FROM [payments].[CodCollections] WHERE [RemittedAt] IS NULL), 0) AS [CodOutstanding],
           ISNULL((SELECT SUM([Amount]) FROM @Cap), 0) - ISNULL((SELECT SUM([Amount]) FROM @Ref WHERE [Method] = 1), 0) AS [NetGatewayAmount];

    ;WITH d AS
    (
        SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [CapturedAt]) AS DATE) AS [Day], COUNT(*) AS [CapturedCount], SUM([Amount]) AS [CapturedAmount],
               0 AS [OnlineOrders], CAST(0 AS DECIMAL (14, 2)) AS [OnlineOrdersAmount], CAST(0 AS DECIMAL (14, 2)) AS [GatewayRefunds],
               CAST(0 AS DECIMAL (14, 2)) AS [BankRefunds], CAST(0 AS DECIMAL (14, 2)) AS [CodCollected], CAST(0 AS DECIMAL (14, 2)) AS [CodRemitted]
        FROM @Cap GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [CapturedAt]) AS DATE)
        UNION ALL
        SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [PaidAt]) AS DATE), 0, 0, COUNT(*), SUM([GrandTotal]), 0, 0, 0, 0
        FROM @Paid GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [PaidAt]) AS DATE)
        UNION ALL
        SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [CompletedAt]) AS DATE), 0, 0, 0, 0,
               SUM(CASE WHEN [Method] = 1 THEN [Amount] ELSE 0 END), SUM(CASE WHEN [Method] = 2 THEN [Amount] ELSE 0 END), 0, 0
        FROM @Ref GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [CompletedAt]) AS DATE)
        UNION ALL
        SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [CollectedAt]) AS DATE), 0, 0, 0, 0, 0, 0, SUM([Amount]), 0
        FROM [payments].[CodCollections] WHERE [CollectedAt] >= @From AND [CollectedAt] < @To
        GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [CollectedAt]) AS DATE)
        UNION ALL
        SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [RemittedAt]) AS DATE), 0, 0, 0, 0, 0, 0, 0, SUM([Amount])
        FROM [payments].[CodCollections] WHERE [RemittedAt] >= @From AND [RemittedAt] < @To
        GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [RemittedAt]) AS DATE)
    )
    SELECT [Day], SUM([CapturedCount]) AS [CapturedCount], SUM([CapturedAmount]) AS [CapturedAmount], SUM([OnlineOrders]) AS [OnlineOrders],
           SUM([OnlineOrdersAmount]) AS [OnlineOrdersAmount], SUM([GatewayRefunds]) AS [GatewayRefunds], SUM([BankRefunds]) AS [BankRefunds],
           SUM([CodCollected]) AS [CodCollected], SUM([CodRemitted]) AS [CodRemitted]
    FROM d
    GROUP BY [Day]
    ORDER BY [Day];

    SELECT c.[TransactionId], c.[Gateway], c.[GatewayPaymentId], c.[Method], c.[Amount], c.[CapturedAt], c.[IntentAmount],
           c.[IntentStatus], o.[OrderNumber], o.[GrandTotal] AS [OrderTotal],
           CASE WHEN c.[OrderId] IS NULL OR o.[Id] IS NULL THEN 'NoOrder'
                WHEN c.[Amount] <> c.[IntentAmount] OR c.[Amount] <> o.[GrandTotal] THEN 'AmountMismatch'
                ELSE NULL END AS [Issue]
    FROM @Cap c
    LEFT JOIN [ordering].[Orders] o ON o.[Id] = c.[OrderId]
    ORDER BY c.[CapturedAt], c.[TransactionId];

    -- Exceptions (not limited to captured-in-period where noted).
    SELECT 'CapturedNoOrder' AS [Type], c.[GatewayPaymentId] AS [Reference], CAST(NULL AS VARCHAR (16)) AS [OrderNumber], c.[Amount],
           c.[CapturedAt] AS [At], N'Payment captured but no order was placed (refund it at Admin > Refunds > Paid, not placed).' AS [Detail]
    FROM @Cap c WHERE c.[OrderId] IS NULL
    UNION ALL
    SELECT 'AmountMismatch', c.[GatewayPaymentId], o.[OrderNumber], c.[Amount], c.[CapturedAt],
           N'Captured ' + CAST(c.[Amount] AS NVARCHAR (20)) + N' but the order total is ' + CAST(o.[GrandTotal] AS NVARCHAR (20)) + N'.'
    FROM @Cap c JOIN [ordering].[Orders] o ON o.[Id] = c.[OrderId]
    WHERE c.[Amount] <> o.[GrandTotal]
    UNION ALL
    SELECT 'PaidNoCapture', CAST(NULL AS VARCHAR (64)), p.[OrderNumber], p.[GrandTotal], p.[PaidAt],
           N'Order marked paid online but no captured gateway payment is recorded.'
    FROM @Paid p
    WHERE NOT EXISTS (SELECT 1 FROM [payments].[PaymentIntents] i
                      JOIN [payments].[PaymentTransactions] t ON t.[IntentId] = i.[Id] AND t.[Status] = 2
                      WHERE i.[OrderId] = p.[OrderId])
    UNION ALL
    SELECT 'RefundFailed', r.[RefundNumber], r.[OrderNumber], r.[Amount], ISNULL(r.[UpdatedAt], r.[CreatedAt]),
           N'Refund failed: ' + ISNULL(r.[LastError], N'no detail')
    FROM [payments].[Refunds] r
    WHERE r.[Status] = 4
    UNION ALL
    SELECT 'CodNotRemitted', so.[SubOrderNumber], o.[OrderNumber], c.[Amount], c.[CollectedAt],
           N'Cash collected on ' + CONVERT(NVARCHAR (10), DATEADD(MINUTE, @UtcOffsetMinutes, c.[CollectedAt]), 23) + N' not yet remitted by the courier.'
    FROM [payments].[CodCollections] c
    JOIN [ordering].[SellerOrders] so ON so.[Id] = c.[SellerOrderId]
    JOIN [ordering].[Orders] o ON o.[Id] = c.[OrderId]
    WHERE c.[RemittedAt] IS NULL AND c.[CollectedAt] < DATEADD(DAY, -@CodRemitDays, @Now)
    ORDER BY [At];
END
GO

-- Stored Procedures/reporting/usp_SellerPayables_Report.sql
-- Per seller, the seller orders posted to the ledger in [@From, @To) (UTC): sales, refunds, net taxable value, commission,
-- GST on commission, TCS and net payable. The TCS columns (with the seller's GSTIN and state) are the input for the
-- marketplace's monthly GSTR-8 return. Totals in result 2.
CREATE OR ALTER PROCEDURE [reporting].[usp_SellerPayables_Report]
    @From     DATETIME2 (3),
    @To       DATETIME2 (3),
    @SellerId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], bd.[LegalName], bd.[Gstin], LEFT(bd.[Gstin], 2) AS [GstStateCode],
           COUNT(*) AS [Orders], SUM(p.[SaleAmount]) AS [Sales], SUM(p.[RefundAmount]) AS [Refunds],
           SUM(p.[SaleAmount] - p.[RefundAmount]) AS [NetSales], SUM(p.[TaxableValue]) AS [TaxableValue],
           SUM(p.[Commission]) AS [Commission], SUM(p.[CommissionGst]) AS [CommissionGst], SUM(p.[Tcs]) AS [Tcs],
           SUM(p.[ShippingCredit]) AS [ShippingCredit], SUM(p.[NetAmount]) AS [NetPayable]
    FROM [finance].[SellerOrderPostings] p
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    LEFT JOIN [sellers].[SellerBusinessDetails] bd ON bd.[SellerId] = p.[SellerId]
    WHERE p.[PostedAt] >= @From AND p.[PostedAt] < @To
      AND (@SellerId IS NULL OR p.[SellerId] = @SellerId)
    GROUP BY p.[SellerId], s.[SellerCode], s.[StoreName], bd.[LegalName], bd.[Gstin]
    ORDER BY SUM(p.[SaleAmount]) DESC, p.[SellerId];

    SELECT COUNT(*) AS [Orders], ISNULL(SUM(p.[SaleAmount]), 0) AS [Sales], ISNULL(SUM(p.[RefundAmount]), 0) AS [Refunds],
           ISNULL(SUM(p.[SaleAmount] - p.[RefundAmount]), 0) AS [NetSales], ISNULL(SUM(p.[TaxableValue]), 0) AS [TaxableValue],
           ISNULL(SUM(p.[Commission]), 0) AS [Commission], ISNULL(SUM(p.[CommissionGst]), 0) AS [CommissionGst],
           ISNULL(SUM(p.[Tcs]), 0) AS [Tcs], ISNULL(SUM(p.[ShippingCredit]), 0) AS [ShippingCredit],
           ISNULL(SUM(p.[NetAmount]), 0) AS [NetPayable]
    FROM [finance].[SellerOrderPostings] p
    WHERE p.[PostedAt] >= @From AND p.[PostedAt] < @To
      AND (@SellerId IS NULL OR p.[SellerId] = @SellerId);
END
GO

-- Stored Procedures/reporting/usp_Seller_Dashboard.sql
-- Seller dashboard for the seller's parcels created in [@From, @To) (UTC), days in local time (@UtcOffsetMinutes).
-- Result sets: 1) KPIs for the period, 2) per day: orders, units, sales, 3) work waiting now (orders to accept, to pack,
-- to ship, in transit, returns to handle, questions to answer, reviews), 4) top 5 products by sales.
-- Sales = value of the seller's lines (after discounts, before delivery fees), cancelled lines excluded.
-- Reporting procedure: reads ordering, reviews and sellers (read only). The payout summary comes from
-- finance.usp_Ledger_Balance and low stock from inventory (separate calls).
CREATE OR ALTER PROCEDURE [reporting].[usp_Seller_Dashboard]
    @SellerId         BIGINT,
    @From             DATETIME2 (3),
    @To               DATETIME2 (3),
    @UtcOffsetMinutes INT = 330
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @S TABLE ([Id] BIGINT PRIMARY KEY, [Status] TINYINT, [CreatedAt] DATETIME2 (3));
    INSERT INTO @S
    SELECT so.[Id], so.[Status], so.[CreatedAt]
    FROM [ordering].[SellerOrders] so
    WHERE so.[SellerId] = @SellerId AND so.[CreatedAt] >= @From AND so.[CreatedAt] < @To;

    DECLARE @Orders INT = (SELECT COUNT(*) FROM @S);
    DECLARE @Sales DECIMAL (14, 2) = ISNULL((SELECT SUM(oi.[LineTotal]) FROM [ordering].[OrderItems] oi JOIN @S s ON s.[Id] = oi.[SellerOrderId]
                                             WHERE oi.[Status] <> 8), 0);
    DECLARE @Delivered INT = ISNULL((SELECT SUM(oi.[Qty]) FROM [ordering].[OrderItems] oi JOIN @S s ON s.[Id] = oi.[SellerOrderId]
                                     WHERE oi.[Status] IN (7, 9, 10)), 0);
    DECLARE @Returned INT = ISNULL((SELECT SUM(ri.[Qty]) FROM [ordering].[ReturnItems] ri
                                    JOIN [ordering].[ReturnRequests] r ON r.[Id] = ri.[ReturnRequestId]
                                    JOIN @S s ON s.[Id] = r.[SellerOrderId]
                                    WHERE r.[Status] NOT IN (3, 8)), 0);

    SELECT @Orders AS [Orders],
           ISNULL((SELECT SUM(oi.[Qty]) FROM [ordering].[OrderItems] oi JOIN @S s ON s.[Id] = oi.[SellerOrderId] WHERE oi.[Status] <> 8), 0) AS [Units],
           @Sales AS [Sales],
           CASE WHEN @Orders = 0 THEN 0 ELSE CAST(@Sales / @Orders AS DECIMAL (12, 2)) END AS [AverageOrderValue],
           (SELECT COUNT(*) FROM @S WHERE [Status] = 8) AS [Cancelled],
           (SELECT COUNT(*) FROM @S WHERE [Status] = 11) AS [Rto],
           (SELECT COUNT(*) FROM @S WHERE [Status] = 7) AS [Delivered],
           @Delivered AS [DeliveredUnits], @Returned AS [ReturnedUnits],
           CASE WHEN @Delivered = 0 THEN 0 ELSE CAST(100.0 * @Returned / @Delivered AS DECIMAL (6, 2)) END AS [ReturnRatePercent],
           (SELECT [Rating] FROM [sellers].[Sellers] WHERE [Id] = @SellerId) AS [Rating];

    SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, s.[CreatedAt]) AS DATE) AS [Day], COUNT(DISTINCT s.[Id]) AS [Orders],
           ISNULL(SUM(CASE WHEN oi.[Status] <> 8 THEN oi.[Qty] END), 0) AS [Units],
           ISNULL(SUM(CASE WHEN oi.[Status] <> 8 THEN oi.[LineTotal] END), 0) AS [Sales]
    FROM @S s
    JOIN [ordering].[OrderItems] oi ON oi.[SellerOrderId] = s.[Id]
    GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, s.[CreatedAt]) AS DATE)
    ORDER BY [Day];

    SELECT
        (SELECT COUNT(*) FROM [ordering].[SellerOrders] WHERE [SellerId] = @SellerId AND [Status] = 1) AS [ToAccept],
        (SELECT COUNT(*) FROM [ordering].[SellerOrders] WHERE [SellerId] = @SellerId AND [Status] = 2) AS [ToPack],
        (SELECT COUNT(*) FROM [ordering].[SellerOrders] WHERE [SellerId] = @SellerId AND [Status] IN (3, 4)) AS [ToShip],
        (SELECT COUNT(*) FROM [ordering].[SellerOrders] WHERE [SellerId] = @SellerId AND [Status] IN (5, 6)) AS [InTransit],
        (SELECT COUNT(*) FROM [ordering].[ReturnRequests] WHERE [SellerId] = @SellerId AND [Status] IN (1, 2, 4, 5, 6, 9)) AS [OpenReturns],
        (SELECT COUNT(*) FROM [reviews].[ProductQuestions]
         WHERE [SellerId] = @SellerId AND [Status] = 1 AND [AnswerCount] = 0) AS [QuestionsToAnswer];

    SELECT TOP (5) oi.[ProductId], MAX(oi.[ProductName]) AS [ProductName], MAX(oi.[ProductSlug]) AS [ProductSlug],
           MAX(oi.[ImageUrl]) AS [ImageUrl], SUM(oi.[Qty]) AS [Units], SUM(oi.[LineTotal]) AS [Revenue],
           SUM(oi.[ReturnedQty]) AS [ReturnedUnits]
    FROM [ordering].[OrderItems] oi JOIN @S s ON s.[Id] = oi.[SellerOrderId]
    WHERE oi.[Status] <> 8
    GROUP BY oi.[ProductId]
    ORDER BY SUM(oi.[LineTotal]) DESC, oi.[ProductId];
END
GO

PRINT N'--- Seed data ---';
GO

-- Seed/finance.CommissionRules.sql
-- Seed (Phase 7): the default commission rule, 10% with no fixed fee, from 1 Nov 2026. PLACEHOLDER: replace it with the
-- commission agreed by the business (Admin > Finance > Commission rules), and add category or seller rules as needed.
-- Inserted only when no default rule exists, so admin changes are kept.
IF NOT EXISTS (SELECT 1 FROM [finance].[CommissionRules] WHERE [Scope] = 1)
BEGIN
    INSERT INTO [finance].[CommissionRules] ([Scope], [Percent], [FixedFee], [EffectiveFrom], [Note])
    VALUES (1, 10.00, 0, '2026-11-01', N'Default commission (placeholder - replace with the agreed rate)');
    PRINT N'Seeded the default commission rule (10%)';
END
GO

-- Seed/notifications.Templates_Finance.sql
-- Seed (Phase 7): notification templates for seller payouts. Insert-only: rows an admin has already edited are kept.
-- Channel: 1 = SMS, 2 = Email, 3 = In-app. Audience 2 = Seller. Category 'account' (payouts are always sent).
-- Placeholders: {{name}}, {{link}}, {{settlementNumber}}, {{amount}} (e.g. "₹12,450.00"), {{utr}}, {{paidOn}},
-- {{periodTo}}, {{orderCount}} ("2 orders", "1 order" or "adjustments"), {{bankLast4}}.
-- DltTemplateId is NULL until the SMS texts are registered on the DLT portal; the SMS text must then match exactly.
MERGE [notifications].[NotificationTemplates] AS t
USING (VALUES
    ('seller.payout.generated', 2, 2, 'account', 1, N'Payout scheduled (email)', N'Payout {{settlementNumber}} of {{amount}} is scheduled',
     N'Hello {{name}},

Your payout {{settlementNumber}} for {{orderCount}} up to {{periodTo}} has been generated.

Amount: {{amount}}
Bank account: ending {{bankLast4}}

We will transfer it within 2 working days and send you the bank reference. See the breakdown here: {{link}}', NULL),
    ('seller.payout.generated', 3, 2, 'account', 1, N'Payout scheduled (in-app)', N'Payout {{settlementNumber}} scheduled',
     N'{{amount}} for {{orderCount}} will be transferred to your account ending {{bankLast4}}.', NULL),

    ('seller.payout.paid', 1, 2, 'account', 1, N'Payout paid (SMS)', NULL,
     N'VIENTO: Payout {{settlementNumber}} of {{amount}} has been sent to your bank account ending {{bankLast4}}. UTR {{utr}}.', NULL),
    ('seller.payout.paid', 2, 2, 'account', 1, N'Payout paid (email)', N'Payout {{settlementNumber}} of {{amount}} sent',
     N'Hello {{name}},

We have transferred your payout {{settlementNumber}}.

Amount: {{amount}}
Paid on: {{paidOn}}
Bank account: ending {{bankLast4}}
Bank reference (UTR): {{utr}}

Download the statement from Payments in your seller panel: {{link}}', NULL),
    ('seller.payout.paid', 3, 2, 'account', 1, N'Payout paid (in-app)', N'Payout {{settlementNumber}} sent',
     N'{{amount}} sent to your account ending {{bankLast4}} on {{paidOn}}. UTR {{utr}}.', NULL)
) AS s ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
ON t.[Code] = s.[Code] AND t.[Channel] = s.[Channel]
WHEN NOT MATCHED THEN
    INSERT ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
    VALUES (s.[Code], s.[Channel], s.[Audience], s.[Category], s.[IsTransactional], s.[Name], s.[Subject], s.[Body], s.[DltTemplateId]);
GO

PRINT N'Phase 7 deployment complete. Admins must sign in again to receive finance.view / finance.payout / reports.view in their token.';
GO
