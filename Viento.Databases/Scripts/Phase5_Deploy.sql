/* =====================================================================
   VIENTO - Phase 5 deployment script (Fulfilment, Shipping, Cancellations, Returns, Refunds, GST invoices)
   Run in SSMS against the Viento database, after the Phase 0, 1, 2, 3 and 4 deploy scripts.
   Safe to run more than once: columns, tables, indexes and types are created only if missing,
   procedures use CREATE OR ALTER, and seed rows are inserted only when missing.
   Generated from the individual files in this project; edit those, not this file.
   ===================================================================== */
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF SCHEMA_ID(N'ordering') IS NULL
    EXEC (N'CREATE SCHEMA [ordering] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'payments') IS NULL
    EXEC (N'CREATE SCHEMA [payments] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'shipping') IS NULL
    EXEC (N'CREATE SCHEMA [shipping] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'inventory') IS NULL
    EXEC (N'CREATE SCHEMA [inventory] AUTHORIZATION [dbo];');
GO

PRINT N'--- New columns on Phase 4 tables ---';
GO

-- Upgrade/Phase5_ExistingTables.sql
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

PRINT N'--- Tables ---';
GO

-- Tables/ordering/Cancellations.sql
-- One row per cancelled order line (a line is always cancelled in full). RequestId groups the lines cancelled together
-- by one action, and is also the refund's idempotency key.
-- RequestedBy: 1 = Customer, 2 = Seller, 3 = Admin, 4 = System (the seller did not accept in time).
-- Amount = the line total that is no longer payable (refunded when the order was paid online).
IF OBJECT_ID(N'[ordering].[Cancellations]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [ordering].[Cancellations]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Cancellations_Order' AND object_id = OBJECT_ID(N'[ordering].[Cancellations]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Cancellations_Order]
        ON [ordering].[Cancellations] ([OrderId] ASC);
    PRINT N'Created index IX_Cancellations_Order';
END
GO

-- Tables/ordering/ReturnRequests.sql
-- A buyer's return or exchange request for delivered items of one seller order.
-- ReturnNumber = "R" + SubOrderNumber + "-" + n (RVN2612010001-1-1). Type: 1 = Return (refund), 2 = Exchange (replacement).
-- Status: 1 = Requested, 2 = Approved, 3 = Rejected, 4 = PickupScheduled, 5 = PickedUp, 6 = Received (checked by the
-- seller), 7 = Refunded (refund issued), 8 = Cancelled (by the buyer), 9 = ReplacementShipped, 10 = Completed (exchange).
-- RefundMethod: 1 = Original payment (online orders), 2 = Bank transfer (cash on delivery orders). NULL for exchanges.
-- Bank*: where a cash-on-delivery refund is paid (account number encrypted by the API, last 4 digits in clear).
-- The pickup address is a snapshot of the order's delivery address.
IF OBJECT_ID(N'[ordering].[ReturnRequests]', N'U') IS NULL
BEGIN
    CREATE TABLE [ordering].[ReturnRequests]
    (
        [Id]            BIGINT          IDENTITY (1, 1) NOT NULL,
        [ReturnNumber]  VARCHAR (24)    NOT NULL,
        [OrderId]       BIGINT          NOT NULL,
        [SellerOrderId] BIGINT          NOT NULL,
        [SellerId]      BIGINT          NOT NULL,
        [UserId]        BIGINT          NOT NULL,
        [Type]          TINYINT         NOT NULL,
        [ReasonCode]    VARCHAR (30)    NOT NULL,
        [Comment]       NVARCHAR (1000) NULL,
        [Status]        TINYINT         NOT NULL CONSTRAINT [DF_ReturnRequests_Status] DEFAULT (1),
        [RefundMethod]  TINYINT         NULL,
        [RefundAmount]  DECIMAL (12, 2) NOT NULL,
        [SellerNote]    NVARCHAR (500)  NULL,
        [BankHolderName]       NVARCHAR (150) NULL,
        [BankAccountEncrypted] VARCHAR (1000) NULL,
        [BankAccountLast4]     CHAR (4)       NULL,
        [BankIfsc]             CHAR (11)      NULL,
        [ContactName]   NVARCHAR (150)  NOT NULL,
        [ContactMobile] VARCHAR (16)    NOT NULL,
        [Line1]         NVARCHAR (200)  NOT NULL,
        [Line2]         NVARCHAR (200)  NULL,
        [Landmark]      NVARCHAR (100)  NULL,
        [City]          NVARCHAR (100)  NOT NULL,
        [StateName]     NVARCHAR (100)  NOT NULL,
        [StateCode]     VARCHAR (5)     NOT NULL,
        [Pincode]       CHAR (6)        NOT NULL,
        [RequestedAt]   DATETIME2 (3)   NOT NULL CONSTRAINT [DF_ReturnRequests_RequestedAt] DEFAULT (SYSUTCDATETIME()),
        [ApprovedAt]    DATETIME2 (3)   NULL,
        [PickedUpAt]    DATETIME2 (3)   NULL,
        [ReceivedAt]    DATETIME2 (3)   NULL,
        [ClosedAt]      DATETIME2 (3)   NULL,
        [UpdatedAt]     DATETIME2 (3)   NULL,
        [UpdatedBy]     BIGINT          NULL,
        [RowVer]        ROWVERSION      NOT NULL,
        CONSTRAINT [PK_ReturnRequests] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_ReturnRequests_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
        CONSTRAINT [FK_ReturnRequests_SellerOrders] FOREIGN KEY ([SellerOrderId]) REFERENCES [ordering].[SellerOrders] ([Id]),
        CONSTRAINT [UQ_ReturnRequests_ReturnNumber] UNIQUE NONCLUSTERED ([ReturnNumber] ASC),
        CONSTRAINT [CK_ReturnRequests_Type] CHECK ([Type] IN (1, 2)),
        CONSTRAINT [CK_ReturnRequests_Status] CHECK ([Status] BETWEEN 1 AND 10),
        CONSTRAINT [CK_ReturnRequests_RefundMethod] CHECK (([Type] = 1 AND [RefundMethod] IN (1, 2)) OR ([Type] = 2 AND [RefundMethod] IS NULL)),
        CONSTRAINT [CK_ReturnRequests_RefundAmount] CHECK ([RefundAmount] >= 0)
    );
    PRINT N'Created [ordering].[ReturnRequests]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ReturnRequests_User' AND object_id = OBJECT_ID(N'[ordering].[ReturnRequests]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ReturnRequests_User]
        ON [ordering].[ReturnRequests] ([UserId] ASC, [RequestedAt] DESC);
    PRINT N'Created index IX_ReturnRequests_User';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ReturnRequests_Seller' AND object_id = OBJECT_ID(N'[ordering].[ReturnRequests]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ReturnRequests_Seller]
        ON [ordering].[ReturnRequests] ([SellerId] ASC, [Status] ASC, [RequestedAt] DESC);
    PRINT N'Created index IX_ReturnRequests_Seller';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ReturnRequests_SellerOrder' AND object_id = OBJECT_ID(N'[ordering].[ReturnRequests]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ReturnRequests_SellerOrder]
        ON [ordering].[ReturnRequests] ([SellerOrderId] ASC);
    PRINT N'Created index IX_ReturnRequests_SellerOrder';
END
GO

-- Tables/ordering/ReturnItems.sql
-- The lines (and quantities) in a return request. RefundAmount = the line total for the returned quantity (0 for an
-- exchange). Exchange: ExchangeVariantId is the replacement (the same variant, or another size/colour of the same
-- product at the same price).
IF OBJECT_ID(N'[ordering].[ReturnItems]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [ordering].[ReturnItems]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ReturnItems_OrderItem' AND object_id = OBJECT_ID(N'[ordering].[ReturnItems]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ReturnItems_OrderItem]
        ON [ordering].[ReturnItems] ([OrderItemId] ASC);
    PRINT N'Created index IX_ReturnItems_OrderItem';
END
GO

-- Tables/ordering/ReturnImages.sql
-- Photos the buyer attached to a return request (private storage; served through authorised endpoints only).
IF OBJECT_ID(N'[ordering].[ReturnImages]', N'U') IS NULL
BEGIN
    CREATE TABLE [ordering].[ReturnImages]
    (
        [Id]              BIGINT         IDENTITY (1, 1) NOT NULL,
        [ReturnRequestId] BIGINT         NOT NULL,
        [FileKey]         NVARCHAR (400) NOT NULL,
        [ContentType]     VARCHAR (50)   NOT NULL,
        [SortOrder]       INT            NOT NULL,
        CONSTRAINT [PK_ReturnImages] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_ReturnImages_ReturnRequests] FOREIGN KEY ([ReturnRequestId]) REFERENCES [ordering].[ReturnRequests] ([Id])
    );
    PRINT N'Created [ordering].[ReturnImages]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ReturnImages_Return' AND object_id = OBJECT_ID(N'[ordering].[ReturnImages]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ReturnImages_Return]
        ON [ordering].[ReturnImages] ([ReturnRequestId] ASC);
    PRINT N'Created index IX_ReturnImages_Return';
END
GO

-- Tables/ordering/DocumentCounters.sql
-- Running numbers for GST documents: one series per seller, document type and financial year (April-March, India time).
-- DocType: 'IN' = tax invoice, 'CN' = credit note. FinancialYear: '2627' = 1 Apr 2026 - 31 Mar 2027.
IF OBJECT_ID(N'[ordering].[DocumentCounters]', N'U') IS NULL
BEGIN
    CREATE TABLE [ordering].[DocumentCounters]
    (
        [SellerId]      BIGINT   NOT NULL,
        [DocType]       CHAR (2) NOT NULL,
        [FinancialYear] CHAR (4) NOT NULL,
        [LastNumber]    INT      NOT NULL,
        CONSTRAINT [PK_DocumentCounters] PRIMARY KEY CLUSTERED ([SellerId] ASC, [DocType] ASC, [FinancialYear] ASC),
        CONSTRAINT [CK_DocumentCounters_DocType] CHECK ([DocType] IN ('IN', 'CN'))
    );
    PRINT N'Created [ordering].[DocumentCounters]';
END
GO

-- Tables/ordering/Invoices.sql
-- GST tax invoice for one seller order, issued in the seller's name when the parcel is labelled (ready to ship).
-- InvoiceNumber = "INV/" + FinancialYear + "/" + 6-digit running number, unique per seller (each seller has its own GSTIN).
-- Amounts cover the invoiced lines (lines cancelled before invoicing are left out) and the delivery charge.
-- IsInterState: IGST when the seller's state differs from the delivery state, otherwise CGST + SGST.
-- Data is the JSON snapshot the PDF is rendered from; FileKey is the stored PDF (private storage).
IF OBJECT_ID(N'[ordering].[Invoices]', N'U') IS NULL
BEGIN
    CREATE TABLE [ordering].[Invoices]
    (
        [Id]            BIGINT          IDENTITY (1, 1) NOT NULL,
        [SellerOrderId] BIGINT          NOT NULL,
        [OrderId]       BIGINT          NOT NULL,
        [SellerId]      BIGINT          NOT NULL,
        [InvoiceNumber] VARCHAR (16)    NOT NULL,
        [FinancialYear] CHAR (4)        NOT NULL,
        [IssuedAt]      DATETIME2 (3)   NOT NULL,
        [IsInterState]  BIT             NOT NULL,
        [TaxableValue]  DECIMAL (12, 2) NOT NULL,
        [Cgst]          DECIMAL (12, 2) NOT NULL,
        [Sgst]          DECIMAL (12, 2) NOT NULL,
        [Igst]          DECIMAL (12, 2) NOT NULL,
        [Total]         DECIMAL (12, 2) NOT NULL,
        [Data]          NVARCHAR (MAX)  NOT NULL,
        [FileKey]       NVARCHAR (400)  NULL,
        CONSTRAINT [PK_Invoices] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_Invoices_SellerOrders] FOREIGN KEY ([SellerOrderId]) REFERENCES [ordering].[SellerOrders] ([Id]),
        CONSTRAINT [FK_Invoices_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
        CONSTRAINT [UQ_Invoices_SellerOrder] UNIQUE NONCLUSTERED ([SellerOrderId] ASC),
        CONSTRAINT [UQ_Invoices_SellerNumber] UNIQUE NONCLUSTERED ([SellerId] ASC, [InvoiceNumber] ASC),
        CONSTRAINT [CK_Invoices_Data] CHECK (ISJSON([Data]) = 1),
        CONSTRAINT [CK_Invoices_Totals] CHECK ([Total] = [TaxableValue] + [Cgst] + [Sgst] + [Igst])
    );
    PRINT N'Created [ordering].[Invoices]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Invoices_Order' AND object_id = OBJECT_ID(N'[ordering].[Invoices]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Invoices_Order]
        ON [ordering].[Invoices] ([OrderId] ASC);
    PRINT N'Created index IX_Invoices_Order';
END
GO

-- Tables/ordering/CreditNotes.sql
-- GST credit note against an invoice: items cancelled after invoicing, a parcel returned to origin (RTO), or a return.
-- CreditNoteNumber = "CN/" + FinancialYear + "/" + 6-digit running number, per seller. One credit note per source event:
-- (RefType, RefId) is unique. RefType: 'Return' (RefId = ordering.ReturnRequests.Id), 'Cancellation' or 'Rto'
-- (RefId = ordering.SellerOrders.Id).
IF OBJECT_ID(N'[ordering].[CreditNotes]', N'U') IS NULL
BEGIN
    CREATE TABLE [ordering].[CreditNotes]
    (
        [Id]               BIGINT          IDENTITY (1, 1) NOT NULL,
        [InvoiceId]        BIGINT          NOT NULL,
        [SellerOrderId]    BIGINT          NOT NULL,
        [OrderId]          BIGINT          NOT NULL,
        [SellerId]         BIGINT          NOT NULL,
        [CreditNoteNumber] VARCHAR (16)    NOT NULL,
        [FinancialYear]    CHAR (4)        NOT NULL,
        [RefType]          VARCHAR (20)    NOT NULL,
        [RefId]            BIGINT          NOT NULL,
        [IssuedAt]         DATETIME2 (3)   NOT NULL,
        [TaxableValue]     DECIMAL (12, 2) NOT NULL,
        [Cgst]             DECIMAL (12, 2) NOT NULL,
        [Sgst]             DECIMAL (12, 2) NOT NULL,
        [Igst]             DECIMAL (12, 2) NOT NULL,
        [Total]            DECIMAL (12, 2) NOT NULL,
        [Data]             NVARCHAR (MAX)  NOT NULL,
        [FileKey]          NVARCHAR (400)  NULL,
        CONSTRAINT [PK_CreditNotes] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_CreditNotes_Invoices] FOREIGN KEY ([InvoiceId]) REFERENCES [ordering].[Invoices] ([Id]),
        CONSTRAINT [FK_CreditNotes_SellerOrders] FOREIGN KEY ([SellerOrderId]) REFERENCES [ordering].[SellerOrders] ([Id]),
        CONSTRAINT [UQ_CreditNotes_SellerNumber] UNIQUE NONCLUSTERED ([SellerId] ASC, [CreditNoteNumber] ASC),
        CONSTRAINT [UQ_CreditNotes_Ref] UNIQUE NONCLUSTERED ([RefType] ASC, [RefId] ASC),
        CONSTRAINT [CK_CreditNotes_RefType] CHECK ([RefType] IN ('Return', 'Cancellation', 'Rto')),
        CONSTRAINT [CK_CreditNotes_Data] CHECK (ISJSON([Data]) = 1),
        CONSTRAINT [CK_CreditNotes_Totals] CHECK ([Total] = [TaxableValue] + [Cgst] + [Sgst] + [Igst])
    );
    PRINT N'Created [ordering].[CreditNotes]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_CreditNotes_Order' AND object_id = OBJECT_ID(N'[ordering].[CreditNotes]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_CreditNotes_Order]
        ON [ordering].[CreditNotes] ([OrderId] ASC);
    PRINT N'Created index IX_CreditNotes_Order';
END
GO

-- Tables/payments/Refunds.sql
-- Money going back to a buyer. RefundNumber (RF00000001) is derived from Id.
-- Method: 1 = Source (back to the original online payment through the gateway), 2 = BankTransfer (cash on delivery
-- orders: the admin pays the buyer's bank account and records the UTR).
-- Status: 1 = Pending (not yet sent / waiting for the admin), 2 = Processing (accepted by the gateway),
--         3 = Completed, 4 = Failed (retried by the background job until Attempts reaches the limit), 5 = Cancelled.
-- RefType / RefId: what the refund is for: 'Cancellation' (RefId = OrderId), 'Return' (ordering.ReturnRequests.Id),
-- 'PaidNotPlaced' (payments.PaymentIntents.Id: money captured but no order), 'Manual'.
-- IdempotencyKey makes creating the same refund twice harmless (e.g. cancel:{RequestId}, return:{ReturnId}).
-- The bank account number is encrypted by the API (Data Protection); only the last 4 digits are stored in clear.
IF OBJECT_ID(N'[payments].[Refunds]', N'U') IS NULL
BEGIN
    CREATE TABLE [payments].[Refunds]
    (
        [Id]                   BIGINT          IDENTITY (1, 1) NOT NULL,
        [RefundNumber]         AS ('RF' + RIGHT('0000000' + CAST([Id] AS VARCHAR (19)), 8)) PERSISTED,
        [IdempotencyKey]       VARCHAR (80)    NOT NULL,
        [OrderId]              BIGINT          NULL,
        [OrderNumber]          VARCHAR (16)    NULL,
        [UserId]               BIGINT          NOT NULL,
        [PaymentIntentId]      BIGINT          NULL,
        [Gateway]              VARCHAR (20)    NULL,
        [GatewayPaymentId]     VARCHAR (64)    NULL,
        [Method]               TINYINT         NOT NULL,
        [Amount]               DECIMAL (12, 2) NOT NULL,
        [Reason]               NVARCHAR (300)  NOT NULL,
        [RefType]              VARCHAR (20)    NOT NULL,
        [RefId]                BIGINT          NULL,
        [Status]               TINYINT         NOT NULL CONSTRAINT [DF_Refunds_Status] DEFAULT (1),
        [GatewayRefundId]      VARCHAR (64)    NULL,
        [BankHolderName]       NVARCHAR (150)  NULL,
        [BankAccountEncrypted] VARCHAR (1000)  NULL,
        [BankAccountLast4]     CHAR (4)        NULL,
        [BankIfsc]             CHAR (11)       NULL,
        [UtrNumber]            VARCHAR (40)    NULL,
        [Attempts]             INT             NOT NULL CONSTRAINT [DF_Refunds_Attempts] DEFAULT (0),
        [LastError]            NVARCHAR (500)  NULL,
        [CreatedBy]            BIGINT          NULL,
        [CreatedAt]            DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Refunds_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [ProcessedAt]          DATETIME2 (3)   NULL,
        [CompletedAt]          DATETIME2 (3)   NULL,
        [UpdatedAt]            DATETIME2 (3)   NULL,
        [UpdatedBy]            BIGINT          NULL,
        [RowVer]               ROWVERSION      NOT NULL,
        CONSTRAINT [PK_Refunds] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_Refunds_PaymentIntents] FOREIGN KEY ([PaymentIntentId]) REFERENCES [payments].[PaymentIntents] ([Id]),
        CONSTRAINT [UQ_Refunds_IdempotencyKey] UNIQUE NONCLUSTERED ([IdempotencyKey] ASC),
        CONSTRAINT [CK_Refunds_Method] CHECK ([Method] IN (1, 2)),
        CONSTRAINT [CK_Refunds_Status] CHECK ([Status] BETWEEN 1 AND 5),
        CONSTRAINT [CK_Refunds_Amount] CHECK ([Amount] > 0),
        CONSTRAINT [CK_Refunds_RefType] CHECK ([RefType] IN ('Cancellation', 'Return', 'PaidNotPlaced', 'Manual')),
        CONSTRAINT [CK_Refunds_Source] CHECK ([Method] = 2 OR ([PaymentIntentId] IS NOT NULL AND [GatewayPaymentId] IS NOT NULL))
    );
    PRINT N'Created [payments].[Refunds]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Refunds_RefundNumber' AND object_id = OBJECT_ID(N'[payments].[Refunds]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_Refunds_RefundNumber]
        ON [payments].[Refunds] ([RefundNumber] ASC);
    PRINT N'Created index UX_Refunds_RefundNumber';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Refunds_Order' AND object_id = OBJECT_ID(N'[payments].[Refunds]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Refunds_Order]
        ON [payments].[Refunds] ([OrderId] ASC)
        WHERE ([OrderId] IS NOT NULL);
    PRINT N'Created index IX_Refunds_Order';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Refunds_Due' AND object_id = OBJECT_ID(N'[payments].[Refunds]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Refunds_Due]
        ON [payments].[Refunds] ([Status] ASC, [Method] ASC, [CreatedAt] ASC)
        WHERE ([Status] IN (1, 2, 4));
    PRINT N'Created index IX_Refunds_Due';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Refunds_GatewayRefund' AND object_id = OBJECT_ID(N'[payments].[Refunds]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Refunds_GatewayRefund]
        ON [payments].[Refunds] ([GatewayRefundId] ASC)
        WHERE ([GatewayRefundId] IS NOT NULL);
    PRINT N'Created index IX_Refunds_GatewayRefund';
END
GO

-- Tables/payments/CodCollections.sql
-- Cash collected by the courier on delivery of a cash-on-delivery parcel (one row per seller order).
-- RemittedAt / RemittanceRef are filled in when the courier pays the cash to VIENTO (finance, Phase 7).
IF OBJECT_ID(N'[payments].[CodCollections]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [payments].[CodCollections]';
END
GO

-- Tables/shipping/CourierPartners.sql
-- Master: courier companies. Used for self-shipped parcels (the seller picks the courier and types the AWB) and to
-- show tracking links. TrackingUrlTemplate contains {awb}, replaced with the AWB number.
IF OBJECT_ID(N'[shipping].[CourierPartners]', N'U') IS NULL
BEGIN
    CREATE TABLE [shipping].[CourierPartners]
    (
        [Id]                  INT            IDENTITY (1, 1) NOT NULL,
        [Code]                VARCHAR (30)   NOT NULL,
        [Name]                NVARCHAR (100) NOT NULL,
        [TrackingUrlTemplate] NVARCHAR (300) NULL,
        [IsActive]            BIT            NOT NULL CONSTRAINT [DF_CourierPartners_IsActive] DEFAULT (1),
        [SortOrder]           INT            NOT NULL CONSTRAINT [DF_CourierPartners_SortOrder] DEFAULT (0),
        CONSTRAINT [PK_CourierPartners] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [UQ_CourierPartners_Code] UNIQUE NONCLUSTERED ([Code] ASC)
    );
    PRINT N'Created [shipping].[CourierPartners]';
END
GO

-- Tables/shipping/Shipments.sql
-- A parcel: the forward delivery of a seller order, a return pickup, or an exchange replacement.
-- Direction: 1 = Forward (seller -> buyer), 2 = ReturnPickup (buyer -> seller), 3 = Replacement (exchange, seller -> buyer).
-- Mode: 1 = Aggregator (Shiprocket, or the simulated provider in development: AWB, label, pickup and tracking come from
--           the provider), 2 = SelfShip (the seller books the courier and enters the AWB; status is updated by hand).
-- Provider: 'shiprocket', 'simulated' or 'self'.
-- Status: 1 = Created (AWB assigned / label ready), 2 = PickupScheduled, 3 = InTransit (picked up), 4 = OutForDelivery,
--         5 = Delivered, 6 = DeliveryFailed (attempt failed, will retry), 7 = RtoInitiated, 8 = RtoDelivered (back at
--         the seller), 9 = Cancelled.
-- The From/To addresses are snapshots. CodAmount is the cash the courier collects (0 for prepaid).
IF OBJECT_ID(N'[shipping].[Shipments]', N'U') IS NULL
BEGIN
    CREATE TABLE [shipping].[Shipments]
    (
        [Id]                 BIGINT          IDENTITY (1, 1) NOT NULL,
        [OrderId]            BIGINT          NOT NULL,
        [SellerOrderId]      BIGINT          NOT NULL,
        [SellerId]           BIGINT          NOT NULL,
        [ReturnRequestId]    BIGINT          NULL,
        [Direction]          TINYINT         NOT NULL,
        [Mode]               TINYINT         NOT NULL,
        [Provider]           VARCHAR (20)    NOT NULL,
        [ProviderOrderId]    VARCHAR (40)    NULL,
        [ProviderShipmentId] VARCHAR (40)    NULL,
        [CourierId]          INT             NULL,
        [CourierName]        NVARCHAR (100)  NULL,
        [Awb]                VARCHAR (40)    NULL,
        [TrackingUrl]        NVARCHAR (500)  NULL,
        [LabelFileKey]       NVARCHAR (400)  NULL,
        [LabelUrl]           NVARCHAR (500)  NULL,
        [Status]             TINYINT         NOT NULL CONSTRAINT [DF_Shipments_Status] DEFAULT (1),
        [IsCod]              BIT             NOT NULL,
        [CodAmount]          DECIMAL (12, 2) NOT NULL,
        [DeclaredValue]      DECIMAL (12, 2) NOT NULL,
        [WeightGrams]        INT             NOT NULL,
        [LengthCm]           DECIMAL (6, 1)  NOT NULL,
        [BreadthCm]          DECIMAL (6, 1)  NOT NULL,
        [HeightCm]           DECIMAL (6, 1)  NOT NULL,
        [FromName]           NVARCHAR (150)  NOT NULL,
        [FromMobile]         VARCHAR (16)    NOT NULL,
        [FromAddress]        NVARCHAR (500)  NOT NULL,
        [FromCity]           NVARCHAR (100)  NOT NULL,
        [FromState]          NVARCHAR (100)  NOT NULL,
        [FromPincode]        CHAR (6)        NOT NULL,
        [ToName]             NVARCHAR (150)  NOT NULL,
        [ToMobile]           VARCHAR (16)    NOT NULL,
        [ToAddress]          NVARCHAR (500)  NOT NULL,
        [ToCity]             NVARCHAR (100)  NOT NULL,
        [ToState]            NVARCHAR (100)  NOT NULL,
        [ToPincode]          CHAR (6)        NOT NULL,
        [PickupScheduledAt]  DATETIME2 (3)   NULL,
        [PickedUpAt]         DATETIME2 (3)   NULL,
        [DeliveredAt]        DATETIME2 (3)   NULL,
        [CancelledAt]        DATETIME2 (3)   NULL,
        [LastEventAt]        DATETIME2 (3)   NULL,
        [LastPolledAt]       DATETIME2 (3)   NULL,
        [CreatedBy]          BIGINT          NULL,
        [CreatedAt]          DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Shipments_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [UpdatedAt]          DATETIME2 (3)   NULL,
        [RowVer]             ROWVERSION      NOT NULL,
        CONSTRAINT [PK_Shipments] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_Shipments_Couriers] FOREIGN KEY ([CourierId]) REFERENCES [shipping].[CourierPartners] ([Id]),
        CONSTRAINT [CK_Shipments_Direction] CHECK ([Direction] BETWEEN 1 AND 3),
        CONSTRAINT [CK_Shipments_Mode] CHECK ([Mode] IN (1, 2)),
        CONSTRAINT [CK_Shipments_Status] CHECK ([Status] BETWEEN 1 AND 9),
        CONSTRAINT [CK_Shipments_Return] CHECK ([Direction] = 1 OR [ReturnRequestId] IS NOT NULL),
        CONSTRAINT [CK_Shipments_Parcel] CHECK ([WeightGrams] > 0 AND [LengthCm] > 0 AND [BreadthCm] > 0 AND [HeightCm] > 0
                                                AND [CodAmount] >= 0 AND [DeclaredValue] >= 0)
    );
    PRINT N'Created [shipping].[Shipments]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Shipments_SellerOrder' AND object_id = OBJECT_ID(N'[shipping].[Shipments]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Shipments_SellerOrder]
        ON [shipping].[Shipments] ([SellerOrderId] ASC, [Direction] ASC);
    PRINT N'Created index IX_Shipments_SellerOrder';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Shipments_Order' AND object_id = OBJECT_ID(N'[shipping].[Shipments]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Shipments_Order]
        ON [shipping].[Shipments] ([OrderId] ASC);
    PRINT N'Created index IX_Shipments_Order';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Shipments_Return' AND object_id = OBJECT_ID(N'[shipping].[Shipments]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Shipments_Return]
        ON [shipping].[Shipments] ([ReturnRequestId] ASC)
        WHERE ([ReturnRequestId] IS NOT NULL);
    PRINT N'Created index IX_Shipments_Return';
END
GO

-- An AWB identifies one live parcel per provider.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Shipments_Awb' AND object_id = OBJECT_ID(N'[shipping].[Shipments]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_Shipments_Awb]
        ON [shipping].[Shipments] ([Provider] ASC, [Awb] ASC)
        WHERE ([Awb] IS NOT NULL AND [Status] <> 9);
    PRINT N'Created index UX_Shipments_Awb';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Shipments_Active' AND object_id = OBJECT_ID(N'[shipping].[Shipments]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Shipments_Active]
        ON [shipping].[Shipments] ([Mode] ASC, [Status] ASC, [LastPolledAt] ASC)
        WHERE ([Status] IN (1, 2, 3, 4, 6, 7));
    PRINT N'Created index IX_Shipments_Active';
END
GO

-- Tables/shipping/ShipmentItems.sql
-- (link) The order lines and quantities packed in a shipment.
IF OBJECT_ID(N'[shipping].[ShipmentItems]', N'U') IS NULL
BEGIN
    CREATE TABLE [shipping].[ShipmentItems]
    (
        [ShipmentId]  BIGINT NOT NULL,
        [OrderItemId] BIGINT NOT NULL,
        [Qty]         INT    NOT NULL,
        CONSTRAINT [PK_ShipmentItems] PRIMARY KEY CLUSTERED ([ShipmentId] ASC, [OrderItemId] ASC),
        CONSTRAINT [FK_ShipmentItems_Shipments] FOREIGN KEY ([ShipmentId]) REFERENCES [shipping].[Shipments] ([Id]),
        CONSTRAINT [CK_ShipmentItems_Qty] CHECK ([Qty] > 0)
    );
    PRINT N'Created [shipping].[ShipmentItems]';
END
GO

-- Tables/shipping/ShipmentTrackingEvents.sql
-- Tracking scans of a shipment, newest last. Status is the mapped shipment status (see shipping.Shipments) or NULL for
-- an informational scan; ProviderStatus is the courier's own text.
-- Source: 1 = Webhook, 2 = Poll (status check), 3 = Seller, 4 = Admin, 5 = System.
-- DedupKey (per shipment) makes a replayed webhook or a repeated poll harmless.
IF OBJECT_ID(N'[shipping].[ShipmentTrackingEvents]', N'U') IS NULL
BEGIN
    CREATE TABLE [shipping].[ShipmentTrackingEvents]
    (
        [Id]             BIGINT         IDENTITY (1, 1) NOT NULL,
        [ShipmentId]     BIGINT         NOT NULL,
        [Status]         TINYINT        NULL,
        [ProviderStatus] NVARCHAR (100) NULL,
        [Location]       NVARCHAR (150) NULL,
        [Description]    NVARCHAR (300) NULL,
        [EventAt]        DATETIME2 (3)  NOT NULL,
        [Source]         TINYINT        NOT NULL,
        [DedupKey]       VARCHAR (100)  NULL,
        [ReceivedAt]     DATETIME2 (3)  NOT NULL CONSTRAINT [DF_ShipmentTrackingEvents_ReceivedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_ShipmentTrackingEvents] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_ShipmentTrackingEvents_Shipments] FOREIGN KEY ([ShipmentId]) REFERENCES [shipping].[Shipments] ([Id]),
        CONSTRAINT [CK_ShipmentTrackingEvents_Status] CHECK ([Status] IS NULL OR [Status] BETWEEN 1 AND 9),
        CONSTRAINT [CK_ShipmentTrackingEvents_Source] CHECK ([Source] BETWEEN 1 AND 5)
    );
    PRINT N'Created [shipping].[ShipmentTrackingEvents]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ShipmentTrackingEvents_Shipment' AND object_id = OBJECT_ID(N'[shipping].[ShipmentTrackingEvents]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ShipmentTrackingEvents_Shipment]
        ON [shipping].[ShipmentTrackingEvents] ([ShipmentId] ASC, [EventAt] ASC);
    PRINT N'Created index IX_ShipmentTrackingEvents_Shipment';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_ShipmentTrackingEvents_Dedup' AND object_id = OBJECT_ID(N'[shipping].[ShipmentTrackingEvents]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_ShipmentTrackingEvents_Dedup]
        ON [shipping].[ShipmentTrackingEvents] ([ShipmentId] ASC, [DedupKey] ASC)
        WHERE ([DedupKey] IS NOT NULL);
    PRINT N'Created index UX_ShipmentTrackingEvents_Dedup';
END
GO

PRINT N'--- Table types ---';
GO

-- Types/ordering/ReturnItemTvp.sql
-- Lines of a new return request (ordering.usp_Return_Create). ExchangeVariantId is set for exchanges only.
IF TYPE_ID(N'[ordering].[ReturnItemTvp]') IS NULL
BEGIN
    CREATE TYPE [ordering].[ReturnItemTvp] AS TABLE
    (
        [OrderItemId]         BIGINT         NOT NULL,
        [Qty]                 INT            NOT NULL,
        [ExchangeVariantId]   BIGINT         NULL,
        [ExchangeVariantText] NVARCHAR (120) NULL,
        PRIMARY KEY ([OrderItemId])
    );
    PRINT N'Created type [ordering].[ReturnItemTvp]';
END
GO

-- Types/ordering/ReturnImageTvp.sql
-- Photos attached to a new return request (already saved to private storage by the API).
IF TYPE_ID(N'[ordering].[ReturnImageTvp]') IS NULL
BEGIN
    CREATE TYPE [ordering].[ReturnImageTvp] AS TABLE
    (
        [FileKey]     NVARCHAR (400) NOT NULL,
        [ContentType] VARCHAR (50)   NOT NULL,
        [SortOrder]   INT            NOT NULL,
        PRIMARY KEY ([SortOrder])
    );
    PRINT N'Created type [ordering].[ReturnImageTvp]';
END
GO

-- Types/shipping/ShipmentItemTvp.sql
-- Order lines and quantities packed in a new shipment (shipping.usp_Shipment_Create).
IF TYPE_ID(N'[shipping].[ShipmentItemTvp]') IS NULL
BEGIN
    CREATE TYPE [shipping].[ShipmentItemTvp] AS TABLE
    (
        [OrderItemId] BIGINT NOT NULL,
        [Qty]         INT    NOT NULL,
        PRIMARY KEY ([OrderItemId])
    );
    PRINT N'Created type [shipping].[ShipmentItemTvp]';
END
GO

PRINT N'--- Stored procedures ---';
GO

-- Stored Procedures/ordering/usp_Order_RefreshStatus.sql
-- Recalculates an order's summary status from its seller orders. Called by the fulfilment, cancellation and return
-- procedures inside their transaction (not by the API directly).
-- Rules: every seller order cancelled -> Cancelled (8). Otherwise the least advanced seller order that is not
-- cancelled, RTO or delivered; if every active parcel is delivered -> Delivered (7); if every active parcel is RTO -> Rto (11).
-- Cash on delivery: the order becomes Paid once every parcel still in the order has been delivered or cancelled.
CREATE OR ALTER PROCEDURE [ordering].[usp_Order_RefreshStatus]
    @OrderId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Total INT, @Active INT, @Remaining INT, @CodRemaining INT, @Rto INT, @MinStatus TINYINT;

    SELECT @Total = COUNT(*),
           @Active = SUM(CASE WHEN [Status] <> 8 THEN 1 ELSE 0 END),
           @Remaining = SUM(CASE WHEN [Status] NOT IN (7, 8, 11) THEN 1 ELSE 0 END),
           @CodRemaining = (SELECT COUNT(*) FROM [ordering].[SellerOrders] so
                             JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
                             WHERE so.[OrderId] = @OrderId AND o.[PaymentMethod] = 1 AND so.[Status] NOT IN (7, 8)),
           @Rto = SUM(CASE WHEN [Status] = 11 THEN 1 ELSE 0 END),
           @MinStatus = MIN(CASE WHEN [Status] NOT IN (7, 8, 11) THEN [Status] END)
    FROM [ordering].[SellerOrders]
    WHERE [OrderId] = @OrderId;

    DECLARE @New TINYINT = CASE
        WHEN ISNULL(@Total, 0) = 0 OR ISNULL(@Active, 0) = 0 THEN 8
        WHEN ISNULL(@Remaining, 0) = 0 AND @Rto > 0 THEN 11
        WHEN ISNULL(@Remaining, 0) = 0 THEN 7
        ELSE @MinStatus END;

    UPDATE [ordering].[Orders]
    SET [Status] = @New,
        [DeliveredAt] = CASE WHEN @New = 7 AND [DeliveredAt] IS NULL THEN @Now ELSE [DeliveredAt] END,
        [CancelledAt] = CASE WHEN @New = 8 AND [CancelledAt] IS NULL THEN @Now ELSE [CancelledAt] END,
        [PaymentStatus] = CASE WHEN [PaymentMethod] = 1 AND [PaymentStatus] = 1 AND ISNULL(@CodRemaining, 0) = 0 THEN 2 ELSE [PaymentStatus] END,
        [PaidAt] = CASE WHEN [PaymentMethod] = 1 AND [PaymentStatus] = 1 AND ISNULL(@CodRemaining, 0) = 0 THEN @Now ELSE [PaidAt] END,
        [UpdatedAt] = @Now
    WHERE [Id] = @OrderId;
END
GO

-- Stored Procedures/ordering/usp_SellerOrder_SetStatus.sql
-- Moves a seller order (and its active lines) to a new fulfilment status, records the history and refreshes the order.
-- @AllowedFrom lists the statuses the move is allowed from (e.g. '1' for accept, '5,6' for delivered); the API decides
-- the rules per action, this procedure enforces them under a lock. Moving to the status it already has does nothing
-- and returns Changed = 0 (a replayed tracking webhook is harmless).
-- Packing (3) stores the parcel weight and size. ReadyToShip -> Packed (a cancelled shipment) clears ReadyToShipAt.
-- Lines that are cancelled (8) or in a return (9, 10) keep their own status.
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_SetStatus]
    @SellerOrderId BIGINT,
    @AllowedFrom   VARCHAR (40),
    @ToStatus      TINYINT,
    @Note          NVARCHAR (500) = NULL,
    @WeightGrams   INT            = NULL,
    @LengthCm      DECIMAL (6, 1) = NULL,
    @BreadthCm     DECIMAL (6, 1) = NULL,
    @HeightCm      DECIMAL (6, 1) = NULL,
    @ByUserId      BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT, @OrderId BIGINT;

    IF @ToStatus NOT IN (2, 3, 4, 5, 6, 7, 11)
        THROW 57400, N'Ordering.InvalidStatus|Unsupported order status.', 1;

    BEGIN TRAN;

    SELECT @From = [Status], @OrderId = [OrderId]
    FROM [ordering].[SellerOrders] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @SellerOrderId;

    IF @From IS NULL
        THROW 57404, N'Ordering.SellerOrderNotFound|Order not found.', 1;

    IF @From = @ToStatus
    BEGIN
        COMMIT;
        SELECT @SellerOrderId AS [SellerOrderId], @OrderId AS [OrderId], @From AS [FromStatus], @ToStatus AS [ToStatus],
               CAST(0 AS BIT) AS [Changed];
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM STRING_SPLIT(@AllowedFrom, ',') WHERE TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT) = @From)
    BEGIN
        DECLARE @Message NVARCHAR (400) = N'Ordering.InvalidStatus|This order is '
            + CHOOSE(@From, N'placed', N'confirmed', N'packed', N'ready to ship', N'shipped', N'out for delivery', N'delivered',
                     N'cancelled', N'in return', N'returned', N'returned to the seller')
            + N', so this step is not possible now.';
        THROW 57409, @Message, 1;
    END

    IF @ToStatus = 3 AND (@WeightGrams IS NULL OR @WeightGrams <= 0 OR @LengthCm <= 0 OR @BreadthCm <= 0 OR @HeightCm <= 0)
        THROW 57400, N'Ordering.ParcelRequired|Enter the packed parcel weight and size.', 1;

    UPDATE [ordering].[SellerOrders]
    SET [Status] = @ToStatus,
        [AcceptedAt] = CASE WHEN @ToStatus = 2 THEN @Now ELSE [AcceptedAt] END,
        [PackedAt] = CASE WHEN @ToStatus = 3 THEN @Now ELSE [PackedAt] END,
        [ReadyToShipAt] = CASE WHEN @ToStatus = 4 THEN @Now WHEN @ToStatus = 3 THEN NULL ELSE [ReadyToShipAt] END,
        [ShippedAt] = CASE WHEN @ToStatus = 5 AND [ShippedAt] IS NULL THEN @Now ELSE [ShippedAt] END,
        [DeliveredAt] = CASE WHEN @ToStatus = 7 THEN @Now ELSE [DeliveredAt] END,
        [WeightGrams] = ISNULL(@WeightGrams, [WeightGrams]),
        [LengthCm] = ISNULL(@LengthCm, [LengthCm]),
        [BreadthCm] = ISNULL(@BreadthCm, [BreadthCm]),
        [HeightCm] = ISNULL(@HeightCm, [HeightCm]),
        [UpdatedAt] = @Now
    WHERE [Id] = @SellerOrderId;

    UPDATE [ordering].[OrderItems]
    SET [Status] = @ToStatus, [UpdatedAt] = @Now
    WHERE [SellerOrderId] = @SellerOrderId AND [Status] NOT IN (8, 9, 10);

    INSERT INTO [ordering].[OrderStatusHistory] ([OrderId], [SellerOrderId], [FromStatus], [ToStatus], [Note], [ByUserId], [At])
    VALUES (@OrderId, @SellerOrderId, @From, @ToStatus, @Note, @ByUserId, @Now);

    EXEC [ordering].[usp_Order_RefreshStatus] @OrderId = @OrderId;

    COMMIT;

    SELECT @SellerOrderId AS [SellerOrderId], @OrderId AS [OrderId], @From AS [FromStatus], @ToStatus AS [ToStatus],
           CAST(1 AS BIT) AS [Changed];
