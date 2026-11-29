-- Quick price changes from the seller's inventory screen. These do not send the product back for review.
CREATE TYPE [catalog].[VariantPriceTvp] AS TABLE
(
    [VariantId]    BIGINT          NOT NULL,
    [Mrp]          DECIMAL (12, 2) NOT NULL,
    [SellingPrice] DECIMAL (12, 2) NOT NULL,
    PRIMARY KEY ([VariantId])
);
GO
