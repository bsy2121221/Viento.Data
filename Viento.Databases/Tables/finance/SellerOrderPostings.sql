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
GO

CREATE NONCLUSTERED INDEX [IX_SellerOrderPostings_SellerPostedAt]
    ON [finance].[SellerOrderPostings] ([SellerId] ASC, [PostedAt] DESC);
GO

-- Commission and TCS reports by month.
CREATE NONCLUSTERED INDEX [IX_SellerOrderPostings_PostedAt]
    ON [finance].[SellerOrderPostings] ([PostedAt] ASC)
    INCLUDE ([SellerId], [SaleAmount], [RefundAmount], [TaxableValue], [Commission], [CommissionGst], [Tcs], [ShippingCredit], [NetAmount]);
GO