END
GO

-- Stored Procedures/ordering/usp_SellerOrder_Get.sql
-- One seller order with what fulfilment needs, by sub-order number or id. @SellerId restricts it to that seller.
-- Results: 1 seller order + order header (CodFeeShare = the COD fee collected with this parcel: the first seller order
-- that is not cancelled carries it), 2 lines, 3 delivery address, 4 invoice (if issued).
-- Reads sellers.Sellers for the store name (display).
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_Get]
    @SubOrderNumber VARCHAR (20) = NULL,
    @SellerOrderId  BIGINT       = NULL,
    @SellerId       BIGINT       = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id BIGINT =
        (SELECT so.[Id] FROM [ordering].[SellerOrders] so
         WHERE (@SellerOrderId IS NULL OR so.[Id] = @SellerOrderId)
           AND (@SubOrderNumber IS NULL OR so.[SubOrderNumber] = @SubOrderNumber)
           AND (@SellerOrderId IS NOT NULL OR @SubOrderNumber IS NOT NULL)
           AND (@SellerId IS NULL OR so.[SellerId] = @SellerId));

    SELECT so.[Id], so.[OrderId], so.[SellerId], s.[StoreName] AS [SellerName], s.[Slug] AS [SellerSlug], so.[SubOrderNumber],
           so.[Status], so.[ItemCount], so.[ItemsTotal], so.[DiscountTotal], so.[PlatformDiscount], so.[SellerDiscount],
           so.[ShippingFee], so.[TaxTotal], so.[Total], so.[WeightGrams], so.[LengthCm], so.[BreadthCm], so.[HeightCm],
           so.[AcceptedAt], so.[PackedAt], so.[ReadyToShipAt], so.[ShippedAt], so.[DeliveredAt], so.[CancelledAt], so.[CreatedAt],
           o.[OrderNumber], o.[UserId], o.[Status] AS [OrderStatus], o.[PaymentMethod], o.[PaymentStatus], o.[GrandTotal] AS [OrderGrandTotal],
           o.[BuyerName], o.[BuyerMobile], o.[BuyerEmail], o.[PlacedAt],
           CASE WHEN o.[PaymentMethod] = 1
                     AND so.[Id] = (SELECT MIN(x.[Id]) FROM [ordering].[SellerOrders] x WHERE x.[OrderId] = o.[Id] AND x.[Status] <> 8)
                THEN o.[CodFee] ELSE 0 END AS [CodFeeShare]
    FROM [ordering].[SellerOrders] so
    JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
    JOIN [sellers].[Sellers] s ON s.[Id] = so.[SellerId]
    WHERE so.[Id] = @Id;

    SELECT oi.[Id], oi.[SellerOrderId], oi.[VariantId], oi.[ProductId], oi.[ProductName], oi.[ProductSlug], oi.[VariantText], oi.[Sku],
           oi.[ImageUrl], oi.[HsnCode], oi.[GstRate], oi.[Mrp], oi.[UnitPrice], oi.[Qty], oi.[Discount], oi.[TaxAmount], oi.[LineTotal],
           oi.[ReturnPolicyDays], oi.[Status], oi.[ReturnedQty], oi.[CancelledAt]
    FROM [ordering].[OrderItems] oi
    WHERE oi.[SellerOrderId] = @Id
    ORDER BY oi.[Id];

    SELECT a.[Type], a.[ContactName], a.[ContactMobile], a.[Line1], a.[Line2], a.[Landmark], a.[City], a.[StateName], a.[StateCode],
           a.[Pincode], a.[CountryCode]
    FROM [ordering].[OrderAddresses] a
    JOIN [ordering].[SellerOrders] so ON so.[OrderId] = a.[OrderId]
    WHERE so.[Id] = @Id AND a.[Type] = 1;

    SELECT i.[Id], i.[InvoiceNumber], i.[IssuedAt], i.[Total], i.[FileKey]
    FROM [ordering].[Invoices] i
    WHERE i.[SellerOrderId] = @Id;
