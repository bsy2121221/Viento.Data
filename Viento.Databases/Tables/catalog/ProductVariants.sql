-- A buyable version of a product (e.g. "Red / M"). Every product has at least one variant.
-- SellerId is copied from the product so a seller's SKUs can be kept unique. VariantText is built from the variant's
-- attribute values on save ("Red / M"); NULL for a single variant without attributes.
-- Variants are never physically deleted (orders and stock refer to them): removing one sets IsDeleted = 1.
CREATE TABLE [catalog].[ProductVariants]
(
    [Id]           BIGINT          IDENTITY (1, 1) NOT NULL,
    [ProductId]    BIGINT          NOT NULL,
    [SellerId]     BIGINT          NOT NULL,
    [Sku]          VARCHAR (40)    NOT NULL,
    [VariantText]  NVARCHAR (120)  NULL,
    [Mrp]          DECIMAL (12, 2) NOT NULL,
    [SellingPrice] DECIMAL (12, 2) NOT NULL,
    [WeightGrams]  INT             NOT NULL,
    [LengthCm]     DECIMAL (6, 1)  NULL,
    [BreadthCm]    DECIMAL (6, 1)  NULL,
    [HeightCm]     DECIMAL (6, 1)  NULL,
    [SortOrder]    INT             NOT NULL CONSTRAINT [DF_ProductVariants_SortOrder] DEFAULT (0),
    [IsActive]     BIT             NOT NULL CONSTRAINT [DF_ProductVariants_IsActive] DEFAULT (1),
    [IsDeleted]    BIT             NOT NULL CONSTRAINT [DF_ProductVariants_IsDeleted] DEFAULT (0),
    [CreatedAt]    DATETIME2 (3)   NOT NULL CONSTRAINT [DF_ProductVariants_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]    BIGINT          NULL,
    [UpdatedAt]    DATETIME2 (3)   NULL,
    [UpdatedBy]    BIGINT          NULL,
    [RowVer]       ROWVERSION      NOT NULL,
    CONSTRAINT [PK_ProductVariants] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_ProductVariants_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id]),
    CONSTRAINT [CK_ProductVariants_Price] CHECK ([SellingPrice] > 0 AND [Mrp] >= [SellingPrice]),
    CONSTRAINT [CK_ProductVariants_Weight] CHECK ([WeightGrams] BETWEEN 1 AND 100000),
    CONSTRAINT [CK_ProductVariants_Dimensions] CHECK (([LengthCm] IS NULL OR [LengthCm] > 0) AND ([BreadthCm] IS NULL OR [BreadthCm] > 0) AND ([HeightCm] IS NULL OR [HeightCm] > 0))
);
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_ProductVariants_SellerSku]
    ON [catalog].[ProductVariants] ([SellerId] ASC, [Sku] ASC)
    WHERE ([IsDeleted] = 0);
GO

CREATE NONCLUSTERED INDEX [IX_ProductVariants_Product]
    ON [catalog].[ProductVariants] ([ProductId] ASC, [IsDeleted] ASC, [IsActive] ASC)
    INCLUDE ([SellingPrice], [Mrp], [SortOrder]);
GO
