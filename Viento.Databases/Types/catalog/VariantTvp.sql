-- Variants sent with usp_Product_Save. RowKey is the row's position in the request: it links VariantValueTvp rows
-- and comes back with the saved VariantId. Id is NULL for a new variant.
CREATE TYPE [catalog].[VariantTvp] AS TABLE
(
    [RowKey]       INT             NOT NULL,
    [Id]           BIGINT          NULL,
    [Sku]          VARCHAR (40)    NOT NULL,
    [Mrp]          DECIMAL (12, 2) NOT NULL,
    [SellingPrice] DECIMAL (12, 2) NOT NULL,
    [WeightGrams]  INT             NOT NULL,
    [LengthCm]     DECIMAL (6, 1)  NULL,
    [BreadthCm]    DECIMAL (6, 1)  NULL,
    [HeightCm]     DECIMAL (6, 1)  NULL,
    [IsActive]     BIT             NOT NULL,
    PRIMARY KEY ([RowKey])
);
GO
