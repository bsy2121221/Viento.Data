-- Priced order lines sent to usp_Order_Place (from the checkout session snapshot). SellerId links each line to its
-- seller order (ordering.SellerOrderTvp).
CREATE TYPE [ordering].[OrderItemTvp] AS TABLE
(
    [RowKey]           INT             NOT NULL,
    [SellerId]         BIGINT          NOT NULL,
    [VariantId]        BIGINT          NOT NULL,
    [ProductId]        BIGINT          NOT NULL,
    [ProductName]      NVARCHAR (200)  NOT NULL,
    [ProductSlug]      VARCHAR (160)   NULL,
    [VariantText]      NVARCHAR (120)  NULL,
    [Sku]              VARCHAR (40)    NOT NULL,
    [ImageUrl]         NVARCHAR (500)  NULL,
    [HsnCode]          VARCHAR (8)     NULL,
    [GstRate]          DECIMAL (5, 2)  NOT NULL,
    [Mrp]              DECIMAL (12, 2) NOT NULL,
    [UnitPrice]        DECIMAL (12, 2) NOT NULL,
    [Qty]              INT             NOT NULL,
    [Discount]         DECIMAL (12, 2) NOT NULL,
    [TaxAmount]        DECIMAL (12, 2) NOT NULL,
    [LineTotal]        DECIMAL (12, 2) NOT NULL,
    [ReturnPolicyDays] TINYINT         NOT NULL,
    PRIMARY KEY ([RowKey])
);
GO
