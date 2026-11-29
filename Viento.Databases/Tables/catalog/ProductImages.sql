-- Product photos. FileKey is the storage key of an uploaded image (NULL for seeded images served by the web app).
-- AttributeValueId (optional) ties a photo to a colour, so picking "Red" shows the red photos first.
-- (The plan had VariantId here; a colour value is used instead because several sizes share one colour's photos.)
-- The first image by SortOrder is the primary image.
CREATE TABLE [catalog].[ProductImages]
(
    [Id]               BIGINT         IDENTITY (1, 1) NOT NULL,
    [ProductId]        BIGINT         NOT NULL,
    [AttributeValueId] INT            NULL,
    [FileKey]          NVARCHAR (300) NULL,
    [Url]              NVARCHAR (500) NOT NULL,
    [AltText]          NVARCHAR (200) NULL,
    [SizeBytes]        BIGINT         NULL,
    [SortOrder]        INT            NOT NULL CONSTRAINT [DF_ProductImages_SortOrder] DEFAULT (0),
    [CreatedAt]        DATETIME2 (3)  NOT NULL CONSTRAINT [DF_ProductImages_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]        BIGINT         NULL,
    CONSTRAINT [PK_ProductImages] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_ProductImages_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id]),
    CONSTRAINT [FK_ProductImages_Values] FOREIGN KEY ([AttributeValueId]) REFERENCES [catalog].[AttributeValues] ([Id])
);
GO

CREATE NONCLUSTERED INDEX [IX_ProductImages_Product]
    ON [catalog].[ProductImages] ([ProductId] ASC, [SortOrder] ASC)
    INCLUDE ([Url], [AttributeValueId]);
GO
