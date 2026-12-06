-- The buyer's rating of the seller for one delivered seller order (packing, delivery, communication). One per seller
-- order; the buyer can change it. sellers.Sellers.Rating is the average of these (written by sellers.usp_Seller_SetRating).
CREATE TABLE [reviews].[SellerRatings]
(
    [Id]            BIGINT         IDENTITY (1, 1) NOT NULL,
    [SellerOrderId] BIGINT         NOT NULL,
    [SellerId]      BIGINT         NOT NULL,
    [UserId]        BIGINT         NOT NULL,
    [Rating]        TINYINT        NOT NULL,
    [Comment]       NVARCHAR (500) NULL,
    [CreatedAt]     DATETIME2 (3)  NOT NULL CONSTRAINT [DF_SellerRatings_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [UpdatedAt]     DATETIME2 (3)  NULL,
    CONSTRAINT [PK_SellerRatings] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_SellerRatings_SellerOrders] FOREIGN KEY ([SellerOrderId]) REFERENCES [ordering].[SellerOrders] ([Id]),
    CONSTRAINT [FK_SellerRatings_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
    CONSTRAINT [FK_SellerRatings_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [UQ_SellerRatings_SellerOrder] UNIQUE NONCLUSTERED ([SellerOrderId] ASC),
    CONSTRAINT [CK_SellerRatings_Rating] CHECK ([Rating] BETWEEN 1 AND 5)
);
GO

CREATE NONCLUSTERED INDEX [IX_SellerRatings_Seller]
    ON [reviews].[SellerRatings] ([SellerId] ASC)
    INCLUDE ([Rating]);
GO
