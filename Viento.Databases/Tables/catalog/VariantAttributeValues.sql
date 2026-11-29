-- (link) The variant-axis values of a variant (one value per attribute, e.g. Colour = Red and Size = M).
CREATE TABLE [catalog].[VariantAttributeValues]
(
    [VariantId]        BIGINT NOT NULL,
    [AttributeId]      INT    NOT NULL,
    [AttributeValueId] INT    NOT NULL,
    CONSTRAINT [PK_VariantAttributeValues] PRIMARY KEY CLUSTERED ([VariantId] ASC, [AttributeId] ASC),
    CONSTRAINT [FK_VariantAttributeValues_Variants] FOREIGN KEY ([VariantId]) REFERENCES [catalog].[ProductVariants] ([Id]),
    CONSTRAINT [FK_VariantAttributeValues_Attributes] FOREIGN KEY ([AttributeId]) REFERENCES [catalog].[Attributes] ([Id]),
    CONSTRAINT [FK_VariantAttributeValues_Values] FOREIGN KEY ([AttributeValueId]) REFERENCES [catalog].[AttributeValues] ([Id])
);
GO

CREATE NONCLUSTERED INDEX [IX_VariantAttributeValues_Value]
    ON [catalog].[VariantAttributeValues] ([AttributeValueId] ASC)
    INCLUDE ([VariantId]);
GO
