-- Lines of a new return request (ordering.usp_Return_Create). ExchangeVariantId is set for exchanges only.
CREATE TYPE [ordering].[ReturnItemTvp] AS TABLE
(
    [OrderItemId]         BIGINT         NOT NULL,
    [Qty]                 INT            NOT NULL,
    [ExchangeVariantId]   BIGINT         NULL,
    [ExchangeVariantText] NVARCHAR (120) NULL,
    PRIMARY KEY ([OrderItemId])
);
GO
