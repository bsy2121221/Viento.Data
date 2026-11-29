-- Free-text specifications shown in the product's spec table (Seal length = 300 mm, Power = 300 W).
CREATE TABLE [catalog].[ProductSpecs]
(
    [Id]        BIGINT         IDENTITY (1, 1) NOT NULL,
    [ProductId] BIGINT         NOT NULL,
    [Label]     NVARCHAR (60)  NOT NULL,
    [Value]     NVARCHAR (300) NOT NULL,
    [SortOrder] INT            NOT NULL CONSTRAINT [DF_ProductSpecs_SortOrder] DEFAULT (0),
    CONSTRAINT [PK_ProductSpecs] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_ProductSpecs_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id])
);
GO

CREATE NONCLUSTERED INDEX [IX_ProductSpecs_Product]
    ON [catalog].[ProductSpecs] ([ProductId] ASC, [SortOrder] ASC);
GO
