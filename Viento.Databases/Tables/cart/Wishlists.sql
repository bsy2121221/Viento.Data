-- One wishlist per customer (Release 1). Items live in cart.WishlistItems.
CREATE TABLE [cart].[Wishlists]
(
    [Id]        BIGINT        IDENTITY (1, 1) NOT NULL,
    [UserId]    BIGINT        NOT NULL,
    [CreatedAt] DATETIME2 (3) NOT NULL CONSTRAINT [DF_Wishlists_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_Wishlists] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_Wishlists_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [UQ_Wishlists_User] UNIQUE NONCLUSTERED ([UserId] ASC)
);
GO
