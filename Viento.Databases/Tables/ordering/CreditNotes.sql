-- GST credit note against an invoice: items cancelled after invoicing, a parcel returned to origin (RTO), or a return.
-- CreditNoteNumber = "CN/" + FinancialYear + "/" + 6-digit running number, per seller. One credit note per source event:
-- (RefType, RefId) is unique. RefType: 'Return' (RefId = ordering.ReturnRequests.Id), 'Cancellation' or 'Rto'
-- (RefId = ordering.SellerOrders.Id).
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
GO

CREATE NONCLUSTERED INDEX [IX_CreditNotes_Order]
    ON [ordering].[CreditNotes] ([OrderId] ASC);
GO
