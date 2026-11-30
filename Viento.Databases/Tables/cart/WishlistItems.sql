-- (link) A product saved to a wishlist.
CREATE TABLE [cart].[WishlistItems]
(
    [WishlistId] BIGINT        NOT NULL,
    [ProductId]  BIGINT        NOT NULL,
    [AddedAt]    DATETIME2 (3) NOT NULL CONSTRAINT [DF_WishlistItems_AddedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_WishlistItems] PRIMARY KEY CLUSTERED ([WishlistId] ASC, [ProductId] ASC),
    CONSTRAINT [FK_WishlistItems_Wishlists] FOREIGN KEY ([WishlistId]) REFERENCES [cart].[Wishlists] ([Id]) ON DELETE CASCADE,
    CONSTRAINT [FK_WishlistItems_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id])
);
GO
