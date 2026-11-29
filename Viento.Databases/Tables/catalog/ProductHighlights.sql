-- Bullet-point highlights shown near the price ("No warm-up needed", "1-year guarantee").
CREATE TABLE [catalog].[ProductHighlights]
(
    [Id]        BIGINT         IDENTITY (1, 1) NOT NULL,
    [ProductId] BIGINT         NOT NULL,
    [Text]      NVARCHAR (200) NOT NULL,
    [SortOrder] INT            NOT NULL CONSTRAINT [DF_ProductHighlights_SortOrder] DEFAULT (0),
    CONSTRAINT [PK_ProductHighlights] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_ProductHighlights_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id])
);
GO

CREATE NONCLUSTERED INDEX [IX_ProductHighlights_Product]
    ON [catalog].[ProductHighlights] ([ProductId] ASC, [SortOrder] ASC);
GO
