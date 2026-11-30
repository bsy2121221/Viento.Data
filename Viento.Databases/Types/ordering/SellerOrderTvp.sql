-- Per-seller totals sent to usp_Order_Place. Sequence numbers the sub-orders (OrderNumber-1, -2 ...).
CREATE TYPE [ordering].[SellerOrderTvp] AS TABLE
(
    [SellerId]         BIGINT          NOT NULL,
    [Sequence]         INT             NOT NULL,
    [ItemCount]        INT             NOT NULL,
    [ItemsTotal]       DECIMAL (12, 2) NOT NULL,
    [PlatformDiscount] DECIMAL (12, 2) NOT NULL,
    [SellerDiscount]   DECIMAL (12, 2) NOT NULL,
    [ShippingFee]      DECIMAL (12, 2) NOT NULL,
    [TaxTotal]         DECIMAL (12, 2) NOT NULL,
    PRIMARY KEY ([SellerId])
);
GO