END
GO

-- Stored Procedures/ordering/usp_SellerOrder_List.sql
-- A seller's orders (their part of each order), newest first. @Search matches the order or sub-order number.
-- @Statuses: comma-separated statuses for the seller panel tabs (e.g. '3,4' to ship); @Status still filters one status.
-- Only the buyer's city and PIN code are returned in the list (the full address is on the order page).
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_List]
    @SellerId   BIGINT,
    @Status     TINYINT        = NULL,
    @Statuses   VARCHAR (40)   = NULL,
    @Search     NVARCHAR (100) = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 20,
    @SortBy     VARCHAR (20)   = NULL,
    @SortDir    VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;
    DECLARE @StatusList TABLE ([Status] TINYINT PRIMARY KEY);
    INSERT INTO @StatusList ([Status])
    SELECT DISTINCT TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT)
    FROM STRING_SPLIT(NULLIF(LTRIM(RTRIM(@Statuses)), ''), ',')
    WHERE TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT) IS NOT NULL;
    DECLARE @AnyStatus BIT = CASE WHEN EXISTS (SELECT 1 FROM @StatusList) THEN 0 ELSE 1 END;

    SELECT so.[Id] AS [SellerOrderId], so.[SubOrderNumber], o.[OrderNumber], so.[Status], so.[ItemCount], so.[ItemsTotal],
           so.[DiscountTotal], so.[ShippingFee], so.[Total], o.[PaymentMethod], o.[PaymentStatus], o.[PlacedAt],
           a.[City] AS [ShipCity], a.[Pincode] AS [ShipPincode], fi.[ProductName] AS [FirstItemName], fi.[ImageUrl] AS [FirstItemImageUrl],
           (SELECT COUNT(*) FROM [ordering].[OrderItems] oi WHERE oi.[SellerOrderId] = so.[Id]) AS [LineCount],
           so.[AcceptedAt], so.[ShippedAt], so.[DeliveredAt], so.[CancelledAt],
           (SELECT COUNT(*) FROM [ordering].[ReturnRequests] rr WHERE rr.[SellerOrderId] = so.[Id] AND rr.[Status] IN (1, 2, 4, 5, 6, 9)) AS [OpenReturns]
    FROM [ordering].[SellerOrders] so
    JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
    LEFT JOIN [ordering].[OrderAddresses] a ON a.[OrderId] = o.[Id] AND a.[Type] = 1
    OUTER APPLY (SELECT TOP (1) oi.[ProductName], oi.[ImageUrl] FROM [ordering].[OrderItems] oi WHERE oi.[SellerOrderId] = so.[Id] ORDER BY oi.[Id]) fi
    WHERE so.[SellerId] = @SellerId
      AND (@Status IS NULL OR so.[Status] = @Status)
      AND (@AnyStatus = 1 OR so.[Status] IN (SELECT [Status] FROM @StatusList))
      AND (@Pattern IS NULL OR so.[SubOrderNumber] LIKE @Pattern OR o.[OrderNumber] LIKE @Pattern)
    ORDER BY
        CASE WHEN @SortBy = 'total' AND @Desc = 0 THEN so.[Total] END ASC,
        CASE WHEN @SortBy = 'total' AND @Desc = 1 THEN so.[Total] END DESC,
        CASE WHEN ISNULL(@SortBy, 'placedAt') <> 'total' AND @Desc = 0 THEN so.[CreatedAt] END ASC,
        CASE WHEN ISNULL(@SortBy, 'placedAt') <> 'total' AND @Desc = 1 THEN so.[CreatedAt] END DESC,
        so.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [ordering].[SellerOrders] so
    JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
    WHERE so.[SellerId] = @SellerId
      AND (@Status IS NULL OR so.[Status] = @Status)
      AND (@AnyStatus = 1 OR so.[Status] IN (SELECT [Status] FROM @StatusList))
      AND (@Pattern IS NULL OR so.[SubOrderNumber] LIKE @Pattern OR o.[OrderNumber] LIKE @Pattern);
END
GO

-- Stored Procedures/ordering/usp_SellerOrder_ListAwaitingAcceptance.sql
-- Seller orders still waiting for the seller to accept them that were placed before @PlacedBefore (UTC). Used by the
-- seller SLA job, which cancels them and refunds the buyer.
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_ListAwaitingAcceptance]
    @PlacedBefore DATETIME2 (3),
    @Top          INT = 50
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@Top) so.[Id] AS [SellerOrderId], so.[OrderId], so.[SubOrderNumber], so.[SellerId], so.[CreatedAt]
    FROM [ordering].[SellerOrders] so
    WHERE so.[Status] = 1 AND so.[CreatedAt] < @PlacedBefore
    ORDER BY so.[CreatedAt];
END
GO

-- Stored Procedures/ordering/usp_Order_Get.sql
-- One order by its number. Buyer: @UserId (another buyer's order is not returned). Seller: @SellerId (only orders
-- containing that seller's items, and only that seller's part). Admin: both NULL.
-- Results: 1 order, 2 addresses, 3 seller orders, 4 items, 5 status history, 6 invoices, 7 credit notes, 8 returns,
-- 9 cancellations. (Shipments and refunds are read from the shipping and payments schemas by the API.)
-- Reads sellers.Sellers for the store names (display).
CREATE OR ALTER PROCEDURE [ordering].[usp_Order_Get]
    @OrderNumber VARCHAR (16),
    @UserId      BIGINT = NULL,
    @SellerId    BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @OrderId BIGINT =
        (SELECT o.[Id] FROM [ordering].[Orders] o
         WHERE o.[OrderNumber] = @OrderNumber
           AND (@UserId IS NULL OR o.[UserId] = @UserId)
           AND (@SellerId IS NULL OR EXISTS (SELECT 1 FROM [ordering].[SellerOrders] so WHERE so.[OrderId] = o.[Id] AND so.[SellerId] = @SellerId)));

    SELECT o.[Id], o.[OrderNumber], o.[CheckoutSessionId], o.[UserId], o.[Status], o.[PaymentMethod], o.[PaymentStatus], o.[ItemCount],
           o.[ItemsTotal], o.[DiscountTotal], o.[ShippingTotal], o.[TaxTotal], o.[CodFee], o.[GrandTotal], o.[CurrencyCode],
           o.[CouponCode], o.[BuyerName], o.[BuyerMobile], o.[BuyerEmail], o.[PlacedAt], o.[PaidAt],
           o.[RefundedTotal], o.[DeliveredAt], o.[CancelledAt]
    FROM [ordering].[Orders] o
    WHERE o.[Id] = @OrderId;

    SELECT [Type], [ContactName], [ContactMobile], [Line1], [Line2], [Landmark], [City], [StateName], [StateCode], [Pincode], [CountryCode]
    FROM [ordering].[OrderAddresses]
    WHERE [OrderId] = @OrderId
    ORDER BY [Type];

    SELECT so.[Id], so.[SellerId], s.[StoreName] AS [SellerName], s.[Slug] AS [SellerSlug], so.[SubOrderNumber], so.[Status],
           so.[ItemCount], so.[ItemsTotal], so.[DiscountTotal], so.[PlatformDiscount], so.[SellerDiscount], so.[ShippingFee],
           so.[TaxTotal], so.[Total], so.[WeightGrams], so.[LengthCm], so.[BreadthCm], so.[HeightCm], so.[AcceptedAt], so.[PackedAt],
           so.[ReadyToShipAt], so.[ShippedAt], so.[DeliveredAt], so.[CancelledAt], so.[CreatedAt]
    FROM [ordering].[SellerOrders] so
    JOIN [sellers].[Sellers] s ON s.[Id] = so.[SellerId]
    WHERE so.[OrderId] = @OrderId AND (@SellerId IS NULL OR so.[SellerId] = @SellerId)
    ORDER BY so.[Id];

    SELECT oi.[Id], oi.[SellerOrderId], oi.[VariantId], oi.[ProductId], oi.[ProductName], oi.[ProductSlug], oi.[VariantText], oi.[Sku],
           oi.[ImageUrl], oi.[HsnCode], oi.[GstRate], oi.[Mrp], oi.[UnitPrice], oi.[Qty], oi.[Discount], oi.[TaxAmount], oi.[LineTotal],
           oi.[ReturnPolicyDays], oi.[Status], oi.[ReturnedQty], oi.[CancelledAt]
    FROM [ordering].[OrderItems] oi
    JOIN [ordering].[SellerOrders] so ON so.[Id] = oi.[SellerOrderId]
    WHERE oi.[OrderId] = @OrderId AND (@SellerId IS NULL OR so.[SellerId] = @SellerId)
    ORDER BY oi.[Id];

    SELECT h.[SellerOrderId], h.[OrderItemId], h.[FromStatus], h.[ToStatus], h.[Note], h.[At]
    FROM [ordering].[OrderStatusHistory] h
    LEFT JOIN [ordering].[SellerOrders] so ON so.[Id] = h.[SellerOrderId]
    WHERE h.[OrderId] = @OrderId AND (@SellerId IS NULL OR h.[SellerOrderId] IS NULL OR so.[SellerId] = @SellerId)
    ORDER BY h.[At], h.[Id];

    SELECT i.[Id], i.[SellerOrderId], i.[InvoiceNumber] AS [Number], i.[IssuedAt], i.[Total]
    FROM [ordering].[Invoices] i
    WHERE i.[OrderId] = @OrderId AND (@SellerId IS NULL OR i.[SellerId] = @SellerId)
    ORDER BY i.[Id];

    SELECT c.[Id], c.[SellerOrderId], c.[CreditNoteNumber] AS [Number], c.[IssuedAt], c.[Total], c.[RefType]
    FROM [ordering].[CreditNotes] c
    WHERE c.[OrderId] = @OrderId AND (@SellerId IS NULL OR c.[SellerId] = @SellerId)
    ORDER BY c.[Id];

    SELECT rr.[Id], rr.[ReturnNumber], rr.[SellerOrderId], rr.[Type], rr.[Status], rr.[RefundMethod], rr.[RefundAmount], rr.[RequestedAt]
    FROM [ordering].[ReturnRequests] rr
    WHERE rr.[OrderId] = @OrderId AND (@SellerId IS NULL OR rr.[SellerId] = @SellerId)
    ORDER BY rr.[Id];

    SELECT c.[OrderItemId], c.[SellerOrderId], c.[RequestedBy], c.[ReasonCode], c.[Reason], c.[Amount], c.[At]
    FROM [ordering].[Cancellations] c
    JOIN [ordering].[SellerOrders] so ON so.[Id] = c.[SellerOrderId]
    WHERE c.[OrderId] = @OrderId AND (@SellerId IS NULL OR so.[SellerId] = @SellerId)
    ORDER BY c.[Id];
