-- GST tax invoice for one seller order, issued in the seller's name when the parcel is labelled (ready to ship).
-- InvoiceNumber = "INV/" + FinancialYear + "/" + 6-digit running number, unique per seller (each seller has its own GSTIN).
-- Amounts cover the invoiced lines (lines cancelled before invoicing are left out) and the delivery charge.
-- IsInterState: IGST when the seller's state differs from the delivery state, otherwise CGST + SGST.
-- Data is the JSON snapshot the PDF is rendered from; FileKey is the stored PDF (private storage).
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
GO

CREATE NONCLUSTERED INDEX [IX_Invoices_Order]
    ON [ordering].[Invoices] ([OrderId] ASC);
GO
