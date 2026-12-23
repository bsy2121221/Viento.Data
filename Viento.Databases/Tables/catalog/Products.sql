-- A product listed by a seller. Prices live on ProductVariants (a product always has at least one variant).
-- Status: 1 = Draft, 2 = Pending (waiting for admin approval), 3 = Live, 4 = Rejected, 5 = Disabled (by admin),
--         6 = Paused (hidden by the seller).
-- ProductCode is the public, non-guessable id ("VP" + 8 characters).
-- MinPrice, MinPriceMrp, MaxDiscountPercent, VariantCount, DefaultVariantId, PrimaryImageUrl and SearchText are a
-- listing copy kept up to date by usp_Product_RefreshListing, so the storefront list never aggregates variants or images.
CREATE TABLE [catalog].[Products]
(
    [Id]                 BIGINT          IDENTITY (1, 1) NOT NULL,
    [ProductCode]        CHAR (10)       NOT NULL,
    [SellerId]           BIGINT          NOT NULL,
    [CategoryId]         INT             NOT NULL,
    [BrandId]            INT             NULL,
    [Name]               NVARCHAR (200)  NOT NULL,
    [Slug]               VARCHAR (160)   NOT NULL,
    [ShortDescription]   NVARCHAR (300)  NULL,
    [Description]        NVARCHAR (4000) NULL,
    [HsnCode]            VARCHAR (8)     NULL,
    [GstRate]            DECIMAL (5, 2)  NOT NULL CONSTRAINT [DF_Products_GstRate] DEFAULT (18),
    [Status]             TINYINT         NOT NULL CONSTRAINT [DF_Products_Status] DEFAULT (1),
    [ReturnPolicyDays]   TINYINT         NOT NULL CONSTRAINT [DF_Products_ReturnPolicyDays] DEFAULT (7),
    [IsCodAllowed]       BIT             NOT NULL CONSTRAINT [DF_Products_IsCodAllowed] DEFAULT (1),
    [IsFeatured]         BIT             NOT NULL CONSTRAINT [DF_Products_IsFeatured] DEFAULT (0),
    [ImageNote]          NVARCHAR (200)  NULL,
    [AvgRating]          DECIMAL (3, 2)  NOT NULL CONSTRAINT [DF_Products_AvgRating] DEFAULT (0),
    [RatingCount]        INT             NOT NULL CONSTRAINT [DF_Products_RatingCount] DEFAULT (0),
    [MinPrice]           DECIMAL (12, 2) NULL,
    [MinPriceMrp]        DECIMAL (12, 2) NULL,
    [MaxDiscountPercent] TINYINT         NOT NULL CONSTRAINT [DF_Products_MaxDiscountPercent] DEFAULT (0),
    [VariantCount]       INT             NOT NULL CONSTRAINT [DF_Products_VariantCount] DEFAULT (0),
    [DefaultVariantId]   BIGINT          NULL,
    [PrimaryImageUrl]    NVARCHAR (500)  NULL,
    [SearchText]         NVARCHAR (2000) NULL,
    [ReviewNote]         NVARCHAR (1000) NULL,
    [SubmittedAt]        DATETIME2 (3)   NULL,
    [ApprovedAt]         DATETIME2 (3)   NULL,
    [IsDeleted]          BIT             NOT NULL CONSTRAINT [DF_Products_IsDeleted] DEFAULT (0),
    [DeletedAt]          DATETIME2 (3)   NULL,
    [CreatedAt]          DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Products_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]          BIGINT          NULL,
    [UpdatedAt]          DATETIME2 (3)   NULL,
    [UpdatedBy]          BIGINT          NULL,
    [RowVer]             ROWVERSION      NOT NULL,
    CONSTRAINT [PK_Products] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_Products_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
    CONSTRAINT [FK_Products_Categories] FOREIGN KEY ([CategoryId]) REFERENCES [catalog].[Categories] ([Id]),
    CONSTRAINT [FK_Products_Brands] FOREIGN KEY ([BrandId]) REFERENCES [catalog].[Brands] ([Id]),
    CONSTRAINT [UQ_Products_ProductCode] UNIQUE NONCLUSTERED ([ProductCode] ASC),
    CONSTRAINT [UQ_Products_Slug] UNIQUE NONCLUSTERED ([Slug] ASC),
    CONSTRAINT [CK_Products_Slug] CHECK ([Slug] NOT LIKE '%[^a-z0-9-]%'),
    CONSTRAINT [CK_Products_Status] CHECK ([Status] BETWEEN 1 AND 6),
    CONSTRAINT [CK_Products_GstRate] CHECK ([GstRate] BETWEEN 0 AND 40),
    CONSTRAINT [CK_Products_ReturnPolicyDays] CHECK ([ReturnPolicyDays] BETWEEN 0 AND 30),
    CONSTRAINT [CK_Products_AvgRating] CHECK ([AvgRating] BETWEEN 0 AND 5)
);
GO

-- Storefront listing: live products by category, with what the filters need.
CREATE NONCLUSTERED INDEX [IX_Products_Listing]
    ON [catalog].[Products] ([Status] ASC, [IsDeleted] ASC, [CategoryId] ASC)
    INCLUDE ([SellerId], [BrandId], [MinPrice], [MaxDiscountPercent], [AvgRating], [ApprovedAt], [IsFeatured], [Name]); -- Phase 8: + IsFeatured, Name
GO

CREATE NONCLUSTERED INDEX [IX_Products_Seller]
    ON [catalog].[Products] ([SellerId] ASC, [IsDeleted] ASC, [Status] ASC)
    INCLUDE ([UpdatedAt], [CreatedAt]);
GO

CREATE NONCLUSTERED INDEX [IX_Products_Moderation]
    ON [catalog].[Products] ([Status] ASC, [SubmittedAt] ASC)
    WHERE ([IsDeleted] = 0);
GO
