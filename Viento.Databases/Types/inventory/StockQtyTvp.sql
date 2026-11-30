-- Variant quantities to reserve, commit or remove (checkout and order placement). One row per variant.
CREATE TYPE [inventory].[StockQtyTvp] AS TABLE
(
    [VariantId] BIGINT NOT NULL,
    [Qty]       INT    NOT NULL,
    PRIMARY KEY ([VariantId])
);
GO
