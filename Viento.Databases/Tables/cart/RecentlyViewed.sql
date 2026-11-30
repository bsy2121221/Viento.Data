-- Products a signed-in customer opened recently (one row per product, ViewedAt refreshed). Only the latest 30 are kept.
CREATE TABLE [cart].[RecentlyViewed]
(
    [UserId]    BIGINT        NOT NULL,
    [ProductId] BIGINT        NOT NULL,
    [ViewedAt]  DATETIME2 (3) NOT NULL CONSTRAINT [DF_RecentlyViewed_ViewedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_RecentlyViewed] PRIMARY KEY CLUSTERED ([UserId] ASC, [ProductId] ASC),
    CONSTRAINT [FK_RecentlyViewed_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [FK_RecentlyViewed_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id])
);
GO

CREATE NONCLUSTERED INDEX [IX_RecentlyViewed_UserViewedAt]
    ON [cart].[RecentlyViewed] ([UserId] ASC, [ViewedAt] DESC);
GO