END
GO

-- Stored Procedures/ordering/usp_Order_Cancel.sql
-- Cancels order lines (in full) in one transaction: Cancellations rows, line status 8, and every seller order left
-- without an active line becomes Cancelled. History is recorded and the order status refreshed.
-- Which lines: @OrderItemIds when given; otherwise every active line of @SellerOrderId; otherwise of the whole order.
-- @UserId (buyer) restricts the call to the buyer's own order. @AllowedStatuses lists the seller order statuses in
-- which lines may still be cancelled (buyer: before packing is finished; seller/admin: until shipped).
-- RefundableAmount: for orders already paid online, the cancelled line totals plus the delivery fee of every seller
-- order that is now fully cancelled. 0 for cash on delivery (nothing has been collected yet).
-- Results: 1 summary, 2 cancelled lines (restock them), 3 seller orders that became cancelled.
CREATE OR ALTER PROCEDURE [ordering].[usp_Order_Cancel]
    @OrderId         BIGINT,
    @SellerOrderId   BIGINT                     = NULL,
    @OrderItemIds    [catalog].[IdListTvp] READONLY,
    @UserId          BIGINT                     = NULL,
    @AllowedStatuses VARCHAR (40),
    @RequestId       UNIQUEIDENTIFIER,
    @RequestedBy     TINYINT,
    @ReasonCode      VARCHAR (30),
    @Reason          NVARCHAR (500)             = NULL,
    @ByUserId        BIGINT                     = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Owner BIGINT, @PaymentStatus TINYINT, @PaymentMethod TINYINT, @OrderNumber VARCHAR (16);

    BEGIN TRAN;

    SELECT @Owner = [UserId], @PaymentStatus = [PaymentStatus], @PaymentMethod = [PaymentMethod], @OrderNumber = [OrderNumber]
    FROM [ordering].[Orders] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @OrderId;

    IF @Owner IS NULL OR (@UserId IS NOT NULL AND @Owner <> @UserId)
        THROW 57404, N'Ordering.OrderNotFound|Order not found.', 1;

    DECLARE @Targets TABLE
    (
        [OrderItemId]   BIGINT PRIMARY KEY,
        [SellerOrderId] BIGINT,
        [VariantId]     BIGINT,
        [Qty]           INT,
        [LineTotal]     DECIMAL (12, 2),
        [ItemStatus]    TINYINT,
        [ProductName]   NVARCHAR (200),
        [SoStatus]      TINYINT
    );

    INSERT INTO @Targets ([OrderItemId], [SellerOrderId], [VariantId], [Qty], [LineTotal], [ItemStatus], [ProductName], [SoStatus])
    SELECT oi.[Id], oi.[SellerOrderId], oi.[VariantId], oi.[Qty], oi.[LineTotal], oi.[Status], oi.[ProductName], so.[Status]
    FROM [ordering].[OrderItems] oi WITH (UPDLOCK)
    JOIN [ordering].[SellerOrders] so WITH (UPDLOCK) ON so.[Id] = oi.[SellerOrderId]
    WHERE oi.[OrderId] = @OrderId
      AND oi.[Status] NOT IN (8, 9, 10)
      AND (@SellerOrderId IS NULL OR oi.[SellerOrderId] = @SellerOrderId)
      AND (NOT EXISTS (SELECT 1 FROM @OrderItemIds) OR oi.[Id] IN (SELECT [Id] FROM @OrderItemIds));

    IF EXISTS (SELECT 1 FROM @OrderItemIds i WHERE NOT EXISTS (SELECT 1 FROM @Targets t WHERE t.[OrderItemId] = i.[Id]))
        THROW 57409, N'Ordering.ItemNotCancellable|One of the items cannot be cancelled (it is already cancelled or not in this order).', 1;

    IF NOT EXISTS (SELECT 1 FROM @Targets)
        THROW 57409, N'Ordering.NothingToCancel|There is nothing left to cancel in this order.', 1;

    IF EXISTS (SELECT 1 FROM @Targets t
               WHERE NOT EXISTS (SELECT 1 FROM STRING_SPLIT(@AllowedStatuses, ',') s
                                 WHERE TRY_CAST(LTRIM(RTRIM(s.[value])) AS TINYINT) = t.[SoStatus]))
        THROW 57409, N'Ordering.TooLateToCancel|This item has already been packed or shipped and can no longer be cancelled. You can return it after delivery.', 1;

    INSERT INTO [ordering].[Cancellations]
        ([RequestId], [OrderId], [SellerOrderId], [OrderItemId], [Qty], [Amount], [RequestedBy], [ReasonCode], [Reason], [ByUserId], [At])
    SELECT @RequestId, @OrderId, t.[SellerOrderId], t.[OrderItemId], t.[Qty], t.[LineTotal], @RequestedBy, @ReasonCode, @Reason, @ByUserId, @Now
    FROM @Targets t;

    UPDATE oi
    SET [Status] = 8, [CancelledAt] = @Now, [UpdatedAt] = @Now
    FROM [ordering].[OrderItems] oi
    JOIN @Targets t ON t.[OrderItemId] = oi.[Id];

    DECLARE @Closed TABLE ([SellerOrderId] BIGINT PRIMARY KEY, [FromStatus] TINYINT, [ShippingFee] DECIMAL (12, 2));

    UPDATE so
    SET [Status] = 8, [CancelledAt] = @Now, [UpdatedAt] = @Now
    OUTPUT inserted.[Id], deleted.[Status], inserted.[ShippingFee] INTO @Closed ([SellerOrderId], [FromStatus], [ShippingFee])
    FROM [ordering].[SellerOrders] so
    WHERE so.[Id] IN (SELECT [SellerOrderId] FROM @Targets)
      AND so.[Status] <> 8
      AND NOT EXISTS (SELECT 1 FROM [ordering].[OrderItems] oi WHERE oi.[SellerOrderId] = so.[Id] AND oi.[Status] <> 8);

    DECLARE @By NVARCHAR (40) = CHOOSE(@RequestedBy, N'the buyer', N'the seller', N'VIENTO', N'VIENTO (not accepted in time)');
    DECLARE @Why NVARCHAR (520) = CASE WHEN NULLIF(LTRIM(RTRIM(@Reason)), N'') IS NULL THEN N'' ELSE N': ' + @Reason END;

    INSERT INTO [ordering].[OrderStatusHistory] ([OrderId], [SellerOrderId], [FromStatus], [ToStatus], [Note], [ByUserId], [At])
    SELECT @OrderId, c.[SellerOrderId], c.[FromStatus], 8, LEFT(N'Cancelled by ' + @By + @Why, 500), @ByUserId, @Now
    FROM @Closed c;

    INSERT INTO [ordering].[OrderStatusHistory] ([OrderId], [SellerOrderId], [OrderItemId], [FromStatus], [ToStatus], [Note], [ByUserId], [At])
    SELECT @OrderId, t.[SellerOrderId], t.[OrderItemId], t.[ItemStatus], 8, LEFT(N'Item cancelled by ' + @By + N': ' + t.[ProductName] + @Why, 500), @ByUserId, @Now
    FROM @Targets t
    WHERE t.[SellerOrderId] NOT IN (SELECT [SellerOrderId] FROM @Closed);

    EXEC [ordering].[usp_Order_RefreshStatus] @OrderId = @OrderId;

    COMMIT;

    SELECT @RequestId AS [RequestId], @OrderId AS [OrderId], @OrderNumber AS [OrderNumber], @Owner AS [UserId],
           @PaymentMethod AS [PaymentMethod], @PaymentStatus AS [PaymentStatus], o.[Status] AS [OrderStatus],
           CASE WHEN @PaymentStatus IN (2, 4)
                THEN (SELECT SUM([LineTotal]) FROM @Targets) + ISNULL((SELECT SUM([ShippingFee]) FROM @Closed), 0)
                ELSE 0 END AS [RefundableAmount]
    FROM [ordering].[Orders] o
    WHERE o.[Id] = @OrderId;

    SELECT t.[OrderItemId], t.[SellerOrderId], t.[VariantId], t.[Qty], t.[LineTotal], t.[ProductName]
    FROM @Targets t
    ORDER BY t.[OrderItemId];

    SELECT c.[SellerOrderId], so.[SellerId], so.[SubOrderNumber], c.[FromStatus], c.[ShippingFee]
    FROM @Closed c
    JOIN [ordering].[SellerOrders] so ON so.[Id] = c.[SellerOrderId]
    ORDER BY c.[SellerOrderId];
END
GO

-- Stored Procedures/ordering/usp_Order_AddRefund.sql
-- Records a completed refund on the order: RefundedTotal goes up and PaymentStatus becomes Refunded (3) once the
-- whole amount paid is back with the buyer, otherwise PartiallyRefunded (4). Called when a refund completes.
CREATE OR ALTER PROCEDURE [ordering].[usp_Order_AddRefund]
    @OrderId BIGINT,
    @Amount  DECIMAL (12, 2)
AS
BEGIN
    SET NOCOUNT ON;

    IF @Amount <= 0
        THROW 57400, N'Ordering.InvalidRefund|The refund amount must be positive.', 1;

    UPDATE [ordering].[Orders]
    SET [RefundedTotal] = [RefundedTotal] + @Amount,
        [PaymentStatus] = CASE WHEN [RefundedTotal] + @Amount >= [GrandTotal] THEN 3 ELSE 4 END,
        [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Id] = @OrderId AND [PaymentStatus] IN (2, 3, 4);

    IF @@ROWCOUNT = 0
        THROW 57409, N'Ordering.NotPaid|This order has not been paid, so nothing can be refunded.', 1;
END
GO

