-- Absolute stock levels to set per variant. LowStockThreshold NULL keeps the current value (5 for new rows).
CREATE TYPE [inventory].[StockSetTvp] AS TABLE
(
    [VariantId]         BIGINT NOT NULL,
    [OnHand]            INT    NOT NULL,
    [LowStockThreshold] INT    NULL,
    PRIMARY KEY ([VariantId])
);
GO
