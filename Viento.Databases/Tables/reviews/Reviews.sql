-- A buyer's rating and review of a product they bought (verified purchase: one review per delivered order line).
-- Status: 1 = Pending (waiting for moderation), 2 = Published, 3 = Rejected (RejectReason), 4 = Hidden (taken down by
-- an admin after publishing). Editing a review sends it back to Pending. Deleting is soft (IsDeleted); the buyer can
-- then review the line again.
-- ProductName / ProductSlug / ImageUrl / VariantText / ReviewerName are display snapshots taken when the review is
-- written (from the order line and the buyer's profile), so lists need no cross-schema reads.
-- Only Published reviews count in catalog.Products.AvgRating / RatingCount.
CREATE TABLE [reviews].[Reviews]
(
    [Id]                 BIGINT          IDENTITY (1, 1) NOT NULL,
    [ProductId]          BIGINT          NOT NULL,
    [VariantId]          BIGINT          NULL,
    [OrderItemId]        BIGINT          NOT NULL,
    [SellerOrderId]      BIGINT          NOT NULL,
    [SellerId]           BIGINT          NOT NULL,
    [UserId]             BIGINT          NOT NULL,
    [Rating]             TINYINT         NOT NULL,
    [Title]              NVARCHAR (150)  NULL,
    [Body]               NVARCHAR (2000) NULL,
    [ReviewerName]       NVARCHAR (60)   NOT NULL,
    [ProductName]        NVARCHAR (200)  NOT NULL,
    [ProductSlug]        VARCHAR (160)   NULL,
    [ImageUrl]           NVARCHAR (500)  NULL,
    [VariantText]        NVARCHAR (120)  NULL,
    [IsVerifiedPurchase] BIT             NOT NULL CONSTRAINT [DF_Reviews_IsVerifiedPurchase] DEFAULT (1),
    [Status]             TINYINT         NOT NULL CONSTRAINT [DF_Reviews_Status] DEFAULT (1),
    [RejectReason]       NVARCHAR (300)  NULL,
    [HelpfulCount]       INT             NOT NULL CONSTRAINT [DF_Reviews_HelpfulCount] DEFAULT (0),
    [ImageCount]         TINYINT         NOT NULL CONSTRAINT [DF_Reviews_ImageCount] DEFAULT (0),
    [PublishedAt]        DATETIME2 (3)   NULL,
    [ModeratedBy]        BIGINT          NULL,
    [ModeratedAt]        DATETIME2 (3)   NULL,
    [CreatedAt]          DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Reviews_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]          BIGINT          NULL,
    [UpdatedAt]          DATETIME2 (3)   NULL,
    [UpdatedBy]          BIGINT          NULL,
    [IsDeleted]          BIT             NOT NULL CONSTRAINT [DF_Reviews_IsDeleted] DEFAULT (0),
    [DeletedAt]          DATETIME2 (3)   NULL,
    [RowVer]             ROWVERSION      NOT NULL,
    CONSTRAINT [PK_Reviews] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_Reviews_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id]),
    CONSTRAINT [FK_Reviews_Variants] FOREIGN KEY ([VariantId]) REFERENCES [catalog].[ProductVariants] ([Id]),
    CONSTRAINT [FK_Reviews_OrderItems] FOREIGN KEY ([OrderItemId]) REFERENCES [ordering].[OrderItems] ([Id]),
    CONSTRAINT [FK_Reviews_SellerOrders] FOREIGN KEY ([SellerOrderId]) REFERENCES [ordering].[SellerOrders] ([Id]),
    CONSTRAINT [FK_Reviews_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
    CONSTRAINT [FK_Reviews_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [CK_Reviews_Rating] CHECK ([Rating] BETWEEN 1 AND 5),
    CONSTRAINT [CK_Reviews_Status] CHECK ([Status] BETWEEN 1 AND 4),
    CONSTRAINT [CK_Reviews_Counts] CHECK ([HelpfulCount] >= 0 AND [ImageCount] <= 5)
);
GO

-- One live review per order line (a deleted review frees the line).
CREATE UNIQUE NONCLUSTERED INDEX [UX_Reviews_OrderItem]
    ON [reviews].[Reviews] ([OrderItemId] ASC)
    WHERE ([IsDeleted] = 0);
GO

-- Product page list and the rating summary.
CREATE NONCLUSTERED INDEX [IX_Reviews_ProductPublished]
    ON [reviews].[Reviews] ([ProductId] ASC, [PublishedAt] DESC)
    INCLUDE ([Rating], [HelpfulCount], [ImageCount])
    WHERE ([Status] = 2 AND [IsDeleted] = 0);
GO

-- Admin moderation queue.
CREATE NONCLUSTERED INDEX [IX_Reviews_Status]
    ON [reviews].[Reviews] ([Status] ASC, [CreatedAt] ASC)
    WHERE ([IsDeleted] = 0);
GO

CREATE NONCLUSTERED INDEX [IX_Reviews_User]
    ON [reviews].[Reviews] ([UserId] ASC, [CreatedAt] DESC)
    WHERE ([IsDeleted] = 0);
GO

CREATE NONCLUSTERED INDEX [IX_Reviews_Seller]
    ON [reviews].[Reviews] ([SellerId] ASC, [CreatedAt] DESC)
    WHERE ([IsDeleted] = 0);
GO