-- Stored Procedures/ordering/usp_Return_Create.sql
-- A buyer's return or exchange request for delivered lines of one seller order, in one transaction.
-- Checks: the buyer owns the order, the seller order is delivered, each line allows returns, the return window
-- (DeliveredAt + the line's ReturnPolicyDays) is still open and the quantity has not been returned already.
-- Refund per line = its line total for the returned quantity (proportional; the last unit gets the remainder, so the
-- refunds of one line never add up to more than it cost). Exchanges refund nothing.
-- The lines move to ReturnRequested (9) and ReturnedQty goes up. The pickup address is the order's delivery address.
-- Result: ReturnId, ReturnNumber, RefundAmount.
CREATE OR ALTER PROCEDURE [ordering].[usp_Return_Create]
    @SellerOrderId BIGINT,
    @UserId        BIGINT,
    @Type          TINYINT,
    @ReasonCode    VARCHAR (30),
    @Comment       NVARCHAR (1000)             = NULL,
    @RefundMethod  TINYINT                     = NULL,
    @BankHolderName       NVARCHAR (150)       = NULL,
    @BankAccountEncrypted VARCHAR (1000)       = NULL,
    @BankAccountLast4     CHAR (4)             = NULL,
    @BankIfsc             CHAR (11)            = NULL,
    @Items         [ordering].[ReturnItemTvp] READONLY,
    @Images        [ordering].[ReturnImageTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @OrderId BIGINT, @SellerId BIGINT, @Status TINYINT, @DeliveredAt DATETIME2 (3), @Sub VARCHAR (20), @Owner BIGINT;

    IF @Type NOT IN (1, 2) OR (@Type = 1 AND ISNULL(@RefundMethod, 0) NOT IN (1, 2))
        THROW 57400, N'Ordering.InvalidReturn|Choose return or exchange, and how you want the refund.', 1;
    IF NOT EXISTS (SELECT 1 FROM @Items)
        THROW 57400, N'Ordering.InvalidReturn|Choose at least one item to return.', 1;
    IF @Type = 1 AND @RefundMethod = 2 AND (@BankAccountEncrypted IS NULL OR @BankIfsc IS NULL OR @BankHolderName IS NULL)
        THROW 57400, N'Ordering.BankDetailsRequired|Enter the bank account for the refund.', 1;
    IF @Type = 2 AND EXISTS (SELECT 1 FROM @Items WHERE [ExchangeVariantId] IS NULL)
        THROW 57400, N'Ordering.InvalidReturn|Choose the replacement for each item.', 1;

    BEGIN TRAN;

    SELECT @OrderId = so.[OrderId], @SellerId = so.[SellerId], @Status = so.[Status], @DeliveredAt = so.[DeliveredAt],
           @Sub = so.[SubOrderNumber], @Owner = o.[UserId]
    FROM [ordering].[SellerOrders] so WITH (UPDLOCK, HOLDLOCK)
    JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
    WHERE so.[Id] = @SellerOrderId;

    IF @Owner IS NULL OR @Owner <> @UserId
        THROW 57404, N'Ordering.OrderNotFound|Order not found.', 1;
    IF @Status <> 7 OR @DeliveredAt IS NULL
        THROW 57409, N'Ordering.NotDelivered|Items can be returned only after they are delivered.', 1;

    DECLARE @Lines TABLE
    (
        [OrderItemId]         BIGINT PRIMARY KEY,
        [Qty]                 INT,
        [LineQty]             INT,
        [ReturnedQty]         INT,
        [LineTotal]           DECIMAL (12, 2),
        [Allocated]           DECIMAL (12, 2),
        [ReturnPolicyDays]    TINYINT,
        [ItemStatus]          TINYINT,
        [ExchangeVariantId]   BIGINT,
        [ExchangeVariantText] NVARCHAR (120)
    );

    INSERT INTO @Lines
    SELECT i.[OrderItemId], i.[Qty], oi.[Qty], oi.[ReturnedQty], oi.[LineTotal],
           ISNULL((SELECT SUM(ri.[RefundAmount]) FROM [ordering].[ReturnItems] ri
                   JOIN [ordering].[ReturnRequests] rr ON rr.[Id] = ri.[ReturnRequestId]
                   WHERE ri.[OrderItemId] = oi.[Id] AND rr.[Status] NOT IN (3, 8)), 0),
           oi.[ReturnPolicyDays], oi.[Status], i.[ExchangeVariantId], i.[ExchangeVariantText]
    FROM @Items i
    JOIN [ordering].[OrderItems] oi WITH (UPDLOCK) ON oi.[Id] = i.[OrderItemId] AND oi.[SellerOrderId] = @SellerOrderId;

    IF (SELECT COUNT(*) FROM @Lines) <> (SELECT COUNT(*) FROM @Items)
       OR EXISTS (SELECT 1 FROM @Lines WHERE [ItemStatus] = 8 OR [Qty] <= 0 OR [Qty] > [LineQty] - [ReturnedQty])
        THROW 57409, N'Ordering.ItemNotReturnable|One of the items cannot be returned (already returned, cancelled, or not in this order).', 1;
    IF EXISTS (SELECT 1 FROM @Lines WHERE [ReturnPolicyDays] = 0)
        THROW 57409, N'Ordering.NoReturns|One of the items is not returnable.', 1;
    IF EXISTS (SELECT 1 FROM @Lines WHERE DATEADD(DAY, [ReturnPolicyDays], @DeliveredAt) < @Now)
        THROW 57409, N'Ordering.ReturnWindowClosed|The return window for one of the items has closed.', 1;

    DECLARE @N INT = (SELECT COUNT(*) FROM [ordering].[ReturnRequests] WHERE [SellerOrderId] = @SellerOrderId) + 1;
    DECLARE @ReturnNumber VARCHAR (24) = 'R' + @Sub + '-' + CAST(@N AS VARCHAR (5));

    INSERT INTO [ordering].[ReturnRequests]
        ([ReturnNumber], [OrderId], [SellerOrderId], [SellerId], [UserId], [Type], [ReasonCode], [Comment], [Status], [RefundMethod],
         [RefundAmount], [BankHolderName], [BankAccountEncrypted], [BankAccountLast4], [BankIfsc], [ContactName], [ContactMobile], [Line1], [Line2], [Landmark], [City], [StateName], [StateCode], [Pincode], [RequestedAt])
    SELECT @ReturnNumber, @OrderId, @SellerOrderId, @SellerId, @UserId, @Type, @ReasonCode, NULLIF(LTRIM(RTRIM(@Comment)), N''), 1,
           CASE WHEN @Type = 1 THEN @RefundMethod END, 0,
           CASE WHEN @RefundMethod = 2 THEN @BankHolderName END, CASE WHEN @RefundMethod = 2 THEN @BankAccountEncrypted END,
           CASE WHEN @RefundMethod = 2 THEN @BankAccountLast4 END, CASE WHEN @RefundMethod = 2 THEN @BankIfsc END, a.[ContactName], a.[ContactMobile], a.[Line1], a.[Line2], a.[Landmark], a.[City],
           a.[StateName], a.[StateCode], a.[Pincode], @Now
    FROM [ordering].[OrderAddresses] a
    WHERE a.[OrderId] = @OrderId AND a.[Type] = 1;

    DECLARE @ReturnId BIGINT = SCOPE_IDENTITY();

    INSERT INTO [ordering].[ReturnItems] ([ReturnRequestId], [OrderItemId], [Qty], [RefundAmount], [ExchangeVariantId], [ExchangeVariantText])
    SELECT @ReturnId, l.[OrderItemId], l.[Qty],
           CASE WHEN @Type = 2 THEN 0
                WHEN l.[ReturnedQty] + l.[Qty] = l.[LineQty] THEN l.[LineTotal] - l.[Allocated]
                ELSE ROUND(l.[LineTotal] * l.[Qty] / l.[LineQty], 2) END,
           CASE WHEN @Type = 2 THEN l.[ExchangeVariantId] END,
           CASE WHEN @Type = 2 THEN l.[ExchangeVariantText] END
    FROM @Lines l;

    UPDATE [ordering].[ReturnRequests]
    SET [RefundAmount] = (SELECT SUM([RefundAmount]) FROM [ordering].[ReturnItems] WHERE [ReturnRequestId] = @ReturnId)
    WHERE [Id] = @ReturnId;

    INSERT INTO [ordering].[ReturnImages] ([ReturnRequestId], [FileKey], [ContentType], [SortOrder])
    SELECT @ReturnId, [FileKey], [ContentType], [SortOrder] FROM @Images;

    UPDATE oi
    SET [ReturnedQty] = oi.[ReturnedQty] + l.[Qty], [Status] = 9, [UpdatedAt] = @Now
    FROM [ordering].[OrderItems] oi
    JOIN @Lines l ON l.[OrderItemId] = oi.[Id];

    INSERT INTO [ordering].[OrderStatusHistory] ([OrderId], [SellerOrderId], [FromStatus], [ToStatus], [Note], [ByUserId], [At])
    VALUES (@OrderId, @SellerOrderId, 7, 9, CASE WHEN @Type = 1 THEN N'Return requested: ' ELSE N'Exchange requested: ' END + @ReturnNumber, @UserId, @Now);

    COMMIT;

    SELECT rr.[Id] AS [ReturnId], rr.[ReturnNumber], rr.[RefundAmount]
    FROM [ordering].[ReturnRequests] rr
    WHERE rr.[Id] = @ReturnId;
END
GO

-- Stored Procedures/ordering/usp_Return_SetStatus.sql
-- Moves a return request to a new status (seller/admin decisions, pickup and receipt, buyer cancellation).
-- @AllowedFrom lists the statuses the move is allowed from; the API decides the rules per action. @UserId (buyer) or
-- @SellerId restricts the call to that owner. Moving to the status it already has does nothing (Changed = 0).
-- Rejected (3) or Cancelled (8) gives the quantity back to the lines. Afterwards each line of the return is set to
-- ReturnRequested (9) while any open return holds it, Returned (10) once its whole quantity has been refunded, or
-- back to Delivered (7).
CREATE OR ALTER PROCEDURE [ordering].[usp_Return_SetStatus]
    @ReturnId    BIGINT,
    @AllowedFrom VARCHAR (40),
    @ToStatus    TINYINT,
    @Note        NVARCHAR (500) = NULL,
    @UserId      BIGINT         = NULL,
    @SellerId    BIGINT         = NULL,
    @ByUserId    BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT, @OrderId BIGINT, @SellerOrderId BIGINT, @Number VARCHAR (24);

    IF @ToStatus NOT BETWEEN 2 AND 10
        THROW 57400, N'Ordering.InvalidReturnStatus|Unsupported return status.', 1;

    BEGIN TRAN;

    SELECT @From = [Status], @OrderId = [OrderId], @SellerOrderId = [SellerOrderId], @Number = [ReturnNumber]
    FROM [ordering].[ReturnRequests] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ReturnId
      AND (@UserId IS NULL OR [UserId] = @UserId)
      AND (@SellerId IS NULL OR [SellerId] = @SellerId);

    IF @From IS NULL
        THROW 57404, N'Ordering.ReturnNotFound|Return request not found.', 1;

    IF @From = @ToStatus
    BEGIN
        COMMIT;
        SELECT @ReturnId AS [ReturnId], @From AS [FromStatus], @ToStatus AS [ToStatus], CAST(0 AS BIT) AS [Changed];
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM STRING_SPLIT(@AllowedFrom, ',') WHERE TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT) = @From)
    BEGIN
        DECLARE @Message NVARCHAR (400) = N'Ordering.InvalidReturnStatus|This return is '
            + CHOOSE(@From, N'waiting for approval', N'approved', N'rejected', N'waiting for pickup', N'picked up', N'received',
                     N'refunded', N'cancelled', N'replacement shipped', N'completed')
            + N', so this step is not possible now.';
        THROW 57409, @Message, 1;
    END

    UPDATE [ordering].[ReturnRequests]
    SET [Status] = @ToStatus,
        [SellerNote] = CASE WHEN NULLIF(LTRIM(RTRIM(@Note)), N'') IS NOT NULL AND @ToStatus IN (2, 3, 6) THEN @Note ELSE [SellerNote] END,
        [ApprovedAt] = CASE WHEN @ToStatus = 2 THEN @Now ELSE [ApprovedAt] END,
        [PickedUpAt] = CASE WHEN @ToStatus = 5 THEN @Now ELSE [PickedUpAt] END,
        [ReceivedAt] = CASE WHEN @ToStatus = 6 THEN @Now ELSE [ReceivedAt] END,
        [ClosedAt] = CASE WHEN @ToStatus IN (3, 7, 8, 10) THEN @Now ELSE [ClosedAt] END,
        [UpdatedAt] = @Now,
        [UpdatedBy] = @ByUserId
    WHERE [Id] = @ReturnId;

    IF @ToStatus IN (3, 8)
        UPDATE oi
        SET [ReturnedQty] = CASE WHEN oi.[ReturnedQty] >= ri.[Qty] THEN oi.[ReturnedQty] - ri.[Qty] ELSE 0 END
        FROM [ordering].[OrderItems] oi
        JOIN [ordering].[ReturnItems] ri ON ri.[OrderItemId] = oi.[Id]
        WHERE ri.[ReturnRequestId] = @ReturnId;

    UPDATE oi
    SET [Status] = CASE
            WHEN EXISTS (SELECT 1 FROM [ordering].[ReturnItems] ri2
                         JOIN [ordering].[ReturnRequests] rr2 ON rr2.[Id] = ri2.[ReturnRequestId]
                         WHERE ri2.[OrderItemId] = oi.[Id] AND rr2.[Type] = 2 AND rr2.[Status] IN (1, 2, 4, 5, 6, 9)) THEN 9
            WHEN EXISTS (SELECT 1 FROM [ordering].[ReturnItems] ri2
                         JOIN [ordering].[ReturnRequests] rr2 ON rr2.[Id] = ri2.[ReturnRequestId]
                         WHERE ri2.[OrderItemId] = oi.[Id] AND rr2.[Type] = 1 AND rr2.[Status] IN (1, 2, 4, 5, 6)) THEN 9
            WHEN ISNULL((SELECT SUM(ri3.[Qty]) FROM [ordering].[ReturnItems] ri3
                         JOIN [ordering].[ReturnRequests] rr3 ON rr3.[Id] = ri3.[ReturnRequestId]
                         WHERE ri3.[OrderItemId] = oi.[Id] AND rr3.[Type] = 1 AND rr3.[Status] = 7), 0) >= oi.[Qty] THEN 10
            ELSE 7 END,
        [UpdatedAt] = @Now
    FROM [ordering].[OrderItems] oi
    WHERE oi.[Id] IN (SELECT [OrderItemId] FROM [ordering].[ReturnItems] WHERE [ReturnRequestId] = @ReturnId);

    INSERT INTO [ordering].[OrderStatusHistory] ([OrderId], [SellerOrderId], [FromStatus], [ToStatus], [Note], [ByUserId], [At])
    VALUES (@OrderId, @SellerOrderId, 9, CASE WHEN @ToStatus = 7 THEN 10 ELSE 9 END,
            LEFT(N'Return ' + @Number + N': '
                 + CHOOSE(@ToStatus, N'', N'approved', N'rejected', N'pickup scheduled', N'picked up', N'received by the seller',
                          N'refund issued', N'cancelled by the buyer', N'replacement shipped', N'completed')
                 + CASE WHEN NULLIF(LTRIM(RTRIM(@Note)), N'') IS NULL THEN N'' ELSE N' (' + @Note + N')' END, 500),
            @ByUserId, @Now);

    COMMIT;

    SELECT @ReturnId AS [ReturnId], @From AS [FromStatus], @ToStatus AS [ToStatus], CAST(1 AS BIT) AS [Changed];
END
GO

-- Stored Procedures/ordering/usp_Return_Get.sql
-- One return request by number (or id). @UserId (buyer) or @SellerId restricts it to that owner.
-- Results: 1 return + order info, 2 lines (with the sold product snapshot), 3 photos.
-- Reads sellers.Sellers for the store name (display).
CREATE OR ALTER PROCEDURE [ordering].[usp_Return_Get]
    @ReturnNumber VARCHAR (24) = NULL,
    @ReturnId     BIGINT       = NULL,
    @UserId       BIGINT       = NULL,
    @SellerId     BIGINT       = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id BIGINT =
        (SELECT rr.[Id] FROM [ordering].[ReturnRequests] rr
         WHERE (@ReturnId IS NULL OR rr.[Id] = @ReturnId)
           AND (@ReturnNumber IS NULL OR rr.[ReturnNumber] = @ReturnNumber)
           AND (@ReturnId IS NOT NULL OR @ReturnNumber IS NOT NULL)
           AND (@UserId IS NULL OR rr.[UserId] = @UserId)
           AND (@SellerId IS NULL OR rr.[SellerId] = @SellerId));

    SELECT rr.[Id], rr.[ReturnNumber], rr.[OrderId], o.[OrderNumber], rr.[SellerOrderId], so.[SubOrderNumber], rr.[SellerId],
           s.[StoreName] AS [SellerName], rr.[UserId], o.[BuyerName], o.[BuyerMobile], o.[BuyerEmail], o.[PaymentMethod],
           rr.[Type], rr.[ReasonCode], rr.[Comment], rr.[Status], rr.[RefundMethod], rr.[RefundAmount], rr.[SellerNote],
           rr.[BankHolderName], rr.[BankAccountEncrypted], rr.[BankAccountLast4], rr.[BankIfsc],
           rr.[ContactName], rr.[ContactMobile], rr.[Line1], rr.[Line2], rr.[Landmark], rr.[City], rr.[StateName], rr.[StateCode],
           rr.[Pincode], rr.[RequestedAt], rr.[ApprovedAt], rr.[PickedUpAt], rr.[ReceivedAt], rr.[ClosedAt], so.[DeliveredAt]
    FROM [ordering].[ReturnRequests] rr
    JOIN [ordering].[Orders] o ON o.[Id] = rr.[OrderId]
    JOIN [ordering].[SellerOrders] so ON so.[Id] = rr.[SellerOrderId]
    JOIN [sellers].[Sellers] s ON s.[Id] = rr.[SellerId]
    WHERE rr.[Id] = @Id;

    SELECT ri.[Id], ri.[OrderItemId], ri.[Qty], ri.[RefundAmount], ri.[ExchangeVariantId], ri.[ExchangeVariantText],
           oi.[VariantId], oi.[ProductId], oi.[ProductName], oi.[ProductSlug], oi.[VariantText], oi.[Sku], oi.[ImageUrl],
           oi.[UnitPrice], oi.[Qty] AS [LineQty], oi.[LineTotal], oi.[HsnCode], oi.[GstRate]
    FROM [ordering].[ReturnItems] ri
    JOIN [ordering].[OrderItems] oi ON oi.[Id] = ri.[OrderItemId]
    WHERE ri.[ReturnRequestId] = @Id
    ORDER BY ri.[Id];

    SELECT [Id], [FileKey], [ContentType], [SortOrder]
    FROM [ordering].[ReturnImages]
    WHERE [ReturnRequestId] = @Id
    ORDER BY [SortOrder];
END
GO

-- Stored Procedures/ordering/usp_Return_List.sql
-- Paged return requests, newest first. Buyer: @UserId. Seller: @SellerId. Admin: neither.
-- @Statuses: comma-separated list (e.g. '1' waiting for approval, '2,4,5' in progress). @Search matches the return,
-- order or sub-order number, or the buyer's name/mobile.
-- Reads sellers.Sellers for the store name (display).
CREATE OR ALTER PROCEDURE [ordering].[usp_Return_List]
    @UserId     BIGINT         = NULL,
    @SellerId   BIGINT         = NULL,
    @Statuses   VARCHAR (40)   = NULL,
    @Search     NVARCHAR (100) = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 20,
    @SortBy     VARCHAR (20)   = NULL,
    @SortDir    VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;
    DECLARE @StatusList TABLE ([Status] TINYINT PRIMARY KEY);
    INSERT INTO @StatusList ([Status])
    SELECT DISTINCT TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT)
    FROM STRING_SPLIT(NULLIF(LTRIM(RTRIM(@Statuses)), ''), ',')
    WHERE TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT) IS NOT NULL;
    DECLARE @AnyStatus BIT = CASE WHEN EXISTS (SELECT 1 FROM @StatusList) THEN 0 ELSE 1 END;

    SELECT rr.[Id], rr.[ReturnNumber], o.[OrderNumber], so.[SubOrderNumber], rr.[SellerId], s.[StoreName] AS [SellerName],
           o.[BuyerName], o.[BuyerMobile], o.[PaymentMethod], rr.[Type], rr.[ReasonCode], rr.[Status], rr.[RefundMethod],
           rr.[RefundAmount], rr.[RequestedAt], rr.[ClosedAt], rr.[City], rr.[Pincode],
           (SELECT SUM(ri.[Qty]) FROM [ordering].[ReturnItems] ri WHERE ri.[ReturnRequestId] = rr.[Id]) AS [ItemCount],
           fi.[ProductName] AS [FirstItemName], fi.[ImageUrl] AS [FirstItemImageUrl]
    FROM [ordering].[ReturnRequests] rr
    JOIN [ordering].[Orders] o ON o.[Id] = rr.[OrderId]
    JOIN [ordering].[SellerOrders] so ON so.[Id] = rr.[SellerOrderId]
    JOIN [sellers].[Sellers] s ON s.[Id] = rr.[SellerId]
    OUTER APPLY (SELECT TOP (1) oi.[ProductName], oi.[ImageUrl]
                 FROM [ordering].[ReturnItems] ri JOIN [ordering].[OrderItems] oi ON oi.[Id] = ri.[OrderItemId]
                 WHERE ri.[ReturnRequestId] = rr.[Id] ORDER BY ri.[Id]) fi
    WHERE (@UserId IS NULL OR rr.[UserId] = @UserId)
      AND (@SellerId IS NULL OR rr.[SellerId] = @SellerId)
      AND (@AnyStatus = 1 OR rr.[Status] IN (SELECT [Status] FROM @StatusList))
      AND (@Pattern IS NULL OR rr.[ReturnNumber] LIKE @Pattern OR o.[OrderNumber] LIKE @Pattern OR so.[SubOrderNumber] LIKE @Pattern
           OR o.[BuyerName] LIKE @Pattern OR o.[BuyerMobile] LIKE @Pattern)
    ORDER BY
        CASE WHEN @SortBy = 'refundAmount' AND @Desc = 0 THEN rr.[RefundAmount] END ASC,
        CASE WHEN @SortBy = 'refundAmount' AND @Desc = 1 THEN rr.[RefundAmount] END DESC,
        CASE WHEN ISNULL(@SortBy, 'requestedAt') <> 'refundAmount' AND @Desc = 0 THEN rr.[RequestedAt] END ASC,
        CASE WHEN ISNULL(@SortBy, 'requestedAt') <> 'refundAmount' AND @Desc = 1 THEN rr.[RequestedAt] END DESC,
        rr.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [ordering].[ReturnRequests] rr
    JOIN [ordering].[Orders] o ON o.[Id] = rr.[OrderId]
    JOIN [ordering].[SellerOrders] so ON so.[Id] = rr.[SellerOrderId]
    WHERE (@UserId IS NULL OR rr.[UserId] = @UserId)
      AND (@SellerId IS NULL OR rr.[SellerId] = @SellerId)
      AND (@AnyStatus = 1 OR rr.[Status] IN (SELECT [Status] FROM @StatusList))
      AND (@Pattern IS NULL OR rr.[ReturnNumber] LIKE @Pattern OR o.[OrderNumber] LIKE @Pattern OR so.[SubOrderNumber] LIKE @Pattern
           OR o.[BuyerName] LIKE @Pattern OR o.[BuyerMobile] LIKE @Pattern);
END
GO

