-- (link) Non-variant attribute values that describe the whole product (Material = Cotton, Occasion = Festive).
-- Used for storefront filters. A product may have several values of the same attribute.
CREATE TABLE [catalog].[ProductAttributeValues]
(
    [ProductId]        BIGINT NOT NULL,
    [AttributeValueId] INT    NOT NULL,
    [AttributeId]      INT    NOT NULL,
    CONSTRAINT [PK_ProductAttributeValues] PRIMARY KEY CLUSTERED ([ProductId] ASC, [AttributeValueId] ASC),
    CONSTRAINT [FK_ProductAttributeValues_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id]),
    CONSTRAINT [FK_ProductAttributeValues_Attributes] FOREIGN KEY ([AttributeId]) REFERENCES [catalog].[Attributes] ([Id]),
    CONSTRAINT [FK_ProductAttributeValues_Values] FOREIGN KEY ([AttributeValueId]) REFERENCES [catalog].[AttributeValues] ([Id])
);
GO

CREATE NONCLUSTERED INDEX [IX_ProductAttributeValues_Value]
    ON [catalog].[ProductAttributeValues] ([AttributeValueId] ASC)
    INCLUDE ([ProductId]);
GO
