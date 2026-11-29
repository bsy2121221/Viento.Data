-- (link) Categories a seller wants to sell in, chosen in the store profile step.
-- Phase 2 stored the category by slug. Phase 3 added CategoryId (FK to catalog.Categories), back-filled from the slug;
-- the slug is kept as the key so Phase 2 data and procedures stay valid.
CREATE TABLE [sellers].[SellerCategories]
(
    [SellerId]     BIGINT        NOT NULL,
    [CategorySlug] VARCHAR (120) NOT NULL,
    [CategoryId]   INT           NULL,
    [CreatedAt]    DATETIME2 (3) NOT NULL CONSTRAINT [DF_SellerCategories_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_SellerCategories] PRIMARY KEY CLUSTERED ([SellerId] ASC, [CategorySlug] ASC),
    CONSTRAINT [FK_SellerCategories_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
    CONSTRAINT [FK_SellerCategories_Categories] FOREIGN KEY ([CategoryId]) REFERENCES [catalog].[Categories] ([Id])
);
GO