-- Stored Procedures/ordering/usp_Invoice_Create.sql
-- Issues the GST invoice of a seller order with the next number of the seller's series for the financial year
-- (INV/2627/000001). Idempotent: a seller order has one invoice; a second call returns it with IsNew = 0.
-- The API calculates the amounts and the JSON snapshot (Data) the PDF is rendered from. Result: Id, Number, IssuedAt, IsNew.
CREATE OR ALTER PROCEDURE [ordering].[usp_Invoice_Create]
    @SellerOrderId BIGINT,
    @IssuedAt      DATETIME2 (3),
    @IsInterState  BIT             = NULL,
    @TaxableValue  DECIMAL (12, 2),
    @Cgst          DECIMAL (12, 2),
    @Sgst          DECIMAL (12, 2),
    @Igst          DECIMAL (12, 2),
    @Total         DECIMAL (12, 2),
    @Data          NVARCHAR (MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Total <> @TaxableValue + @Cgst + @Sgst + @Igst OR @Total < 0
        THROW 57400, N'Ordering.DocumentTotals|The document amounts do not add up.', 1;

    BEGIN TRAN;

    DECLARE @ExistingId BIGINT = (SELECT [Id] FROM [ordering].[Invoices] WITH (UPDLOCK, HOLDLOCK) WHERE [SellerOrderId] = @SellerOrderId);
    IF @ExistingId IS NOT NULL
    BEGIN
        COMMIT;
        SELECT [Id], [InvoiceNumber] AS [Number], [IssuedAt], CAST(0 AS BIT) AS [IsNew] FROM [ordering].[Invoices] WHERE [Id] = @ExistingId;
        RETURN;
    END

    DECLARE @SellerId BIGINT, @OrderId BIGINT;
    SELECT @SellerId = [SellerId], @OrderId = [OrderId] FROM [ordering].[SellerOrders] WHERE [Id] = @SellerOrderId;
    IF @SellerId IS NULL
        THROW 57404, N'Ordering.SellerOrderNotFound|Order not found.', 1;

    -- Financial year (April to March) of the issue date in India time, e.g. '2627'.
    DECLARE @Ist DATETIME2 (3) = DATEADD(MINUTE, 330, @IssuedAt);
    DECLARE @Year INT = YEAR(@Ist) - CASE WHEN MONTH(@Ist) < 4 THEN 1 ELSE 0 END;
    DECLARE @Fy CHAR (4) = RIGHT(CAST(@Year AS VARCHAR (4)), 2) + RIGHT(CAST(@Year + 1 AS VARCHAR (4)), 2);

    DECLARE @Next INT;
    UPDATE [ordering].[DocumentCounters] WITH (UPDLOCK, HOLDLOCK)
    SET @Next = [LastNumber] = [LastNumber] + 1
    WHERE [SellerId] = @SellerId AND [DocType] = 'IN' AND [FinancialYear] = @Fy;
    IF @@ROWCOUNT = 0
    BEGIN
        SET @Next = 1;
        INSERT INTO [ordering].[DocumentCounters] ([SellerId], [DocType], [FinancialYear], [LastNumber]) VALUES (@SellerId, 'IN', @Fy, 1);
    END

    DECLARE @Number VARCHAR (16) = 'INV/' + @Fy + '/' + RIGHT('000000' + CAST(@Next AS VARCHAR (10)), 6);

    INSERT INTO [ordering].[Invoices]
        ([IsInterState], [SellerOrderId], [OrderId], [SellerId], [InvoiceNumber], [FinancialYear], [IssuedAt], [TaxableValue], [Cgst], [Sgst], [Igst], [Total], [Data])
    VALUES
        (ISNULL(@IsInterState, 0), @SellerOrderId, @OrderId, @SellerId, @Number, @Fy, @IssuedAt, @TaxableValue, @Cgst, @Sgst, @Igst, @Total, @Data);

    DECLARE @Id BIGINT = SCOPE_IDENTITY();
    COMMIT;

    SELECT @Id AS [Id], @Number AS [Number], @IssuedAt AS [IssuedAt], CAST(1 AS BIT) AS [IsNew];
END
GO

-- Stored Procedures/ordering/usp_CreditNote_Create.sql
-- Issues a GST credit note against a seller order's invoice (CN/2627/000001, the seller's own series).
-- Idempotent on (RefType, RefId): the same return, cancellation or RTO never gets two credit notes.
-- Result: Id, Number, IssuedAt, IsNew.
CREATE OR ALTER PROCEDURE [ordering].[usp_CreditNote_Create]
    @InvoiceId     BIGINT,
    @SellerOrderId BIGINT,
    @RefType       VARCHAR (20),
    @RefId         BIGINT,
    @IssuedAt      DATETIME2 (3),
    @IsInterState  BIT             = NULL,
    @TaxableValue  DECIMAL (12, 2),
    @Cgst          DECIMAL (12, 2),
    @Sgst          DECIMAL (12, 2),
    @Igst          DECIMAL (12, 2),
    @Total         DECIMAL (12, 2),
    @Data          NVARCHAR (MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Total <> @TaxableValue + @Cgst + @Sgst + @Igst OR @Total < 0
        THROW 57400, N'Ordering.DocumentTotals|The document amounts do not add up.', 1;

    BEGIN TRAN;

    DECLARE @ExistingId BIGINT = (SELECT [Id] FROM [ordering].[CreditNotes] WITH (UPDLOCK, HOLDLOCK) WHERE [RefType] = @RefType AND [RefId] = @RefId);
    IF @ExistingId IS NOT NULL
    BEGIN
        COMMIT;
        SELECT [Id], [CreditNoteNumber] AS [Number], [IssuedAt], CAST(0 AS BIT) AS [IsNew] FROM [ordering].[CreditNotes] WHERE [Id] = @ExistingId;
        RETURN;
    END

    DECLARE @SellerId BIGINT, @OrderId BIGINT;
    SELECT @SellerId = [SellerId], @OrderId = [OrderId] FROM [ordering].[SellerOrders] WHERE [Id] = @SellerOrderId;
    IF @SellerId IS NULL
        THROW 57404, N'Ordering.SellerOrderNotFound|Order not found.', 1;

    -- Financial year (April to March) of the issue date in India time, e.g. '2627'.
    DECLARE @Ist DATETIME2 (3) = DATEADD(MINUTE, 330, @IssuedAt);
    DECLARE @Year INT = YEAR(@Ist) - CASE WHEN MONTH(@Ist) < 4 THEN 1 ELSE 0 END;
    DECLARE @Fy CHAR (4) = RIGHT(CAST(@Year AS VARCHAR (4)), 2) + RIGHT(CAST(@Year + 1 AS VARCHAR (4)), 2);

    DECLARE @Next INT;
    UPDATE [ordering].[DocumentCounters] WITH (UPDLOCK, HOLDLOCK)
    SET @Next = [LastNumber] = [LastNumber] + 1
    WHERE [SellerId] = @SellerId AND [DocType] = 'CN' AND [FinancialYear] = @Fy;
    IF @@ROWCOUNT = 0
    BEGIN
        SET @Next = 1;
        INSERT INTO [ordering].[DocumentCounters] ([SellerId], [DocType], [FinancialYear], [LastNumber]) VALUES (@SellerId, 'CN', @Fy, 1);
    END

    DECLARE @Number VARCHAR (16) = 'CN/' + @Fy + '/' + RIGHT('000000' + CAST(@Next AS VARCHAR (10)), 6);

    INSERT INTO [ordering].[CreditNotes]
        ([InvoiceId], [RefType], [RefId], [SellerOrderId], [OrderId], [SellerId], [CreditNoteNumber], [FinancialYear], [IssuedAt], [TaxableValue], [Cgst], [Sgst], [Igst], [Total], [Data])
    VALUES
        (@InvoiceId, @RefType, @RefId, @SellerOrderId, @OrderId, @SellerId, @Number, @Fy, @IssuedAt, @TaxableValue, @Cgst, @Sgst, @Igst, @Total, @Data);

    DECLARE @Id BIGINT = SCOPE_IDENTITY();
    COMMIT;

    SELECT @Id AS [Id], @Number AS [Number], @IssuedAt AS [IssuedAt], CAST(1 AS BIT) AS [IsNew];
END
GO

-- Stored Procedures/ordering/usp_Document_Get.sql
-- An invoice (@DocType 'IN') or a credit note ('CN') by id, with what is needed to check who may download it
-- (the buyer's UserId and the SellerId) and to render it again (Data). Credit notes also return the invoice number.
CREATE OR ALTER PROCEDURE [ordering].[usp_Document_Get]
    @DocType CHAR (2),
    @Id      BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    IF @DocType = 'IN'
        SELECT i.[Id], 'IN' AS [DocType], i.[InvoiceNumber] AS [Number], CAST(NULL AS VARCHAR (16)) AS [InvoiceNumber], i.[IssuedAt],
               i.[SellerOrderId], i.[OrderId], i.[SellerId], o.[UserId], o.[OrderNumber], so.[SubOrderNumber], i.[IsInterState],
               i.[TaxableValue], i.[Cgst], i.[Sgst], i.[Igst], i.[Total], i.[Data], i.[FileKey], CAST(NULL AS VARCHAR (20)) AS [RefType]
        FROM [ordering].[Invoices] i
        JOIN [ordering].[Orders] o ON o.[Id] = i.[OrderId]
        JOIN [ordering].[SellerOrders] so ON so.[Id] = i.[SellerOrderId]
        WHERE i.[Id] = @Id;
    ELSE
        SELECT c.[Id], 'CN' AS [DocType], c.[CreditNoteNumber] AS [Number], i.[InvoiceNumber], c.[IssuedAt],
               c.[SellerOrderId], c.[OrderId], c.[SellerId], o.[UserId], o.[OrderNumber], so.[SubOrderNumber], i.[IsInterState],
               c.[TaxableValue], c.[Cgst], c.[Sgst], c.[Igst], c.[Total], c.[Data], c.[FileKey], c.[RefType]
        FROM [ordering].[CreditNotes] c
        JOIN [ordering].[Invoices] i ON i.[Id] = c.[InvoiceId]
        JOIN [ordering].[Orders] o ON o.[Id] = c.[OrderId]
        JOIN [ordering].[SellerOrders] so ON so.[Id] = c.[SellerOrderId]
        WHERE c.[Id] = @Id;
END
GO

-- Stored Procedures/ordering/usp_Document_SetFile.sql
-- Stores the PDF file key of an invoice (@DocType 'IN') or a credit note ('CN') once it has been rendered.
CREATE OR ALTER PROCEDURE [ordering].[usp_Document_SetFile]
    @DocType CHAR (2),
    @Id      BIGINT,
    @FileKey NVARCHAR (400)
AS
BEGIN
    SET NOCOUNT ON;

    IF @DocType = 'IN'
        UPDATE [ordering].[Invoices] SET [FileKey] = @FileKey WHERE [Id] = @Id;
    ELSE IF @DocType = 'CN'
        UPDATE [ordering].[CreditNotes] SET [FileKey] = @FileKey WHERE [Id] = @Id;
    ELSE
        THROW 57400, N'Ordering.InvalidDocument|Unknown document type.', 1;
END
GO

-- Stored Procedures/shipping/usp_Shipment_Get.sql
-- One shipment by id, or by provider + AWB (tracking webhooks). Results: 1 shipment, 2 its lines.
CREATE OR ALTER PROCEDURE [shipping].[usp_Shipment_Get]
    @Id       BIGINT       = NULL,
    @Provider VARCHAR (20) = NULL,
    @Awb      VARCHAR (40) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ShipmentId BIGINT = ISNULL(@Id,
        (SELECT TOP (1) [Id] FROM [shipping].[Shipments]
         WHERE [Provider] = @Provider AND [Awb] = @Awb
         ORDER BY CASE WHEN [Status] = 9 THEN 1 ELSE 0 END, [Id] DESC));

    SELECT s.[Id], s.[OrderId], s.[SellerOrderId], s.[SellerId], s.[ReturnRequestId], s.[Direction], s.[Mode], s.[Provider],
           s.[ProviderOrderId], s.[ProviderShipmentId], s.[CourierId], s.[CourierName], s.[Awb], s.[TrackingUrl], s.[LabelFileKey],
           s.[LabelUrl], s.[Status], s.[IsCod], s.[CodAmount], s.[DeclaredValue], s.[WeightGrams], s.[LengthCm], s.[BreadthCm],
           s.[HeightCm], s.[FromName], s.[FromMobile], s.[FromAddress], s.[FromCity], s.[FromState], s.[FromPincode], s.[ToName],
           s.[ToMobile], s.[ToAddress], s.[ToCity], s.[ToState], s.[ToPincode], s.[PickupScheduledAt], s.[PickedUpAt], s.[DeliveredAt],
           s.[CancelledAt], s.[LastEventAt], s.[CreatedAt]
    FROM [shipping].[Shipments] s
    WHERE s.[Id] = @ShipmentId;

    SELECT [OrderItemId], [Qty]
    FROM [shipping].[ShipmentItems]
    WHERE [ShipmentId] = @ShipmentId
    ORDER BY [OrderItemId];
END
GO

-- Stored Procedures/shipping/usp_Courier_List.sql
-- Active courier companies, for the self-ship form.
CREATE OR ALTER PROCEDURE [shipping].[usp_Courier_List]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Id], [Code], [Name], [TrackingUrlTemplate]
    FROM [shipping].[CourierPartners]
    WHERE [IsActive] = 1
    ORDER BY [SortOrder], [Name];
END
GO

-- Stored Procedures/shipping/usp_Shipment_AddEvent.sql
-- Records a tracking scan and moves the shipment status. A scan with a DedupKey already stored for the shipment is
-- ignored (IsNew = 0), so replayed webhooks and repeated polls are harmless.
-- Status rules: Delivered (5), RtoDelivered (8) and Cancelled (9) are final. Once in RTO (7) only RtoDelivered moves it.
-- DeliveryFailed (6), RTO (7, 8) are accepted from any open status; otherwise the status only moves forward
-- (after a failed attempt any status is accepted, e.g. out for delivery again).
-- Result: IsNew, FromStatus, ToStatus and the shipment keys the API needs to update the order.
CREATE OR ALTER PROCEDURE [shipping].[usp_Shipment_AddEvent]
    @ShipmentId     BIGINT,
    @Status         TINYINT        = NULL,
    @ProviderStatus NVARCHAR (100) = NULL,
    @Location       NVARCHAR (150) = NULL,
    @Description    NVARCHAR (300) = NULL,
    @EventAt        DATETIME2 (3),
    @Source         TINYINT,
    @DedupKey       VARCHAR (100)  = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Current TINYINT;

    BEGIN TRAN;

    SELECT @Current = [Status] FROM [shipping].[Shipments] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @ShipmentId;
    IF @Current IS NULL
        THROW 59404, N'Shipping.ShipmentNotFound|Shipment not found.', 1;

    IF @DedupKey IS NOT NULL AND EXISTS (SELECT 1 FROM [shipping].[ShipmentTrackingEvents] WHERE [ShipmentId] = @ShipmentId AND [DedupKey] = @DedupKey)
    BEGIN
        COMMIT;
        SELECT CAST(0 AS BIT) AS [IsNew], @Current AS [FromStatus], @Current AS [ToStatus], s.[Id] AS [ShipmentId], s.[OrderId],
               s.[SellerOrderId], s.[ReturnRequestId], s.[Direction], s.[Mode]
        FROM [shipping].[Shipments] s WHERE s.[Id] = @ShipmentId;
        RETURN;
    END

    DECLARE @New TINYINT = CASE
        WHEN @Status IS NULL OR @Current IN (5, 8, 9) THEN @Current
        WHEN @Current = 7 THEN CASE WHEN @Status = 8 THEN 8 ELSE 7 END
        WHEN @Status IN (6, 7, 8) THEN @Status
        WHEN @Current = 6 OR @Status > @Current THEN @Status
        ELSE @Current END;

    INSERT INTO [shipping].[ShipmentTrackingEvents] ([ShipmentId], [Status], [ProviderStatus], [Location], [Description], [EventAt], [Source], [DedupKey])
    VALUES (@ShipmentId, @Status, @ProviderStatus, @Location, @Description, @EventAt, @Source, @DedupKey);

    UPDATE [shipping].[Shipments]
    SET [Status] = @New,
        [PickedUpAt] = CASE WHEN @New IN (3, 4, 5) AND [PickedUpAt] IS NULL THEN @EventAt ELSE [PickedUpAt] END,
        [DeliveredAt] = CASE WHEN @New = 5 AND [DeliveredAt] IS NULL THEN @EventAt ELSE [DeliveredAt] END,
        [LastEventAt] = CASE WHEN [LastEventAt] IS NULL OR @EventAt > [LastEventAt] THEN @EventAt ELSE [LastEventAt] END,
        [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Id] = @ShipmentId;

    COMMIT;

    SELECT CAST(1 AS BIT) AS [IsNew], @Current AS [FromStatus], @New AS [ToStatus], s.[Id] AS [ShipmentId], s.[OrderId],
           s.[SellerOrderId], s.[ReturnRequestId], s.[Direction], s.[Mode]
    FROM [shipping].[Shipments] s WHERE s.[Id] = @ShipmentId;
END
GO

-- Stored Procedures/shipping/usp_Shipment_Cancel.sql
-- Cancels a shipment that has not been picked up yet (Created or PickupScheduled). Already cancelled: no change.
CREATE OR ALTER PROCEDURE [shipping].[usp_Shipment_Cancel]
    @Id     BIGINT,
    @Reason NVARCHAR (300) = NULL,
    @Source TINYINT        = 3
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Current TINYINT, @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    SELECT @Current = [Status] FROM [shipping].[Shipments] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id;
    IF @Current IS NULL
        THROW 59404, N'Shipping.ShipmentNotFound|Shipment not found.', 1;
    IF @Current = 9
    BEGIN
        COMMIT;
        RETURN;
    END
    IF @Current NOT IN (1, 2)
        THROW 59409, N'Shipping.AlreadyPickedUp|The courier has already picked up this parcel, so it cannot be cancelled.', 1;

    UPDATE [shipping].[Shipments] SET [Status] = 9, [CancelledAt] = @Now, [UpdatedAt] = @Now WHERE [Id] = @Id;

    INSERT INTO [shipping].[ShipmentTrackingEvents] ([ShipmentId], [Status], [ProviderStatus], [Description], [EventAt], [Source], [DedupKey])
    VALUES (@Id, 9, N'CANCELLED', LEFT(N'Shipment cancelled' + CASE WHEN @Reason IS NULL THEN N'' ELSE N': ' + @Reason END, 300), @Now, @Source, 'cancelled');

    COMMIT;
END
GO

-- Stored Procedures/shipping/usp_Shipment_ClaimForTracking.sql
-- Aggregator shipments still on the move that have not been checked for @StaleMinutes (missed webhook fallback).
-- The returned shipments are marked as polled now, so two job runs do not check the same parcel at once.
CREATE OR ALTER PROCEDURE [shipping].[usp_Shipment_ClaimForTracking]
    @Provider     VARCHAR (20),
    @StaleMinutes INT = 120,
    @Top          INT = 25
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Claimed TABLE ([Id] BIGINT PRIMARY KEY);

    UPDATE s
    SET [LastPolledAt] = @Now
    OUTPUT inserted.[Id] INTO @Claimed ([Id])
    FROM [shipping].[Shipments] s
    WHERE s.[Id] IN (SELECT TOP (@Top) x.[Id]
                     FROM [shipping].[Shipments] x WITH (UPDLOCK, READPAST)
                     WHERE x.[Mode] = 1 AND x.[Provider] = @Provider AND x.[Status] IN (1, 2, 3, 4, 6, 7) AND x.[Awb] IS NOT NULL
                       AND (x.[LastPolledAt] IS NULL OR x.[LastPolledAt] < DATEADD(MINUTE, -@StaleMinutes, @Now))
                     ORDER BY x.[LastPolledAt]);

    SELECT s.[Id], s.[Provider], s.[Awb], s.[Status], s.[SellerOrderId], s.[Direction]
    FROM [shipping].[Shipments] s
    JOIN @Claimed c ON c.[Id] = s.[Id];
END
GO

-- Stored Procedures/shipping/usp_Shipment_Create.sql
-- Creates a shipment with its lines. A seller order has at most one live forward parcel, and a return request at most
-- one live parcel per direction (a cancelled shipment, Status 9, does not count), so a double click cannot book two.
-- Returns the shipment (same columns as usp_Shipment_Get).
CREATE OR ALTER PROCEDURE [shipping].[usp_Shipment_Create]
    @OrderId            BIGINT,
    @SellerOrderId      BIGINT,
    @SellerId           BIGINT,
    @ReturnRequestId    BIGINT                        = NULL,
    @Direction          TINYINT,
    @Mode               TINYINT,
    @Provider           VARCHAR (20),
    @ProviderOrderId    VARCHAR (40)                  = NULL,
    @ProviderShipmentId VARCHAR (40)                  = NULL,
    @CourierId          INT                           = NULL,
    @CourierName        NVARCHAR (100)                = NULL,
    @Awb                VARCHAR (40)                  = NULL,
    @TrackingUrl        NVARCHAR (500)                = NULL,
    @LabelUrl           NVARCHAR (500)                = NULL,
    @Status             TINYINT                       = 1,
    @IsCod              BIT,
    @CodAmount          DECIMAL (12, 2),
    @DeclaredValue      DECIMAL (12, 2),
    @WeightGrams        INT,
    @LengthCm           DECIMAL (6, 1),
    @BreadthCm          DECIMAL (6, 1),
    @HeightCm           DECIMAL (6, 1),
    @FromName           NVARCHAR (150),
    @FromMobile         VARCHAR (16),
    @FromAddress        NVARCHAR (500),
    @FromCity           NVARCHAR (100),
    @FromState          NVARCHAR (100),
    @FromPincode        CHAR (6),
    @ToName             NVARCHAR (150),
    @ToMobile           VARCHAR (16),
    @ToAddress          NVARCHAR (500),
    @ToCity             NVARCHAR (100),
    @ToState            NVARCHAR (100),
    @ToPincode          CHAR (6),
    @PickupScheduledAt  DATETIME2 (3)                 = NULL,
    @Items              [shipping].[ShipmentItemTvp] READONLY,
    @ByUserId           BIGINT                        = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM @Items)
        THROW 59400, N'Shipping.NoItems|The shipment has no items.', 1;

    BEGIN TRAN;

    IF EXISTS (SELECT 1 FROM [shipping].[Shipments] WITH (UPDLOCK, HOLDLOCK)
               WHERE [SellerOrderId] = @SellerOrderId AND [Direction] = @Direction AND [Status] <> 9
                 AND (@Direction = 1 OR [ReturnRequestId] = @ReturnRequestId))
        THROW 59409, N'Shipping.AlreadyBooked|A shipment has already been created for this order.', 1;

    IF @Awb IS NOT NULL AND EXISTS (SELECT 1 FROM [shipping].[Shipments] WHERE [Provider] = @Provider AND [Awb] = @Awb AND [Status] <> 9)
        THROW 59409, N'Shipping.DuplicateAwb|This AWB number is already used by another parcel.', 1;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    INSERT INTO [shipping].[Shipments]
        ([OrderId], [SellerOrderId], [SellerId], [ReturnRequestId], [Direction], [Mode], [Provider], [ProviderOrderId], [ProviderShipmentId],
         [CourierId], [CourierName], [Awb], [TrackingUrl], [LabelUrl], [Status], [IsCod], [CodAmount], [DeclaredValue], [WeightGrams],
         [LengthCm], [BreadthCm], [HeightCm], [FromName], [FromMobile], [FromAddress], [FromCity], [FromState], [FromPincode], [ToName],
         [ToMobile], [ToAddress], [ToCity], [ToState], [ToPincode], [PickupScheduledAt], [LastEventAt], [CreatedBy], [CreatedAt])
    VALUES
        (@OrderId, @SellerOrderId, @SellerId, @ReturnRequestId, @Direction, @Mode, @Provider, @ProviderOrderId, @ProviderShipmentId,
         @CourierId, @CourierName, @Awb, @TrackingUrl, @LabelUrl, @Status, @IsCod, @CodAmount, @DeclaredValue, @WeightGrams,
         @LengthCm, @BreadthCm, @HeightCm, @FromName, @FromMobile, @FromAddress, @FromCity, @FromState, @FromPincode, @ToName,
         @ToMobile, @ToAddress, @ToCity, @ToState, @ToPincode, @PickupScheduledAt, @Now, @ByUserId, @Now);

    DECLARE @Id BIGINT = SCOPE_IDENTITY();

    INSERT INTO [shipping].[ShipmentItems] ([ShipmentId], [OrderItemId], [Qty])
    SELECT @Id, [OrderItemId], [Qty] FROM @Items;

    INSERT INTO [shipping].[ShipmentTrackingEvents] ([ShipmentId], [Status], [ProviderStatus], [Description], [EventAt], [Source], [DedupKey])
    VALUES (@Id, @Status, N'CREATED',
            CASE @Direction WHEN 1 THEN N'Shipment created' WHEN 2 THEN N'Return pickup booked' ELSE N'Replacement shipment created' END
            + CASE WHEN @Awb IS NULL THEN N'' ELSE N' (AWB ' + @Awb + N')' END,
            @Now, CASE WHEN @Mode = 2 THEN 3 ELSE 5 END, 'created');

    COMMIT;

    EXEC [shipping].[usp_Shipment_Get] @Id = @Id;
