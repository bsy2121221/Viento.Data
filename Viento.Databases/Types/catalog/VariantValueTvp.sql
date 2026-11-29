-- The attribute values of each variant in a VariantTvp, joined on RowKey.
CREATE TYPE [catalog].[VariantValueTvp] AS TABLE
(
    [RowKey]           INT NOT NULL,
    [AttributeValueId] INT NOT NULL,
    PRIMARY KEY ([RowKey], [AttributeValueId])
);
GO
