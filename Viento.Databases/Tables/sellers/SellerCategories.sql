-- (link) Categories a seller wants to sell in, chosen in the store profile step.
-- catalog.Categories arrives in Phase 3, so the category is stored by its slug for now. Phase 3 adds
-- CategoryId (FK to catalog.Categories) and back-fills it from the slug.
CREATE TABLE [sellers].[SellerCategories]
(
    [SellerId]     BIGINT        NOT NULL,
    [CategorySlug] VARCHAR (120) NOT NULL,
    [CreatedAt]    DATETIME2 (3) NOT NULL CONSTRAINT [DF_SellerCategories_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_SellerCategories] PRIMARY KEY CLUSTERED ([SellerId] ASC, [CategorySlug] ASC),
    CONSTRAINT [FK_SellerCategories_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id])
);
GO