END
GO

-- Stored Procedures/shipping/usp_Shipment_ListByOrder.sql
-- The shipments of an order (optionally one seller's, or one return request's) with their tracking scans.
-- Results: 1 shipments, 2 tracking events (oldest first).
CREATE OR ALTER PROCEDURE [shipping].[usp_Shipment_ListByOrder]
    @OrderId         BIGINT = NULL,
    @SellerId        BIGINT = NULL,
    @ReturnRequestId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Ids TABLE ([Id] BIGINT PRIMARY KEY);
    INSERT INTO @Ids ([Id])
    SELECT s.[Id]
    FROM [shipping].[Shipments] s
    WHERE (@OrderId IS NULL OR s.[OrderId] = @OrderId)
      AND (@SellerId IS NULL OR s.[SellerId] = @SellerId)
      AND (@ReturnRequestId IS NULL OR s.[ReturnRequestId] = @ReturnRequestId)
      AND (@OrderId IS NOT NULL OR @ReturnRequestId IS NOT NULL);

    SELECT s.[Id], s.[OrderId], s.[SellerOrderId], s.[SellerId], s.[ReturnRequestId], s.[Direction], s.[Mode], s.[Provider],
           s.[ProviderOrderId], s.[ProviderShipmentId], s.[CourierId], s.[CourierName], s.[Awb], s.[TrackingUrl], s.[LabelFileKey],
           s.[LabelUrl], s.[Status], s.[IsCod], s.[CodAmount], s.[DeclaredValue], s.[WeightGrams], s.[LengthCm], s.[BreadthCm],
           s.[HeightCm], s.[FromName], s.[FromMobile], s.[FromAddress], s.[FromCity], s.[FromState], s.[FromPincode], s.[ToName],
           s.[ToMobile], s.[ToAddress], s.[ToCity], s.[ToState], s.[ToPincode], s.[PickupScheduledAt], s.[PickedUpAt], s.[DeliveredAt],
           s.[CancelledAt], s.[LastEventAt], s.[CreatedAt]
    FROM [shipping].[Shipments] s
    JOIN @Ids i ON i.[Id] = s.[Id]
    ORDER BY s.[Id];

    SELECT e.[ShipmentId], e.[Status], e.[ProviderStatus], e.[Location], e.[Description], e.[EventAt], e.[Source]
    FROM [shipping].[ShipmentTrackingEvents] e
    JOIN @Ids i ON i.[Id] = e.[ShipmentId]
    ORDER BY e.[ShipmentId], e.[EventAt], e.[Id];
END
GO

-- Stored Procedures/shipping/usp_Shipment_Update.sql
-- Fills in provider details after booking (AWB, courier, label, pickup time). NULL parameters leave the value as it is.
CREATE OR ALTER PROCEDURE [shipping].[usp_Shipment_Update]
    @Id                 BIGINT,
    @ProviderOrderId    VARCHAR (40)   = NULL,
    @ProviderShipmentId VARCHAR (40)   = NULL,
    @CourierName        NVARCHAR (100) = NULL,
    @Awb                VARCHAR (40)   = NULL,
    @TrackingUrl        NVARCHAR (500) = NULL,
    @LabelFileKey       NVARCHAR (400) = NULL,
    @LabelUrl           NVARCHAR (500) = NULL,
    @PickupScheduledAt  DATETIME2 (3)  = NULL,
    @MarkPolled         BIT            = 0
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [shipping].[Shipments]
    SET [ProviderOrderId] = ISNULL(@ProviderOrderId, [ProviderOrderId]),
        [ProviderShipmentId] = ISNULL(@ProviderShipmentId, [ProviderShipmentId]),
        [CourierName] = ISNULL(@CourierName, [CourierName]),
        [Awb] = ISNULL(@Awb, [Awb]),
        [TrackingUrl] = ISNULL(@TrackingUrl, [TrackingUrl]),
        [LabelFileKey] = ISNULL(@LabelFileKey, [LabelFileKey]),
        [LabelUrl] = ISNULL(@LabelUrl, [LabelUrl]),
        [PickupScheduledAt] = ISNULL(@PickupScheduledAt, [PickupScheduledAt]),
        [Status] = CASE WHEN @PickupScheduledAt IS NOT NULL AND [Status] = 1 THEN 2 ELSE [Status] END,
        [LastPolledAt] = CASE WHEN @MarkPolled = 1 THEN SYSUTCDATETIME() ELSE [LastPolledAt] END,
        [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Id] = @Id;

    IF @@ROWCOUNT = 0
        THROW 59404, N'Shipping.ShipmentNotFound|Shipment not found.', 1;
END
GO

-- Stored Procedures/payments/usp_Refund_Create.sql
-- Creates a refund (status Pending). Idempotent on @IdempotencyKey: a second call returns the existing refund with
-- IsNew = 0. A refund to the original payment (Method 1) needs the payment intent and the captured gateway payment,
-- and all refunds of one payment together can never exceed the amount paid.
-- Result: Id, IsNew.
CREATE OR ALTER PROCEDURE [payments].[usp_Refund_Create]
    @IdempotencyKey       VARCHAR (80),
    @OrderId              BIGINT          = NULL,
    @OrderNumber          VARCHAR (16)    = NULL,
    @UserId               BIGINT,
    @PaymentIntentId      BIGINT          = NULL,
    @Gateway              VARCHAR (20)    = NULL,
    @GatewayPaymentId     VARCHAR (64)    = NULL,
    @Method               TINYINT,
    @Amount               DECIMAL (12, 2),
    @Reason               NVARCHAR (300),
    @RefType              VARCHAR (20),
    @RefId                BIGINT          = NULL,
    @BankHolderName       NVARCHAR (150)  = NULL,
    @BankAccountEncrypted VARCHAR (1000)  = NULL,
    @BankAccountLast4     CHAR (4)        = NULL,
    @BankIfsc             CHAR (11)       = NULL,
    @CreatedBy            BIGINT          = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Amount <= 0
        THROW 58400, N'Payments.InvalidRefund|The refund amount must be more than zero.', 1;
    IF @Method = 1 AND (@PaymentIntentId IS NULL OR @GatewayPaymentId IS NULL)
        THROW 58400, N'Payments.InvalidRefund|The original online payment was not found.', 1;

    BEGIN TRAN;

    DECLARE @ExistingId BIGINT = (SELECT [Id] FROM [payments].[Refunds] WITH (UPDLOCK, HOLDLOCK) WHERE [IdempotencyKey] = @IdempotencyKey);
    IF @ExistingId IS NOT NULL
    BEGIN
        COMMIT;
        SELECT @ExistingId AS [Id], CAST(0 AS BIT) AS [IsNew];
        RETURN;
    END

    IF @Method = 1
    BEGIN
        DECLARE @Paid DECIMAL (12, 2) = (SELECT [Amount] FROM [payments].[PaymentIntents] WITH (UPDLOCK) WHERE [Id] = @PaymentIntentId);
        DECLARE @AlreadyRefunded DECIMAL (12, 2) =
            ISNULL((SELECT SUM([Amount]) FROM [payments].[Refunds] WITH (UPDLOCK)
                    WHERE [PaymentIntentId] = @PaymentIntentId AND [Status] <> 5), 0);
        IF @Paid IS NULL OR @AlreadyRefunded + @Amount > @Paid
            THROW 58409, N'Payments.RefundExceedsPayment|The refund is more than what is left of the payment.', 1;
    END

    INSERT INTO [payments].[Refunds]
        ([IdempotencyKey], [OrderId], [OrderNumber], [UserId], [PaymentIntentId], [Gateway], [GatewayPaymentId], [Method], [Amount],
         [Reason], [RefType], [RefId], [Status], [BankHolderName], [BankAccountEncrypted], [BankAccountLast4], [BankIfsc], [CreatedBy])
    VALUES
        (@IdempotencyKey, @OrderId, @OrderNumber, @UserId, @PaymentIntentId, @Gateway, @GatewayPaymentId, @Method, @Amount,
         @Reason, @RefType, @RefId, 1, @BankHolderName, @BankAccountEncrypted, @BankAccountLast4, @BankIfsc, @CreatedBy);

    DECLARE @Id BIGINT = SCOPE_IDENTITY();
    COMMIT;

    SELECT @Id AS [Id], CAST(1 AS BIT) AS [IsNew];
END
GO

-- Stored Procedures/payments/usp_Refund_Get.sql
-- One refund by id, or by the gateway refund id (refund webhooks).
CREATE OR ALTER PROCEDURE [payments].[usp_Refund_Get]
    @Id              BIGINT      = NULL,
    @GatewayRefundId VARCHAR (64) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT r.[Id], r.[RefundNumber], r.[IdempotencyKey], r.[OrderId], r.[OrderNumber], r.[UserId], r.[PaymentIntentId], r.[Gateway],
           r.[GatewayPaymentId], r.[Method], r.[Amount], r.[Reason], r.[RefType], r.[RefId], r.[Status], r.[GatewayRefundId],
           r.[BankHolderName], r.[BankAccountEncrypted], r.[BankAccountLast4], r.[BankIfsc], r.[UtrNumber], r.[Attempts], r.[LastError],
           r.[CreatedBy], r.[CreatedAt], r.[ProcessedAt], r.[CompletedAt], r.[UpdatedAt]
    FROM [payments].[Refunds] r
    WHERE (@Id IS NOT NULL AND r.[Id] = @Id)
       OR (@Id IS NULL AND @GatewayRefundId IS NOT NULL AND r.[GatewayRefundId] = @GatewayRefundId);
END
GO

-- Stored Procedures/payments/usp_Refund_SetStatus.sql
-- Updates a refund after a gateway call, a refund webhook, or the admin recording a bank transfer.
-- @AllowedFrom (optional) lists the statuses the change is allowed from. Completing a refund twice does nothing.
-- BecameCompleted = 1 only on the call that completed it (the API then records the refund on the order, once).
-- @CountAttempt adds one to Attempts (gateway calls). Result: Id, FromStatus, ToStatus, BecameCompleted.
CREATE OR ALTER PROCEDURE [payments].[usp_Refund_SetStatus]
    @Id              BIGINT,
    @Status          TINYINT,
    @AllowedFrom     VARCHAR (20)   = NULL,
    @GatewayRefundId VARCHAR (64)   = NULL,
    @UtrNumber       VARCHAR (40)   = NULL,
    @LastError       NVARCHAR (500) = NULL,
    @CountAttempt    BIT            = 0,
    @ByUserId        BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT;

    IF @Status NOT BETWEEN 1 AND 5
        THROW 58400, N'Payments.InvalidRefundStatus|Unsupported refund status.', 1;

    BEGIN TRAN;

    SELECT @From = [Status] FROM [payments].[Refunds] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id;
    IF @From IS NULL
        THROW 58404, N'Payments.RefundNotFound|Refund not found.', 1;

    IF @From = 3 OR (@From = 5 AND @Status <> 5)
    BEGIN
        COMMIT;
        SELECT @Id AS [Id], @From AS [FromStatus], @From AS [ToStatus], CAST(0 AS BIT) AS [BecameCompleted];
        RETURN;
    END

    IF @AllowedFrom IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM STRING_SPLIT(@AllowedFrom, ',') WHERE TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT) = @From)
        THROW 58409, N'Payments.RefundStatus|This refund cannot be changed in its current status.', 1;

    UPDATE [payments].[Refunds]
    SET [Status] = @Status,
        [GatewayRefundId] = ISNULL(@GatewayRefundId, [GatewayRefundId]),
        [UtrNumber] = ISNULL(@UtrNumber, [UtrNumber]),
        [LastError] = CASE WHEN @Status = 4 THEN @LastError WHEN @Status = 3 THEN NULL ELSE ISNULL(@LastError, [LastError]) END,
        [Attempts] = [Attempts] + CASE WHEN @CountAttempt = 1 THEN 1 ELSE 0 END,
        [ProcessedAt] = CASE WHEN @Status IN (2, 3) AND [ProcessedAt] IS NULL THEN @Now ELSE [ProcessedAt] END,
        [CompletedAt] = CASE WHEN @Status = 3 THEN @Now ELSE [CompletedAt] END,
        [UpdatedAt] = @Now,
        [UpdatedBy] = @ByUserId
    WHERE [Id] = @Id;

    COMMIT;

    SELECT @Id AS [Id], @From AS [FromStatus], @Status AS [ToStatus], CAST(CASE WHEN @Status = 3 THEN 1 ELSE 0 END AS BIT) AS [BecameCompleted];
END
GO

-- Stored Procedures/payments/usp_Refund_List.sql
-- Paged refunds, newest first. Filters: @OrderId (an order's refunds), @UserId (a buyer's), @Status, @Method,
-- @Search (refund or order number, UTR). Bank account numbers are never returned here (last 4 digits only).
CREATE OR ALTER PROCEDURE [payments].[usp_Refund_List]
    @OrderId    BIGINT         = NULL,
    @UserId     BIGINT         = NULL,
    @Status     TINYINT        = NULL,
    @Method     TINYINT        = NULL,
    @Search     NVARCHAR (100) = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 20,
    @SortBy     VARCHAR (20)   = NULL,
    @SortDir    VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;

    SELECT r.[Id], r.[RefundNumber], r.[OrderId], r.[OrderNumber], r.[UserId], r.[Gateway], r.[GatewayPaymentId], r.[Method], r.[Amount],
           r.[Reason], r.[RefType], r.[RefId], r.[Status], r.[GatewayRefundId], r.[BankHolderName], r.[BankAccountLast4], r.[BankIfsc],
           r.[UtrNumber], r.[Attempts], r.[LastError], r.[CreatedAt], r.[ProcessedAt], r.[CompletedAt]
    FROM [payments].[Refunds] r
    WHERE (@OrderId IS NULL OR r.[OrderId] = @OrderId)
      AND (@UserId IS NULL OR r.[UserId] = @UserId)
      AND (@Status IS NULL OR r.[Status] = @Status)
      AND (@Method IS NULL OR r.[Method] = @Method)
      AND (@Pattern IS NULL OR r.[RefundNumber] LIKE @Pattern OR r.[OrderNumber] LIKE @Pattern OR r.[UtrNumber] LIKE @Pattern)
    ORDER BY
        CASE WHEN @SortBy = 'amount' AND @Desc = 0 THEN r.[Amount] END ASC,
        CASE WHEN @SortBy = 'amount' AND @Desc = 1 THEN r.[Amount] END DESC,
        CASE WHEN ISNULL(@SortBy, 'createdAt') <> 'amount' AND @Desc = 0 THEN r.[CreatedAt] END ASC,
        CASE WHEN ISNULL(@SortBy, 'createdAt') <> 'amount' AND @Desc = 1 THEN r.[CreatedAt] END DESC,
        r.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [payments].[Refunds] r
    WHERE (@OrderId IS NULL OR r.[OrderId] = @OrderId)
      AND (@UserId IS NULL OR r.[UserId] = @UserId)
      AND (@Status IS NULL OR r.[Status] = @Status)
      AND (@Method IS NULL OR r.[Method] = @Method)
      AND (@Pattern IS NULL OR r.[RefundNumber] LIKE @Pattern OR r.[OrderNumber] LIKE @Pattern OR r.[UtrNumber] LIKE @Pattern);
END
GO

-- Stored Procedures/payments/usp_Refund_ListDue.sql
-- Gateway refunds (Method 1) the background job should work on: new ones (Pending), failed ones that may be retried
-- (fewer than @MaxAttempts, last try more than @RetryAfterSeconds ago), and ones the gateway accepted more than
-- @CheckAfterMinutes ago without a final answer (status check).
CREATE OR ALTER PROCEDURE [payments].[usp_Refund_ListDue]
    @MaxAttempts       INT = 5,
    @RetryAfterSeconds INT = 300,
    @CheckAfterMinutes INT = 30,
    @Top               INT = 25
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    SELECT TOP (@Top) r.[Id]
    FROM [payments].[Refunds] r
    WHERE r.[Method] = 1
      AND (r.[Status] = 1
           OR (r.[Status] = 4 AND r.[Attempts] < @MaxAttempts AND ISNULL(r.[UpdatedAt], r.[CreatedAt]) < DATEADD(SECOND, -@RetryAfterSeconds, @Now))
           OR (r.[Status] = 2 AND ISNULL(r.[UpdatedAt], r.[CreatedAt]) < DATEADD(MINUTE, -@CheckAfterMinutes, @Now)))
    ORDER BY r.[CreatedAt];
END
GO

-- Stored Procedures/payments/usp_CodCollection_Record.sql
-- Records the cash collected on delivery of a cash-on-delivery parcel. Once per seller order (a repeat does nothing).
CREATE OR ALTER PROCEDURE [payments].[usp_CodCollection_Record]
    @SellerOrderId BIGINT,
    @OrderId       BIGINT,
    @Amount        DECIMAL (12, 2),
    @CollectedAt   DATETIME2 (3)
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM [payments].[CodCollections] WITH (UPDLOCK, HOLDLOCK) WHERE [SellerOrderId] = @SellerOrderId)
        INSERT INTO [payments].[CodCollections] ([SellerOrderId], [OrderId], [Amount], [CollectedAt])
        VALUES (@SellerOrderId, @OrderId, @Amount, @CollectedAt);
END
GO

-- Stored Procedures/payments/usp_PaymentIntent_ListPaidNotPlaced.sql
-- Online payments that were captured but could not become an order (status 5, PaidNotPlaced), with the captured
-- gateway payment and any refund already created for them. Shown to the admin so the money is sent back.
CREATE OR ALTER PROCEDURE [payments].[usp_PaymentIntent_ListPaidNotPlaced]
    @Top INT = 100
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@Top) i.[Id], i.[IntentId], i.[UserId], i.[Gateway], i.[GatewayOrderId], i.[Amount], i.[LastError], i.[CreatedAt],
           t.[GatewayPaymentId], t.[Method] AS [PaymentMethodName],
           r.[Id] AS [RefundId], r.[RefundNumber], r.[Status] AS [RefundStatus]
    FROM [payments].[PaymentIntents] i
    OUTER APPLY (SELECT TOP (1) pt.[GatewayPaymentId], pt.[Method]
                 FROM [payments].[PaymentTransactions] pt
                 WHERE pt.[IntentId] = i.[Id] AND pt.[Status] = 2 ORDER BY pt.[Id] DESC) t
    LEFT JOIN [payments].[Refunds] r ON r.[RefType] = 'PaidNotPlaced' AND r.[RefId] = i.[Id]
    WHERE i.[Status] = 5
    ORDER BY i.[CreatedAt] DESC;
END
GO

-- Stored Procedures/inventory/usp_Stock_Restock.sql
-- Puts sold units back on hand: cancelled order lines (Reason 5 = Cancellation), returned or RTO parcels received
-- back by the seller (Reason 6 = Return). One movement per variant. Variants without a stock row are skipped.
CREATE OR ALTER PROCEDURE [inventory].[usp_Stock_Restock]
    @Items    [inventory].[StockQtyTvp] READONLY,
    @Reason   TINYINT,
    @RefType  VARCHAR (30),
    @RefId    BIGINT,
    @Note     NVARCHAR (200) = NULL,
    @ByUserId BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Reason NOT IN (5, 6)
        THROW 55400, N'Inventory.InvalidReason|Restock reason must be cancellation or return.', 1;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    UPDATE s
    SET [OnHand] = s.[OnHand] + i.[Qty], [UpdatedAt] = @Now, [UpdatedBy] = @ByUserId
    FROM [inventory].[Stock] s WITH (UPDLOCK, ROWLOCK)
    JOIN @Items i ON i.[VariantId] = s.[VariantId]
    WHERE i.[Qty] > 0;

    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [RefType], [RefId], [Note], [ByUserId], [At])
    SELECT i.[VariantId], i.[Qty], s.[OnHand], @Reason, @RefType, @RefId, @Note, @ByUserId, @Now
    FROM @Items i
    JOIN [inventory].[Stock] s ON s.[VariantId] = i.[VariantId]
    WHERE i.[Qty] > 0;

    COMMIT;
END
GO

-- Stored Procedures/inventory/usp_Stock_Deduct.sql
-- Takes units out of available stock outside checkout: the replacement units of an approved exchange
-- (Reason 4 = Order, RefType 'Exchange'). Every line or none: throws 55409 when a variant does not have enough stock.
CREATE OR ALTER PROCEDURE [inventory].[usp_Stock_Deduct]
    @Items    [inventory].[StockQtyTvp] READONLY,
    @RefType  VARCHAR (30),
    @RefId    BIGINT,
    @Note     NVARCHAR (200) = NULL,
    @ByUserId BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Lines INT = (SELECT COUNT(*) FROM @Items WHERE [Qty] > 0);

    BEGIN TRAN;

    UPDATE s
    SET [OnHand] = s.[OnHand] - i.[Qty], [UpdatedAt] = @Now, [UpdatedBy] = @ByUserId
    FROM [inventory].[Stock] s WITH (UPDLOCK, ROWLOCK)
    JOIN @Items i ON i.[VariantId] = s.[VariantId]
    WHERE i.[Qty] > 0 AND s.[OnHand] - s.[Reserved] >= i.[Qty];

    IF @@ROWCOUNT <> @Lines
        THROW 55409, N'Inventory.InsufficientStock|The replacement is out of stock.', 1;

    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [RefType], [RefId], [Note], [ByUserId], [At])
    SELECT i.[VariantId], -i.[Qty], s.[OnHand], 4, @RefType, @RefId, @Note, @ByUserId, @Now
    FROM @Items i
    JOIN [inventory].[Stock] s ON s.[VariantId] = i.[VariantId]
    WHERE i.[Qty] > 0;

    COMMIT;
END
GO

-- Stored Procedures/sellers/usp_Seller_GetShippingProfile.sql
-- What shipping and invoicing need about a seller: the legal name and tax ids printed on GST invoices, the contact
-- numbers, and the registered, pickup and return addresses (with state code and GST state code).
-- Results: 1 seller, 2 addresses (Type 1 = Registered, 2 = Pickup, 3 = Return).
-- Reads identity.Users (owner mobile) and people.Addresses / people.States (display, see README).
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_GetShippingProfile]
    @SellerId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT s.[Id] AS [SellerId], s.[SellerCode], s.[StoreName], s.[Slug], s.[SupportEmail], s.[SupportPhone], s.[IsOfficialStore],
           u.[MobileE164] AS [OwnerMobileE164], b.[LegalName], b.[Gstin], b.[Pan], b.[EnrolmentId]
    FROM [sellers].[Sellers] s
    JOIN [identity].[Users] u ON u.[Id] = s.[OwnerUserId]
    LEFT JOIN [sellers].[SellerBusinessDetails] b ON b.[SellerId] = s.[Id]
    WHERE s.[Id] = @SellerId;

    SELECT sa.[Type], sa.[ContactName], sa.[ContactMobile], a.[Line1], a.[Line2], a.[Landmark], a.[City], a.[Pincode],
           st.[Name] AS [StateName], st.[Code] AS [StateCode], st.[GstStateCode]
    FROM [sellers].[SellerAddresses] sa
    JOIN [people].[Addresses] a ON a.[Id] = sa.[AddressId]
    JOIN [people].[States] st ON st.[Id] = a.[StateId]
    WHERE sa.[SellerId] = @SellerId AND sa.[IsDeleted] = 0
    ORDER BY sa.[Type];
END
GO

PRINT N'--- Seed data ---';
GO

-- Seed/shipping.CourierPartners.sql
-- Seed (Phase 5): courier companies for self-shipped parcels and tracking links. Safe to re-run (inserted when missing).
-- Edit the names, tracking links or IsActive later in the table; codes must stay the same.
INSERT INTO [shipping].[CourierPartners] ([Code], [Name], [TrackingUrlTemplate], [SortOrder])
SELECT s.[Code], s.[Name], s.[TrackingUrlTemplate], s.[SortOrder]
FROM (VALUES
    ('delhivery',  N'Delhivery',      N'https://www.delhivery.com/track/package/{awb}', 10),
    ('bluedart',   N'Blue Dart',      N'https://www.bluedart.com/web/guest/trackdartresult?trackFor=0&trackNo={awb}', 20),
    ('dtdc',       N'DTDC',           N'https://www.dtdc.in/tracking.asp?strCnno={awb}', 30),
    ('xpressbees', N'Xpressbees',     N'https://www.xpressbees.com/shipment/tracking?awbNo={awb}', 40),
    ('ekart',      N'Ekart',          N'https://ekartlogistics.com/shipmenttrack/{awb}', 50),
    ('ecom',       N'Ecom Express',   N'https://ecomexpress.in/tracking/?awb_field={awb}', 60),
    ('shadowfax',  N'Shadowfax',      N'https://tracker.shadowfax.in/#/track/{awb}', 70),
    ('indiapost',  N'India Post',     N'https://www.indiapost.gov.in/_layouts/15/dop.portal.tracking/trackconsignment.aspx', 80),
    ('other',      N'Other courier',  NULL, 999)
) AS s ([Code], [Name], [TrackingUrlTemplate], [SortOrder])
WHERE NOT EXISTS (SELECT 1 FROM [shipping].[CourierPartners] c WHERE c.[Code] = s.[Code]);
GO

-- Seed/sellers.OfficialStoreShipping.sql
-- Seed (Phase 5): the VIENTo Official Store's registered/pickup address and (optionally) its GST details, so its
-- orders can be labelled and invoiced. CHANGE the values below to the real warehouse address and tax details before
-- running this in production. Safe to re-run: an address type the store already has is not replaced, and the
-- business details are added only when @Gstin is set and the store has none yet.
DECLARE @StoreSlug    VARCHAR (120)  = 'viento-official';
DECLARE @Line1        NVARCHAR (200) = N'VIENTo Warehouse, Plot 1 (CHANGE ME)';
DECLARE @Line2        NVARCHAR (200) = N'Okhla Industrial Area Phase 1';
DECLARE @City         NVARCHAR (100) = N'New Delhi';
DECLARE @StateCode    VARCHAR (5)    = 'DL';
DECLARE @Pincode      CHAR (6)       = '110020';
DECLARE @ContactName  NVARCHAR (150) = N'VIENTo Dispatch';
DECLARE @LegalName    NVARCHAR (200) = N'VIENTo Retail';
DECLARE @Gstin        CHAR (15)      = NULL;  -- e.g. '07ABCDE1234F1Z5'; NULL = invoices show "GSTIN: not registered"
DECLARE @Pan          CHAR (10)      = NULL;  -- required when @Gstin is set

DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
DECLARE @SellerId BIGINT, @OwnerMobile VARCHAR (16), @StateId INT, @CountryId SMALLINT, @AddressId BIGINT;

SELECT @SellerId = s.[Id], @OwnerMobile = u.[MobileE164]
FROM [sellers].[Sellers] s JOIN [identity].[Users] u ON u.[Id] = s.[OwnerUserId]
WHERE s.[Slug] = @StoreSlug;

SELECT @StateId = st.[Id], @CountryId = st.[CountryId] FROM [people].[States] st WHERE st.[Code] = @StateCode;

IF @SellerId IS NULL
    PRINT N'Official store not found: run the Phase 3 script first. Address not added.';
ELSE IF @StateId IS NULL
    THROW 50400, N'Seed.UnknownState|@StateCode is not in people.States.', 1;
ELSE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM [sellers].[SellerAddresses] WHERE [SellerId] = @SellerId AND [IsDeleted] = 0 AND [Type] IN (1, 2))
    BEGIN
        INSERT INTO [people].[Addresses] ([Line1], [Line2], [City], [StateId], [Pincode], [CountryId], [CreatedAt])
        VALUES (@Line1, @Line2, @City, @StateId, @Pincode, @CountryId, @Now);
        SET @AddressId = SCOPE_IDENTITY();

        -- The same location is the registered office and the pickup point (Return falls back to Pickup).
        INSERT INTO [sellers].[SellerAddresses] ([SellerId], [AddressId], [Type], [ContactName], [ContactMobile], [CreatedAt])
        VALUES (@SellerId, @AddressId, 1, @ContactName, @OwnerMobile, @Now),
               (@SellerId, @AddressId, 2, @ContactName, @OwnerMobile, @Now);
        PRINT N'Added the official store registered and pickup address';
    END

    IF @Gstin IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [sellers].[SellerBusinessDetails] WHERE [SellerId] = @SellerId)
    BEGIN
        INSERT INTO [sellers].[SellerBusinessDetails] ([SellerId], [BusinessType], [LegalName], [Gstin], [Pan], [CreatedAt])
        VALUES (@SellerId, 5, @LegalName, @Gstin, @Pan, @Now);
        PRINT N'Added the official store GST details';
    END
END
GO

PRINT N'Phase 5 deployment complete.';
GO
