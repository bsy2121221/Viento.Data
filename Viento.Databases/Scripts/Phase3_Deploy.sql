/* =====================================================================
   VIENTO - Phase 3 deployment script (Catalogue and Inventory)
   Run in SSMS against the Viento database, after Phase0, Phase1 and Phase2 deploy scripts.
   Safe to run more than once: tables, indexes and types are created only if missing,
   procedures use CREATE OR ALTER, and seed rows are inserted only when missing.
   Before running in production, change @OwnerMobile in the "Official store" seed section.
   Generated from the individual files in this project; edit those, not this file.
   ===================================================================== */
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF SCHEMA_ID(N'catalog') IS NULL
    EXEC (N'CREATE SCHEMA [catalog] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'inventory') IS NULL
    EXEC (N'CREATE SCHEMA [inventory] AUTHORIZATION [dbo];');
GO

PRINT N'--- Tables ---';
GO

-- Tables/catalog/Categories.sql
-- Category tree (up to 3 levels: Depth 0 = top level, 1, 2). Products are listed in leaf categories only.
-- CommissionPercent / DefaultHsnCode / DefaultGstRate are defaults used by Finance (Phase 7) and the product form.
-- IconKey is one of the storefront icon keys (shirt, sparkles, wrench ...). Colour is a #RRGGBB accent.
IF OBJECT_ID(N'[catalog].[Categories]', N'U') IS NULL
BEGIN
    CREATE TABLE [catalog].[Categories]
    (
        [Id]                INT             IDENTITY (1, 1) NOT NULL,
        [ParentId]          INT             NULL,
        [Name]              NVARCHAR (100)  NOT NULL,
        [Slug]              VARCHAR (120)   NOT NULL,
        [Description]       NVARCHAR (500)  NULL,
        [IconKey]           VARCHAR (30)    NULL,
        [ImageUrl]          NVARCHAR (500)  NULL,
        [Colour]            CHAR (7)        NULL,
        [Depth]             TINYINT         NOT NULL CONSTRAINT [DF_Categories_Depth] DEFAULT (0),
        [SortOrder]         INT             NOT NULL CONSTRAINT [DF_Categories_SortOrder] DEFAULT (0),
        [IsActive]          BIT             NOT NULL CONSTRAINT [DF_Categories_IsActive] DEFAULT (1),
        [CommissionPercent] DECIMAL (5, 2)  NULL,
        [DefaultHsnCode]    VARCHAR (8)     NULL,
        [DefaultGstRate]    DECIMAL (5, 2)  NULL,
        [CreatedAt]         DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Categories_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy]         BIGINT          NULL,
        [UpdatedAt]         DATETIME2 (3)   NULL,
        [UpdatedBy]         BIGINT          NULL,
        [RowVer]            ROWVERSION      NOT NULL,
        CONSTRAINT [PK_Categories] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_Categories_Parent] FOREIGN KEY ([ParentId]) REFERENCES [catalog].[Categories] ([Id]),
        CONSTRAINT [UQ_Categories_Slug] UNIQUE NONCLUSTERED ([Slug] ASC),
        CONSTRAINT [CK_Categories_Slug] CHECK ([Slug] NOT LIKE '%[^a-z0-9-]%'),
        CONSTRAINT [CK_Categories_Depth] CHECK ([Depth] BETWEEN 0 AND 2),
        CONSTRAINT [CK_Categories_Colour] CHECK ([Colour] IS NULL OR [Colour] LIKE '#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]'),
        CONSTRAINT [CK_Categories_Commission] CHECK ([CommissionPercent] IS NULL OR [CommissionPercent] BETWEEN 0 AND 50),
        CONSTRAINT [CK_Categories_GstRate] CHECK ([DefaultGstRate] IS NULL OR [DefaultGstRate] BETWEEN 0 AND 40)
    );
    PRINT N'Created [catalog].[Categories]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Categories_Parent' AND object_id = OBJECT_ID(N'[catalog].[Categories]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Categories_Parent]
        ON [catalog].[Categories] ([ParentId] ASC, [SortOrder] ASC)
        INCLUDE ([Name], [Slug], [IsActive]);
    PRINT N'Created index IX_Categories_Parent';
END
GO

-- Tables/catalog/Brands.sql
-- Brands, managed by the admin. A product may have no brand (unbranded or handmade).
IF OBJECT_ID(N'[catalog].[Brands]', N'U') IS NULL
BEGIN
    CREATE TABLE [catalog].[Brands]
    (
        [Id]        INT            IDENTITY (1, 1) NOT NULL,
        [Name]      NVARCHAR (100) NOT NULL,
        [Slug]      VARCHAR (120)  NOT NULL,
        [LogoUrl]   NVARCHAR (500) NULL,
        [IsActive]  BIT            NOT NULL CONSTRAINT [DF_Brands_IsActive] DEFAULT (1),
        [CreatedAt] DATETIME2 (3)  NOT NULL CONSTRAINT [DF_Brands_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy] BIGINT         NULL,
        [UpdatedAt] DATETIME2 (3)  NULL,
        [UpdatedBy] BIGINT         NULL,
        [RowVer]    ROWVERSION     NOT NULL,
        CONSTRAINT [PK_Brands] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [UQ_Brands_Slug] UNIQUE NONCLUSTERED ([Slug] ASC),
        CONSTRAINT [UQ_Brands_Name] UNIQUE NONCLUSTERED ([Name] ASC),
        CONSTRAINT [CK_Brands_Slug] CHECK ([Slug] NOT LIKE '%[^a-z0-9-]%')
    );
    PRINT N'Created [catalog].[Brands]';
END
GO

-- Tables/catalog/Attributes.sql
-- Product attributes with a fixed list of values (Colour, Size, Material ...). Free-text specs are ProductSpecs.
-- InputType: 1 = Text (chips), 2 = Colour (swatches; values carry ColourHex).
-- IsVariantAxis: the values tell variants apart (Colour, Size). Otherwise the values describe the whole product.
-- IsFilterable: shown as a filter on the storefront.
IF OBJECT_ID(N'[catalog].[Attributes]', N'U') IS NULL
BEGIN
    CREATE TABLE [catalog].[Attributes]
    (
        [Id]            INT           IDENTITY (1, 1) NOT NULL,
        [Code]          VARCHAR (40)  NOT NULL,
        [Name]          NVARCHAR (60) NOT NULL,
        [InputType]     TINYINT       NOT NULL CONSTRAINT [DF_Attributes_InputType] DEFAULT (1),
        [IsVariantAxis] BIT           NOT NULL CONSTRAINT [DF_Attributes_IsVariantAxis] DEFAULT (0),
        [IsFilterable]  BIT           NOT NULL CONSTRAINT [DF_Attributes_IsFilterable] DEFAULT (1),
        [SortOrder]     INT           NOT NULL CONSTRAINT [DF_Attributes_SortOrder] DEFAULT (0),
        [IsActive]      BIT           NOT NULL CONSTRAINT [DF_Attributes_IsActive] DEFAULT (1),
        [CreatedAt]     DATETIME2 (3) NOT NULL CONSTRAINT [DF_Attributes_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy]     BIGINT        NULL,
        [UpdatedAt]     DATETIME2 (3) NULL,
        [UpdatedBy]     BIGINT        NULL,
        [RowVer]        ROWVERSION    NOT NULL,
        CONSTRAINT [PK_Attributes] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [UQ_Attributes_Code] UNIQUE NONCLUSTERED ([Code] ASC),
        CONSTRAINT [CK_Attributes_Code] CHECK ([Code] NOT LIKE '%[^a-z0-9-]%'),
        CONSTRAINT [CK_Attributes_InputType] CHECK ([InputType] IN (1, 2))
    );
    PRINT N'Created [catalog].[Attributes]';
END
GO

-- Tables/catalog/AttributeValues.sql
-- Allowed values of an attribute (Red, Blue / S, M, L / Cotton ...). ColourHex is used when InputType = 2.
-- Values are never deleted (variants and orders refer to them); set IsActive = 0 to retire one.
IF OBJECT_ID(N'[catalog].[AttributeValues]', N'U') IS NULL
BEGIN
    CREATE TABLE [catalog].[AttributeValues]
    (
        [Id]          INT           IDENTITY (1, 1) NOT NULL,
        [AttributeId] INT           NOT NULL,
        [Value]       NVARCHAR (60) NOT NULL,
        [Slug]        VARCHAR (60)  NOT NULL,
        [ColourHex]   CHAR (7)      NULL,
        [SortOrder]   INT           NOT NULL CONSTRAINT [DF_AttributeValues_SortOrder] DEFAULT (0),
        [IsActive]    BIT           NOT NULL CONSTRAINT [DF_AttributeValues_IsActive] DEFAULT (1),
        [CreatedAt]   DATETIME2 (3) NOT NULL CONSTRAINT [DF_AttributeValues_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_AttributeValues] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_AttributeValues_Attributes] FOREIGN KEY ([AttributeId]) REFERENCES [catalog].[Attributes] ([Id]),
        CONSTRAINT [UQ_AttributeValues_Slug] UNIQUE NONCLUSTERED ([AttributeId] ASC, [Slug] ASC),
        CONSTRAINT [CK_AttributeValues_Slug] CHECK ([Slug] NOT LIKE '%[^a-z0-9-]%'),
        CONSTRAINT [CK_AttributeValues_ColourHex] CHECK ([ColourHex] IS NULL OR [ColourHex] LIKE '#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]')
    );
    PRINT N'Created [catalog].[AttributeValues]';
END
GO

-- Tables/catalog/CategoryAttributes.sql
-- (link) Which attributes apply to a category. A category also inherits the attributes of its parents.
IF OBJECT_ID(N'[catalog].[CategoryAttributes]', N'U') IS NULL
BEGIN
    CREATE TABLE [catalog].[CategoryAttributes]
    (
        [CategoryId]  INT NOT NULL,
        [AttributeId] INT NOT NULL,
        [IsRequired]  BIT NOT NULL CONSTRAINT [DF_CategoryAttributes_IsRequired] DEFAULT (0),
        [SortOrder]   INT NOT NULL CONSTRAINT [DF_CategoryAttributes_SortOrder] DEFAULT (0),
        CONSTRAINT [PK_CategoryAttributes] PRIMARY KEY CLUSTERED ([CategoryId] ASC, [AttributeId] ASC),
        CONSTRAINT [FK_CategoryAttributes_Categories] FOREIGN KEY ([CategoryId]) REFERENCES [catalog].[Categories] ([Id]),
        CONSTRAINT [FK_CategoryAttributes_Attributes] FOREIGN KEY ([AttributeId]) REFERENCES [catalog].[Attributes] ([Id])
    );
    PRINT N'Created [catalog].[CategoryAttributes]';
END
GO

-- Tables/catalog/Products.sql
-- A product listed by a seller. Prices live on ProductVariants (a product always has at least one variant).
-- Status: 1 = Draft, 2 = Pending (waiting for admin approval), 3 = Live, 4 = Rejected, 5 = Disabled (by admin),
--         6 = Paused (hidden by the seller).
-- ProductCode is the public, non-guessable id ("VP" + 8 characters).
-- MinPrice, MinPriceMrp, MaxDiscountPercent, VariantCount, DefaultVariantId, PrimaryImageUrl and SearchText are a
-- listing copy kept up to date by usp_Product_RefreshListing, so the storefront list never aggregates variants or images.
IF OBJECT_ID(N'[catalog].[Products]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [catalog].[Products]';
END
GO

-- Storefront listing: live products by category, with what the filters need.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Products_Listing' AND object_id = OBJECT_ID(N'[catalog].[Products]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Products_Listing]
        ON [catalog].[Products] ([Status] ASC, [IsDeleted] ASC, [CategoryId] ASC)
        INCLUDE ([SellerId], [BrandId], [MinPrice], [MaxDiscountPercent], [AvgRating], [ApprovedAt]);
    PRINT N'Created index IX_Products_Listing';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Products_Seller' AND object_id = OBJECT_ID(N'[catalog].[Products]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Products_Seller]
        ON [catalog].[Products] ([SellerId] ASC, [IsDeleted] ASC, [Status] ASC)
        INCLUDE ([UpdatedAt], [CreatedAt]);
    PRINT N'Created index IX_Products_Seller';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Products_Moderation' AND object_id = OBJECT_ID(N'[catalog].[Products]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Products_Moderation]
        ON [catalog].[Products] ([Status] ASC, [SubmittedAt] ASC)
        WHERE ([IsDeleted] = 0);
    PRINT N'Created index IX_Products_Moderation';
END
GO

-- Tables/catalog/ProductVariants.sql
-- A buyable version of a product (e.g. "Red / M"). Every product has at least one variant.
-- SellerId is copied from the product so a seller's SKUs can be kept unique. VariantText is built from the variant's
-- attribute values on save ("Red / M"); NULL for a single variant without attributes.
-- Variants are never physically deleted (orders and stock refer to them): removing one sets IsDeleted = 1.
IF OBJECT_ID(N'[catalog].[ProductVariants]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [catalog].[ProductVariants]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_ProductVariants_SellerSku' AND object_id = OBJECT_ID(N'[catalog].[ProductVariants]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_ProductVariants_SellerSku]
        ON [catalog].[ProductVariants] ([SellerId] ASC, [Sku] ASC)
        WHERE ([IsDeleted] = 0);
    PRINT N'Created index UX_ProductVariants_SellerSku';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ProductVariants_Product' AND object_id = OBJECT_ID(N'[catalog].[ProductVariants]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ProductVariants_Product]
        ON [catalog].[ProductVariants] ([ProductId] ASC, [IsDeleted] ASC, [IsActive] ASC)
        INCLUDE ([SellingPrice], [Mrp], [SortOrder]);
    PRINT N'Created index IX_ProductVariants_Product';
END
GO

-- Tables/catalog/VariantAttributeValues.sql
-- (link) The variant-axis values of a variant (one value per attribute, e.g. Colour = Red and Size = M).
IF OBJECT_ID(N'[catalog].[VariantAttributeValues]', N'U') IS NULL
BEGIN
    CREATE TABLE [catalog].[VariantAttributeValues]
    (
        [VariantId]        BIGINT NOT NULL,
        [AttributeId]      INT    NOT NULL,
        [AttributeValueId] INT    NOT NULL,
        CONSTRAINT [PK_VariantAttributeValues] PRIMARY KEY CLUSTERED ([VariantId] ASC, [AttributeId] ASC),
        CONSTRAINT [FK_VariantAttributeValues_Variants] FOREIGN KEY ([VariantId]) REFERENCES [catalog].[ProductVariants] ([Id]),
        CONSTRAINT [FK_VariantAttributeValues_Attributes] FOREIGN KEY ([AttributeId]) REFERENCES [catalog].[Attributes] ([Id]),
        CONSTRAINT [FK_VariantAttributeValues_Values] FOREIGN KEY ([AttributeValueId]) REFERENCES [catalog].[AttributeValues] ([Id])
    );
    PRINT N'Created [catalog].[VariantAttributeValues]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_VariantAttributeValues_Value' AND object_id = OBJECT_ID(N'[catalog].[VariantAttributeValues]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_VariantAttributeValues_Value]
        ON [catalog].[VariantAttributeValues] ([AttributeValueId] ASC)
        INCLUDE ([VariantId]);
    PRINT N'Created index IX_VariantAttributeValues_Value';
END
GO

-- Tables/catalog/ProductAttributeValues.sql
-- (link) Non-variant attribute values that describe the whole product (Material = Cotton, Occasion = Festive).
-- Used for storefront filters. A product may have several values of the same attribute.
IF OBJECT_ID(N'[catalog].[ProductAttributeValues]', N'U') IS NULL
BEGIN
    CREATE TABLE [catalog].[ProductAttributeValues]
    (
        [ProductId]        BIGINT NOT NULL,
        [AttributeValueId] INT    NOT NULL,
        [AttributeId]      INT    NOT NULL,
        CONSTRAINT [PK_ProductAttributeValues] PRIMARY KEY CLUSTERED ([ProductId] ASC, [AttributeValueId] ASC),
        CONSTRAINT [FK_ProductAttributeValues_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id]),
        CONSTRAINT [FK_ProductAttributeValues_Attributes] FOREIGN KEY ([AttributeId]) REFERENCES [catalog].[Attributes] ([Id]),
        CONSTRAINT [FK_ProductAttributeValues_Values] FOREIGN KEY ([AttributeValueId]) REFERENCES [catalog].[AttributeValues] ([Id])
    );
    PRINT N'Created [catalog].[ProductAttributeValues]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ProductAttributeValues_Value' AND object_id = OBJECT_ID(N'[catalog].[ProductAttributeValues]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ProductAttributeValues_Value]
        ON [catalog].[ProductAttributeValues] ([AttributeValueId] ASC)
        INCLUDE ([ProductId]);
    PRINT N'Created index IX_ProductAttributeValues_Value';
END
GO

-- Tables/catalog/ProductSpecs.sql
-- Free-text specifications shown in the product's spec table (Seal length = 300 mm, Power = 300 W).
IF OBJECT_ID(N'[catalog].[ProductSpecs]', N'U') IS NULL
BEGIN
    CREATE TABLE [catalog].[ProductSpecs]
    (
        [Id]        BIGINT         IDENTITY (1, 1) NOT NULL,
        [ProductId] BIGINT         NOT NULL,
        [Label]     NVARCHAR (60)  NOT NULL,
        [Value]     NVARCHAR (300) NOT NULL,
        [SortOrder] INT            NOT NULL CONSTRAINT [DF_ProductSpecs_SortOrder] DEFAULT (0),
        CONSTRAINT [PK_ProductSpecs] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_ProductSpecs_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id])
    );
    PRINT N'Created [catalog].[ProductSpecs]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ProductSpecs_Product' AND object_id = OBJECT_ID(N'[catalog].[ProductSpecs]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ProductSpecs_Product]
        ON [catalog].[ProductSpecs] ([ProductId] ASC, [SortOrder] ASC);
    PRINT N'Created index IX_ProductSpecs_Product';
END
GO

-- Tables/catalog/ProductHighlights.sql
-- Bullet-point highlights shown near the price ("No warm-up needed", "1-year guarantee").
IF OBJECT_ID(N'[catalog].[ProductHighlights]', N'U') IS NULL
BEGIN
    CREATE TABLE [catalog].[ProductHighlights]
    (
        [Id]        BIGINT         IDENTITY (1, 1) NOT NULL,
        [ProductId] BIGINT         NOT NULL,
        [Text]      NVARCHAR (200) NOT NULL,
        [SortOrder] INT            NOT NULL CONSTRAINT [DF_ProductHighlights_SortOrder] DEFAULT (0),
        CONSTRAINT [PK_ProductHighlights] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_ProductHighlights_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id])
    );
    PRINT N'Created [catalog].[ProductHighlights]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ProductHighlights_Product' AND object_id = OBJECT_ID(N'[catalog].[ProductHighlights]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ProductHighlights_Product]
        ON [catalog].[ProductHighlights] ([ProductId] ASC, [SortOrder] ASC);
    PRINT N'Created index IX_ProductHighlights_Product';
END
GO

-- Tables/catalog/ProductImages.sql
-- Product photos. FileKey is the storage key of an uploaded image (NULL for seeded images served by the web app).
-- AttributeValueId (optional) ties a photo to a colour, so picking "Red" shows the red photos first.
-- (The plan had VariantId here; a colour value is used instead because several sizes share one colour's photos.)
-- The first image by SortOrder is the primary image.
IF OBJECT_ID(N'[catalog].[ProductImages]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [catalog].[ProductImages]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ProductImages_Product' AND object_id = OBJECT_ID(N'[catalog].[ProductImages]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ProductImages_Product]
        ON [catalog].[ProductImages] ([ProductId] ASC, [SortOrder] ASC)
        INCLUDE ([Url], [AttributeValueId]);
    PRINT N'Created index IX_ProductImages_Product';
END
GO

-- Tables/catalog/ProductStatusHistory.sql
-- Moderation trail: every product status change, who made it and why. FromStatus is NULL on creation.
IF OBJECT_ID(N'[catalog].[ProductStatusHistory]', N'U') IS NULL
BEGIN
    CREATE TABLE [catalog].[ProductStatusHistory]
    (
        [Id]         BIGINT          IDENTITY (1, 1) NOT NULL,
        [ProductId]  BIGINT          NOT NULL,
        [FromStatus] TINYINT         NULL,
        [ToStatus]   TINYINT         NOT NULL,
        [Reason]     NVARCHAR (1000) NULL,
        [ByUserId]   BIGINT          NULL,
        [At]         DATETIME2 (3)   NOT NULL CONSTRAINT [DF_ProductStatusHistory_At] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_ProductStatusHistory] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_ProductStatusHistory_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id])
    );
    PRINT N'Created [catalog].[ProductStatusHistory]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ProductStatusHistory_Product' AND object_id = OBJECT_ID(N'[catalog].[ProductStatusHistory]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ProductStatusHistory_Product]
        ON [catalog].[ProductStatusHistory] ([ProductId] ASC, [At] DESC);
    PRINT N'Created index IX_ProductStatusHistory_Product';
END
GO

-- Tables/inventory/Stock.sql
-- Stock per variant (one stock location per seller in Release 1). Available = OnHand - Reserved.
-- Reserved is raised by checkout reservations (Phase 4). SellerId is copied from the variant so a seller's
-- stock can be read and updated without touching the catalog.
IF OBJECT_ID(N'[inventory].[Stock]', N'U') IS NULL
BEGIN
    CREATE TABLE [inventory].[Stock]
    (
        [VariantId]         BIGINT        NOT NULL,
        [SellerId]          BIGINT        NOT NULL,
        [OnHand]            INT           NOT NULL CONSTRAINT [DF_Stock_OnHand] DEFAULT (0),
        [Reserved]          INT           NOT NULL CONSTRAINT [DF_Stock_Reserved] DEFAULT (0),
        [Available]         AS ([OnHand] - [Reserved]) PERSISTED,
        [LowStockThreshold] INT           NOT NULL CONSTRAINT [DF_Stock_LowStockThreshold] DEFAULT (5),
        [UpdatedAt]         DATETIME2 (3) NOT NULL CONSTRAINT [DF_Stock_UpdatedAt] DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]         BIGINT        NULL,
        [RowVer]            ROWVERSION    NOT NULL,
        CONSTRAINT [PK_Stock] PRIMARY KEY CLUSTERED ([VariantId] ASC),
        CONSTRAINT [FK_Stock_Variants] FOREIGN KEY ([VariantId]) REFERENCES [catalog].[ProductVariants] ([Id]),
        CONSTRAINT [FK_Stock_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [CK_Stock_OnHand] CHECK ([OnHand] >= 0 AND [OnHand] <= 1000000),
        CONSTRAINT [CK_Stock_Reserved] CHECK ([Reserved] >= 0 AND [Reserved] <= [OnHand]),
        CONSTRAINT [CK_Stock_LowStockThreshold] CHECK ([LowStockThreshold] BETWEEN 0 AND 100000)
    );
    PRINT N'Created [inventory].[Stock]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Stock_Seller' AND object_id = OBJECT_ID(N'[inventory].[Stock]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Stock_Seller]
        ON [inventory].[Stock] ([SellerId] ASC)
        INCLUDE ([OnHand], [Reserved], [LowStockThreshold]);
    PRINT N'Created index IX_Stock_Seller';
END
GO

-- Tables/inventory/StockMovements.sql
-- Every stock change, so the on-hand quantity can always be explained.
-- Reason: 1 = Initial, 2 = Restock, 3 = Adjustment, 4 = Order, 5 = Cancellation, 6 = Return.
-- RefType / RefId point at the source document (e.g. 'Order', 1234) once ordering exists.
IF OBJECT_ID(N'[inventory].[StockMovements]', N'U') IS NULL
BEGIN
    CREATE TABLE [inventory].[StockMovements]
    (
        [Id]          BIGINT         IDENTITY (1, 1) NOT NULL,
        [VariantId]   BIGINT         NOT NULL,
        [Qty]         INT            NOT NULL,
        [OnHandAfter] INT            NOT NULL,
        [Reason]      TINYINT        NOT NULL,
        [RefType]     VARCHAR (30)   NULL,
        [RefId]       BIGINT         NULL,
        [Note]        NVARCHAR (200) NULL,
        [ByUserId]    BIGINT         NULL,
        [At]          DATETIME2 (3)  NOT NULL CONSTRAINT [DF_StockMovements_At] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_StockMovements] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_StockMovements_Stock] FOREIGN KEY ([VariantId]) REFERENCES [inventory].[Stock] ([VariantId]),
        CONSTRAINT [CK_StockMovements_Reason] CHECK ([Reason] BETWEEN 1 AND 6)
    );
    PRINT N'Created [inventory].[StockMovements]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_StockMovements_Variant' AND object_id = OBJECT_ID(N'[inventory].[StockMovements]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_StockMovements_Variant]
        ON [inventory].[StockMovements] ([VariantId] ASC, [At] DESC);
    PRINT N'Created index IX_StockMovements_Variant';
END
GO

-- Tables/sellers/SellerCategories.sql (Phase 3 change)
-- Phase 2 stored seller categories by slug. Add CategoryId (FK to catalog.Categories); it is back-filled from the slug
-- after the categories are seeded, further down this script.
IF COL_LENGTH(N'[sellers].[SellerCategories]', N'CategoryId') IS NULL
BEGIN
    ALTER TABLE [sellers].[SellerCategories] ADD [CategoryId] INT NULL;
    PRINT N'Added [sellers].[SellerCategories].[CategoryId]';
END
GO

IF OBJECT_ID(N'[sellers].[FK_SellerCategories_Categories]', N'F') IS NULL
BEGIN
    ALTER TABLE [sellers].[SellerCategories]
        ADD CONSTRAINT [FK_SellerCategories_Categories] FOREIGN KEY ([CategoryId]) REFERENCES [catalog].[Categories] ([Id]);
    PRINT N'Created FK_SellerCategories_Categories';
END
GO

PRINT N'--- Table types ---';
GO

-- Types/catalog/IdListTvp.sql
-- A list of ids (brand ids, attribute value ids, image ids in display order ...). Ordinal keeps the client's order.
IF TYPE_ID(N'[catalog].[IdListTvp]') IS NULL
BEGIN
    CREATE TYPE [catalog].[IdListTvp] AS TABLE
    (
        [Id]      BIGINT NOT NULL,
        [Ordinal] INT    NOT NULL,
        PRIMARY KEY ([Id])
    );
    PRINT N'Created type [catalog].[IdListTvp]';
END
GO

-- Types/catalog/VariantTvp.sql
-- Variants sent with usp_Product_Save. RowKey is the row's position in the request: it links VariantValueTvp rows
-- and comes back with the saved VariantId. Id is NULL for a new variant.
IF TYPE_ID(N'[catalog].[VariantTvp]') IS NULL
BEGIN
    CREATE TYPE [catalog].[VariantTvp] AS TABLE
    (
        [RowKey]       INT             NOT NULL,
        [Id]           BIGINT          NULL,
        [Sku]          VARCHAR (40)    NOT NULL,
        [Mrp]          DECIMAL (12, 2) NOT NULL,
        [SellingPrice] DECIMAL (12, 2) NOT NULL,
        [WeightGrams]  INT             NOT NULL,
        [LengthCm]     DECIMAL (6, 1)  NULL,
        [BreadthCm]    DECIMAL (6, 1)  NULL,
        [HeightCm]     DECIMAL (6, 1)  NULL,
        [IsActive]     BIT             NOT NULL,
        PRIMARY KEY ([RowKey])
    );
    PRINT N'Created type [catalog].[VariantTvp]';
END
GO

-- Types/catalog/VariantValueTvp.sql
-- The attribute values of each variant in a VariantTvp, joined on RowKey.
IF TYPE_ID(N'[catalog].[VariantValueTvp]') IS NULL
BEGIN
    CREATE TYPE [catalog].[VariantValueTvp] AS TABLE
    (
        [RowKey]           INT NOT NULL,
        [AttributeValueId] INT NOT NULL,
        PRIMARY KEY ([RowKey], [AttributeValueId])
    );
    PRINT N'Created type [catalog].[VariantValueTvp]';
END
GO

-- Types/catalog/TextPairTvp.sql
-- Ordered text rows: product specs (Label + Value) and highlights (Label only).
IF TYPE_ID(N'[catalog].[TextPairTvp]') IS NULL
BEGIN
    CREATE TYPE [catalog].[TextPairTvp] AS TABLE
    (
        [Ordinal] INT            NOT NULL,
        [Label]   NVARCHAR (200) NOT NULL,
        [Value]   NVARCHAR (300) NULL,
        PRIMARY KEY ([Ordinal])
    );
    PRINT N'Created type [catalog].[TextPairTvp]';
END
GO

-- Types/catalog/VariantPriceTvp.sql
-- Quick price changes from the seller's inventory screen. These do not send the product back for review.
IF TYPE_ID(N'[catalog].[VariantPriceTvp]') IS NULL
BEGIN
    CREATE TYPE [catalog].[VariantPriceTvp] AS TABLE
    (
        [VariantId]    BIGINT          NOT NULL,
        [Mrp]          DECIMAL (12, 2) NOT NULL,
        [SellingPrice] DECIMAL (12, 2) NOT NULL,
        PRIMARY KEY ([VariantId])
    );
    PRINT N'Created type [catalog].[VariantPriceTvp]';
END
GO

-- Types/inventory/StockSetTvp.sql
-- Absolute stock levels to set per variant. LowStockThreshold NULL keeps the current value (5 for new rows).
IF TYPE_ID(N'[inventory].[StockSetTvp]') IS NULL
BEGIN
    CREATE TYPE [inventory].[StockSetTvp] AS TABLE
    (
        [VariantId]         BIGINT NOT NULL,
        [OnHand]            INT    NOT NULL,
        [LowStockThreshold] INT    NULL,
        PRIMARY KEY ([VariantId])
    );
    PRINT N'Created type [inventory].[StockSetTvp]';
END
GO

PRINT N'--- Stored procedures ---';
GO

-- Stored Procedures/catalog/usp_Category_List.sql
-- Category tree as a flat list (ParentId + Depth), in display order.
-- @IncludeInactive = 0 (storefront): only categories that are active and whose parents are all active.
-- LiveProductCount counts live products of approved sellers in the category and all its sub-categories
-- (reads sellers.Sellers for the approval status: public catalogue read, see README).
-- ProductCount (admin) counts all non-deleted products directly in the category.
CREATE OR ALTER PROCEDURE [catalog].[usp_Category_List]
    @IncludeInactive BIT = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Visible TABLE ([Id] INT PRIMARY KEY, [RootPath] VARCHAR (100));

    WITH [Tree] AS
    (
        SELECT c.[Id], CAST(RIGHT('0000' + CAST(c.[SortOrder] AS VARCHAR (10)), 5) + RIGHT('000000' + CAST(c.[Id] AS VARCHAR (10)), 7) AS VARCHAR (100)) AS [Path]
        FROM [catalog].[Categories] c
        WHERE c.[ParentId] IS NULL AND (@IncludeInactive = 1 OR c.[IsActive] = 1)
        UNION ALL
        SELECT c.[Id], CAST(t.[Path] + RIGHT('0000' + CAST(c.[SortOrder] AS VARCHAR (10)), 5) + RIGHT('000000' + CAST(c.[Id] AS VARCHAR (10)), 7) AS VARCHAR (100))
        FROM [catalog].[Categories] c
        JOIN [Tree] t ON t.[Id] = c.[ParentId]
        WHERE @IncludeInactive = 1 OR c.[IsActive] = 1
    )
    INSERT INTO @Visible ([Id], [RootPath])
    SELECT [Id], [Path] FROM [Tree];

    -- Live products per category (direct), then rolled up to every ancestor through the path.
    DECLARE @Direct TABLE ([CategoryId] INT PRIMARY KEY, [Live] INT, [Total] INT);

    INSERT INTO @Direct ([CategoryId], [Live], [Total])
    SELECT p.[CategoryId],
           SUM(CASE WHEN p.[Status] = 3 AND s.[Status] = 5 THEN 1 ELSE 0 END),
           COUNT(*)
    FROM [catalog].[Products] p
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    WHERE p.[IsDeleted] = 0
    GROUP BY p.[CategoryId];

    SELECT
        c.[Id], c.[ParentId], c.[Name], c.[Slug], c.[Description], c.[IconKey], c.[ImageUrl], c.[Colour], c.[Depth],
        c.[SortOrder], c.[IsActive], c.[CommissionPercent], c.[DefaultHsnCode], c.[DefaultGstRate],
        CAST(CASE WHEN EXISTS (SELECT 1 FROM [catalog].[Categories] ch WHERE ch.[ParentId] = c.[Id]) THEN 0 ELSE 1 END AS BIT) AS [IsLeaf],
        ISNULL((SELECT SUM(d.[Live]) FROM @Visible v2 JOIN @Direct d ON d.[CategoryId] = v2.[Id] WHERE v2.[RootPath] LIKE v.[RootPath] + '%'), 0) AS [LiveProductCount],
        ISNULL((SELECT d.[Total] FROM @Direct d WHERE d.[CategoryId] = c.[Id]), 0) AS [ProductCount],
        c.[UpdatedAt], c.[RowVer]
    FROM @Visible v
    JOIN [catalog].[Categories] c ON c.[Id] = v.[Id]
    ORDER BY v.[RootPath];
END
GO

-- Stored Procedures/catalog/usp_Category_Save.sql
-- Creates (@Id NULL) or updates a category. Returns the category id.
-- Rules: at most 3 levels; a category cannot be moved under itself or one of its sub-categories; a category that
-- already has products cannot get sub-categories (products are listed in leaf categories only).
CREATE OR ALTER PROCEDURE [catalog].[usp_Category_Save]
    @Id                INT            = NULL,
    @ParentId          INT            = NULL,
    @Name              NVARCHAR (100),
    @Slug              VARCHAR (120),
    @Description       NVARCHAR (500) = NULL,
    @IconKey           VARCHAR (30)   = NULL,
    @ImageUrl          NVARCHAR (500) = NULL,
    @Colour            CHAR (7)       = NULL,
    @SortOrder         INT            = 0,
    @IsActive          BIT            = 1,
    @CommissionPercent DECIMAL (5, 2) = NULL,
    @DefaultHsnCode    VARCHAR (8)    = NULL,
    @DefaultGstRate    DECIMAL (5, 2) = NULL,
    @RowVer            BINARY (8)     = NULL,
    @UserId            BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Depth TINYINT = 0, @ParentDepth TINYINT, @SubtreeHeight INT = 0;

    SET @Name = LTRIM(RTRIM(@Name));
    SET @Slug = LOWER(LTRIM(RTRIM(@Slug)));

    IF LEN(@Name) < 2
        THROW 53400, N'Catalog.CategoryNameRequired|Enter a category name of at least 2 characters.', 1;
    IF LEN(@Slug) < 2 OR @Slug LIKE '%[^a-z0-9-]%' OR @Slug LIKE '-%' OR @Slug LIKE '%-'
        THROW 53400, N'Catalog.InvalidSlug|The link can use lower-case letters, numbers and hyphens.', 1;

    BEGIN TRAN;

    IF @Id IS NOT NULL
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM [catalog].[Categories] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id)
            THROW 53404, N'Catalog.CategoryNotFound|Category not found.', 1;
        IF @RowVer IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [Id] = @Id AND [RowVer] = @RowVer)
            THROW 53409, N'Catalog.CategoryChanged|Someone else changed this category. Reload and try again.', 1;
    END

    IF @ParentId IS NOT NULL
    BEGIN
        SELECT @ParentDepth = [Depth] FROM [catalog].[Categories] WHERE [Id] = @ParentId;
        IF @ParentDepth IS NULL
            THROW 53404, N'Catalog.ParentNotFound|The parent category was not found.', 1;
        SET @Depth = @ParentDepth + 1;

        IF @Id IS NOT NULL
        BEGIN
            -- The new parent must not be the category itself or one of its sub-categories.
            WITH [Up] AS
            (
                SELECT [Id], [ParentId] FROM [catalog].[Categories] WHERE [Id] = @ParentId
                UNION ALL
                SELECT c.[Id], c.[ParentId] FROM [catalog].[Categories] c JOIN [Up] u ON c.[Id] = u.[ParentId]
            )
            SELECT @SubtreeHeight = @SubtreeHeight FROM [Up] WHERE [Id] = @Id;
            IF @@ROWCOUNT > 0
                THROW 53400, N'Catalog.InvalidParent|A category cannot be moved under itself or one of its sub-categories.', 1;
        END

        IF EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [CategoryId] = @ParentId AND [IsDeleted] = 0)
            THROW 53409, N'Catalog.ParentHasProducts|The parent category already has products. Products are listed in the lowest level only, so it cannot get sub-categories.', 1;
    END

    -- Height of the category's own subtree (0 = no sub-categories), so a move cannot push children below level 3.
    IF @Id IS NOT NULL
    BEGIN
        WITH [Down] AS
        (
            SELECT [Id], 0 AS [Level] FROM [catalog].[Categories] WHERE [Id] = @Id
            UNION ALL
            SELECT c.[Id], d.[Level] + 1 FROM [catalog].[Categories] c JOIN [Down] d ON c.[ParentId] = d.[Id]
        )
        SELECT @SubtreeHeight = MAX([Level]) FROM [Down];
    END

    IF @Depth + @SubtreeHeight > 2
        THROW 53400, N'Catalog.TooDeep|Categories can be at most 3 levels deep.', 1;

    IF EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [Slug] = @Slug AND (@Id IS NULL OR [Id] <> @Id))
        THROW 53409, N'Catalog.CategorySlugTaken|Another category already uses this link.', 1;

    IF EXISTS (SELECT 1 FROM [catalog].[Categories]
               WHERE [Name] = @Name AND ISNULL([ParentId], 0) = ISNULL(@ParentId, 0) AND (@Id IS NULL OR [Id] <> @Id))
        THROW 53409, N'Catalog.CategoryNameTaken|A category with this name already exists at this level.', 1;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [catalog].[Categories]
            ([ParentId], [Name], [Slug], [Description], [IconKey], [ImageUrl], [Colour], [Depth], [SortOrder], [IsActive],
             [CommissionPercent], [DefaultHsnCode], [DefaultGstRate], [CreatedAt], [CreatedBy])
        VALUES
            (@ParentId, @Name, @Slug, NULLIF(LTRIM(RTRIM(@Description)), N''), NULLIF(@IconKey, ''), NULLIF(@ImageUrl, N''),
             NULLIF(@Colour, ''), @Depth, @SortOrder, @IsActive, @CommissionPercent, NULLIF(@DefaultHsnCode, ''), @DefaultGstRate, @Now, @UserId);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        DECLARE @OldDepth TINYINT = (SELECT [Depth] FROM [catalog].[Categories] WHERE [Id] = @Id);

        UPDATE [catalog].[Categories]
        SET [ParentId] = @ParentId, [Name] = @Name, [Slug] = @Slug,
            [Description] = NULLIF(LTRIM(RTRIM(@Description)), N''), [IconKey] = NULLIF(@IconKey, ''),
            [ImageUrl] = NULLIF(@ImageUrl, N''), [Colour] = NULLIF(@Colour, ''), [Depth] = @Depth, [SortOrder] = @SortOrder,
            [IsActive] = @IsActive, [CommissionPercent] = @CommissionPercent, [DefaultHsnCode] = NULLIF(@DefaultHsnCode, ''),
            [DefaultGstRate] = @DefaultGstRate, [UpdatedAt] = @Now, [UpdatedBy] = @UserId
        WHERE [Id] = @Id;

        -- Moving a category shifts the depth of its whole subtree.
        IF @OldDepth <> @Depth
        BEGIN
            WITH [Down] AS
            (
                SELECT [Id] FROM [catalog].[Categories] WHERE [ParentId] = @Id
                UNION ALL
                SELECT c.[Id] FROM [catalog].[Categories] c JOIN [Down] d ON c.[ParentId] = d.[Id]
            )
            UPDATE c SET [Depth] = c.[Depth] + (@Depth - @OldDepth), [UpdatedAt] = @Now, [UpdatedBy] = @UserId
            FROM [catalog].[Categories] c JOIN [Down] d ON d.[Id] = c.[Id];
        END
    END

    COMMIT;

    SELECT @Id AS [Id];
END
GO

-- Stored Procedures/catalog/usp_Category_GetAttributes.sql
-- Attributes that apply to a category: its own plus those inherited from its parents (the nearest mapping wins
-- for IsRequired / SortOrder). Two result sets: attributes, then their active values.
-- InheritedFromCategoryId is NULL when the mapping is on the category itself.
CREATE OR ALTER PROCEDURE [catalog].[usp_Category_GetAttributes]
    @CategoryId INT
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [Id] = @CategoryId)
        THROW 53404, N'Catalog.CategoryNotFound|Category not found.', 1;

    DECLARE @Effective TABLE ([AttributeId] INT PRIMARY KEY, [IsRequired] BIT, [SortOrder] INT, [FromCategoryId] INT);

    WITH [Up] AS
    (
        SELECT [Id], [ParentId], 0 AS [Distance] FROM [catalog].[Categories] WHERE [Id] = @CategoryId
        UNION ALL
        SELECT c.[Id], c.[ParentId], u.[Distance] + 1 FROM [catalog].[Categories] c JOIN [Up] u ON c.[Id] = u.[ParentId]
    ),
    [Ranked] AS
    (
        SELECT ca.[AttributeId], ca.[IsRequired], ca.[SortOrder], u.[Id] AS [FromCategoryId],
               ROW_NUMBER() OVER (PARTITION BY ca.[AttributeId] ORDER BY u.[Distance]) AS [Rn]
        FROM [Up] u
        JOIN [catalog].[CategoryAttributes] ca ON ca.[CategoryId] = u.[Id]
    )
    INSERT INTO @Effective ([AttributeId], [IsRequired], [SortOrder], [FromCategoryId])
    SELECT [AttributeId], [IsRequired], [SortOrder], [FromCategoryId] FROM [Ranked] WHERE [Rn] = 1;

    SELECT a.[Id], a.[Code], a.[Name], a.[InputType], a.[IsVariantAxis], a.[IsFilterable], e.[IsRequired], e.[SortOrder],
           NULLIF(e.[FromCategoryId], @CategoryId) AS [InheritedFromCategoryId]
    FROM @Effective e
    JOIN [catalog].[Attributes] a ON a.[Id] = e.[AttributeId]
    WHERE a.[IsActive] = 1
    ORDER BY e.[SortOrder], a.[SortOrder], a.[Name];

    SELECT v.[Id], v.[AttributeId], v.[Value], v.[Slug], v.[ColourHex], v.[SortOrder]
    FROM @Effective e
    JOIN [catalog].[Attributes] a ON a.[Id] = e.[AttributeId] AND a.[IsActive] = 1
    JOIN [catalog].[AttributeValues] v ON v.[AttributeId] = e.[AttributeId]
    WHERE v.[IsActive] = 1
    ORDER BY v.[AttributeId], v.[SortOrder], v.[Value];
END
GO

-- Stored Procedures/catalog/usp_CategoryAttribute_Set.sql
-- Replaces the attributes mapped directly to a category. @AttributeIds: Ordinal = display order.
-- @RequiredIds: the subset that sellers must fill in.
CREATE OR ALTER PROCEDURE [catalog].[usp_CategoryAttribute_Set]
    @CategoryId   INT,
    @AttributeIds [catalog].[IdListTvp] READONLY,
    @RequiredIds  [catalog].[IdListTvp] READONLY,
    @UserId       BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [Id] = @CategoryId)
        THROW 53404, N'Catalog.CategoryNotFound|Category not found.', 1;

    IF EXISTS (SELECT 1 FROM @AttributeIds i LEFT JOIN [catalog].[Attributes] a ON a.[Id] = i.[Id] WHERE a.[Id] IS NULL)
        THROW 53400, N'Catalog.AttributeNotFound|One of the attributes was not found.', 1;

    IF EXISTS (SELECT 1 FROM @RequiredIds r WHERE NOT EXISTS (SELECT 1 FROM @AttributeIds i WHERE i.[Id] = r.[Id]))
        THROW 53400, N'Catalog.RequiredNotMapped|A required attribute must also be selected.', 1;

    BEGIN TRAN;

    DELETE FROM [catalog].[CategoryAttributes] WHERE [CategoryId] = @CategoryId;

    INSERT INTO [catalog].[CategoryAttributes] ([CategoryId], [AttributeId], [IsRequired], [SortOrder])
    SELECT @CategoryId, i.[Id],
           CASE WHEN EXISTS (SELECT 1 FROM @RequiredIds r WHERE r.[Id] = i.[Id]) THEN 1 ELSE 0 END,
           i.[Ordinal]
    FROM @AttributeIds i;

    UPDATE [catalog].[Categories] SET [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId WHERE [Id] = @CategoryId;

    COMMIT;
END
GO

-- Stored Procedures/catalog/usp_Brand_List.sql
-- Brands by name. @IncludeInactive = 0 for the seller form and storefront. At most 500 rows (use @Search for more).
CREATE OR ALTER PROCEDURE [catalog].[usp_Brand_List]
    @IncludeInactive BIT            = 0,
    @Search          NVARCHAR (100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Like NVARCHAR (210) = NULL;
    SET @Search = NULLIF(LTRIM(RTRIM(@Search)), N'');
    IF @Search IS NOT NULL
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(@Search, N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    SELECT TOP (500)
        b.[Id], b.[Name], b.[Slug], b.[LogoUrl], b.[IsActive], b.[UpdatedAt], b.[RowVer],
        (SELECT COUNT(*) FROM [catalog].[Products] p WHERE p.[BrandId] = b.[Id] AND p.[IsDeleted] = 0) AS [ProductCount]
    FROM [catalog].[Brands] b
    WHERE (@IncludeInactive = 1 OR b.[IsActive] = 1)
      AND (@Like IS NULL OR b.[Name] LIKE @Like)
    ORDER BY b.[Name];
END
GO

-- Stored Procedures/catalog/usp_Brand_Save.sql
-- Creates (@Id NULL) or updates a brand. Returns the brand id.
CREATE OR ALTER PROCEDURE [catalog].[usp_Brand_Save]
    @Id       INT            = NULL,
    @Name     NVARCHAR (100),
    @Slug     VARCHAR (120),
    @LogoUrl  NVARCHAR (500) = NULL,
    @IsActive BIT            = 1,
    @RowVer   BINARY (8)     = NULL,
    @UserId   BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @Name = LTRIM(RTRIM(@Name));
    SET @Slug = LOWER(LTRIM(RTRIM(@Slug)));

    IF LEN(@Name) < 2
        THROW 53400, N'Catalog.BrandNameRequired|Enter a brand name of at least 2 characters.', 1;
    IF LEN(@Slug) < 2 OR @Slug LIKE '%[^a-z0-9-]%'
        THROW 53400, N'Catalog.InvalidSlug|The link can use lower-case letters, numbers and hyphens.', 1;

    BEGIN TRAN;

    IF @Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Brands] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id)
        THROW 53404, N'Catalog.BrandNotFound|Brand not found.', 1;
    IF @Id IS NOT NULL AND @RowVer IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Brands] WHERE [Id] = @Id AND [RowVer] = @RowVer)
        THROW 53409, N'Catalog.BrandChanged|Someone else changed this brand. Reload and try again.', 1;
    IF EXISTS (SELECT 1 FROM [catalog].[Brands] WHERE ([Name] = @Name OR [Slug] = @Slug) AND (@Id IS NULL OR [Id] <> @Id))
        THROW 53409, N'Catalog.BrandTaken|A brand with this name already exists.', 1;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [catalog].[Brands] ([Name], [Slug], [LogoUrl], [IsActive], [CreatedBy])
        VALUES (@Name, @Slug, NULLIF(@LogoUrl, N''), @IsActive, @UserId);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE [catalog].[Brands]
        SET [Name] = @Name, [Slug] = @Slug, [LogoUrl] = NULLIF(@LogoUrl, N''), [IsActive] = @IsActive,
            [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId
        WHERE [Id] = @Id;

    COMMIT;

    SELECT @Id AS [Id];
END
GO

-- Stored Procedures/catalog/usp_Attribute_List.sql
-- All attributes, then all their values (two result sets). @IncludeInactive = 0 hides retired attributes and values.
CREATE OR ALTER PROCEDURE [catalog].[usp_Attribute_List]
    @IncludeInactive BIT = 0
AS
BEGIN
    SET NOCOUNT ON;

    SELECT a.[Id], a.[Code], a.[Name], a.[InputType], a.[IsVariantAxis], a.[IsFilterable], a.[SortOrder], a.[IsActive],
           a.[UpdatedAt], a.[RowVer],
           (SELECT COUNT(*) FROM [catalog].[CategoryAttributes] ca WHERE ca.[AttributeId] = a.[Id]) AS [CategoryCount]
    FROM [catalog].[Attributes] a
    WHERE @IncludeInactive = 1 OR a.[IsActive] = 1
    ORDER BY a.[SortOrder], a.[Name];

    SELECT v.[Id], v.[AttributeId], v.[Value], v.[Slug], v.[ColourHex], v.[SortOrder], v.[IsActive]
    FROM [catalog].[AttributeValues] v
    JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE @IncludeInactive = 1 OR (a.[IsActive] = 1 AND v.[IsActive] = 1)
    ORDER BY v.[AttributeId], v.[SortOrder], v.[Value];
END
GO

-- Stored Procedures/catalog/usp_Attribute_Save.sql
-- Creates (@Id NULL) or updates an attribute. Returns the attribute id.
-- IsVariantAxis cannot change once products use the attribute (it would change what a variant means).
CREATE OR ALTER PROCEDURE [catalog].[usp_Attribute_Save]
    @Id            INT           = NULL,
    @Code          VARCHAR (40),
    @Name          NVARCHAR (60),
    @InputType     TINYINT       = 1,
    @IsVariantAxis BIT           = 0,
    @IsFilterable  BIT           = 1,
    @SortOrder     INT           = 0,
    @IsActive      BIT           = 1,
    @RowVer        BINARY (8)    = NULL,
    @UserId        BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @Code = LOWER(LTRIM(RTRIM(@Code)));
    SET @Name = LTRIM(RTRIM(@Name));

    IF LEN(@Name) < 2
        THROW 53400, N'Catalog.AttributeNameRequired|Enter an attribute name.', 1;
    IF LEN(@Code) < 2 OR @Code LIKE '%[^a-z0-9-]%'
        THROW 53400, N'Catalog.InvalidAttributeCode|The code can use lower-case letters, numbers and hyphens.', 1;
    IF @InputType NOT IN (1, 2)
        THROW 53400, N'Catalog.InvalidInputType|Choose text or colour.', 1;

    BEGIN TRAN;

    IF @Id IS NOT NULL
    BEGIN
        DECLARE @OldAxis BIT;
        SELECT @OldAxis = [IsVariantAxis] FROM [catalog].[Attributes] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id;
        IF @OldAxis IS NULL
            THROW 53404, N'Catalog.AttributeNotFound|Attribute not found.', 1;
        IF @RowVer IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Attributes] WHERE [Id] = @Id AND [RowVer] = @RowVer)
            THROW 53409, N'Catalog.AttributeChanged|Someone else changed this attribute. Reload and try again.', 1;
        IF @OldAxis <> @IsVariantAxis
           AND (EXISTS (SELECT 1 FROM [catalog].[VariantAttributeValues] WHERE [AttributeId] = @Id)
                OR EXISTS (SELECT 1 FROM [catalog].[ProductAttributeValues] WHERE [AttributeId] = @Id))
            THROW 53409, N'Catalog.AttributeInUse|Products already use this attribute, so "used for variants" cannot be changed.', 1;
    END

    IF EXISTS (SELECT 1 FROM [catalog].[Attributes] WHERE [Code] = @Code AND (@Id IS NULL OR [Id] <> @Id))
        THROW 53409, N'Catalog.AttributeCodeTaken|Another attribute already uses this code.', 1;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [catalog].[Attributes] ([Code], [Name], [InputType], [IsVariantAxis], [IsFilterable], [SortOrder], [IsActive], [CreatedBy])
        VALUES (@Code, @Name, @InputType, @IsVariantAxis, @IsFilterable, @SortOrder, @IsActive, @UserId);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE [catalog].[Attributes]
        SET [Code] = @Code, [Name] = @Name, [InputType] = @InputType, [IsVariantAxis] = @IsVariantAxis,
            [IsFilterable] = @IsFilterable, [SortOrder] = @SortOrder, [IsActive] = @IsActive,
            [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId
        WHERE [Id] = @Id;

    COMMIT;

    SELECT @Id AS [Id];
END
GO

-- Stored Procedures/catalog/usp_AttributeValue_Save.sql
-- Creates (@Id NULL) or updates one value of an attribute. Returns the value id. Values are retired, never deleted.
CREATE OR ALTER PROCEDURE [catalog].[usp_AttributeValue_Save]
    @Id          INT           = NULL,
    @AttributeId INT,
    @Value       NVARCHAR (60),
    @Slug        VARCHAR (60),
    @ColourHex   CHAR (7)      = NULL,
    @SortOrder   INT           = 0,
    @IsActive    BIT           = 1,
    @UserId      BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @InputType TINYINT;

    SET @Value = LTRIM(RTRIM(@Value));
    SET @Slug = LOWER(LTRIM(RTRIM(@Slug)));
    SET @ColourHex = NULLIF(LTRIM(RTRIM(@ColourHex)), '');

    SELECT @InputType = [InputType] FROM [catalog].[Attributes] WHERE [Id] = @AttributeId;
    IF @InputType IS NULL
        THROW 53404, N'Catalog.AttributeNotFound|Attribute not found.', 1;
    IF LEN(@Value) < 1
        THROW 53400, N'Catalog.ValueRequired|Enter a value.', 1;
    IF LEN(@Slug) < 1 OR @Slug LIKE '%[^a-z0-9-]%'
        THROW 53400, N'Catalog.InvalidSlug|The link can use lower-case letters, numbers and hyphens.', 1;
    IF @InputType = 2 AND @ColourHex IS NULL
        THROW 53400, N'Catalog.ColourRequired|Pick a colour for this value.', 1;
    IF @ColourHex IS NOT NULL AND @ColourHex NOT LIKE '#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]'
        THROW 53400, N'Catalog.InvalidColour|Enter the colour as #RRGGBB.', 1;

    BEGIN TRAN;

    IF @Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[AttributeValues] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id AND [AttributeId] = @AttributeId)
        THROW 53404, N'Catalog.ValueNotFound|Value not found.', 1;
    IF EXISTS (SELECT 1 FROM [catalog].[AttributeValues]
               WHERE [AttributeId] = @AttributeId AND ([Slug] = @Slug OR [Value] = @Value) AND (@Id IS NULL OR [Id] <> @Id))
        THROW 53409, N'Catalog.ValueTaken|This attribute already has this value.', 1;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [catalog].[AttributeValues] ([AttributeId], [Value], [Slug], [ColourHex], [SortOrder], [IsActive])
        VALUES (@AttributeId, @Value, @Slug, @ColourHex, @SortOrder, @IsActive);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE [catalog].[AttributeValues]
        SET [Value] = @Value, [Slug] = @Slug, [ColourHex] = @ColourHex, [SortOrder] = @SortOrder, [IsActive] = @IsActive
        WHERE [Id] = @Id;

    UPDATE [catalog].[Attributes] SET [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId WHERE [Id] = @AttributeId;

    COMMIT;

    SELECT @Id AS [Id];
END
GO

-- Stored Procedures/catalog/usp_Product_RefreshListing.sql
-- Recomputes the listing copy on catalog.Products (cheapest active variant, MRP, best discount, variant count,
-- primary image and the search text) after variants, prices or images change. Called by the other procedures.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_RefreshListing]
    @ProductId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Values NVARCHAR (1000), @Skus NVARCHAR (800);

    SELECT @Values = STRING_AGG(CAST(x.[Value] AS NVARCHAR (MAX)), N' ')
    FROM
    (
        SELECT av.[Value]
        FROM [catalog].[ProductVariants] pv
        JOIN [catalog].[VariantAttributeValues] vav ON vav.[VariantId] = pv.[Id]
        JOIN [catalog].[AttributeValues] av ON av.[Id] = vav.[AttributeValueId]
        WHERE pv.[ProductId] = @ProductId AND pv.[IsDeleted] = 0 AND pv.[IsActive] = 1
        UNION
        SELECT av.[Value]
        FROM [catalog].[ProductAttributeValues] pav
        JOIN [catalog].[AttributeValues] av ON av.[Id] = pav.[AttributeValueId]
        WHERE pav.[ProductId] = @ProductId
    ) x;

    SELECT @Skus = STRING_AGG(CAST(pv.[Sku] AS NVARCHAR (MAX)), N' ')
    FROM [catalog].[ProductVariants] pv
    WHERE pv.[ProductId] = @ProductId AND pv.[IsDeleted] = 0;

    UPDATE p
    SET [MinPrice]           = dv.[SellingPrice],
        [MinPriceMrp]        = dv.[Mrp],
        [DefaultVariantId]   = dv.[Id],
        [VariantCount]       = ISNULL(agg.[VariantCount], 0),
        [MaxDiscountPercent] = ISNULL(agg.[MaxDiscount], 0),
        [PrimaryImageUrl]    = img.[Url],
        [SearchText]         = LEFT(LOWER(CONCAT_WS(N' ', p.[Name], b.[Name], c.[Name], c1.[Name], c2.[Name], p.[ProductCode], @Values, @Skus)), 2000)
    FROM [catalog].[Products] p
    JOIN [catalog].[Categories] c ON c.[Id] = p.[CategoryId]
    LEFT JOIN [catalog].[Categories] c1 ON c1.[Id] = c.[ParentId]
    LEFT JOIN [catalog].[Categories] c2 ON c2.[Id] = c1.[ParentId]
    LEFT JOIN [catalog].[Brands] b ON b.[Id] = p.[BrandId]
    OUTER APPLY
    (
        SELECT TOP (1) pv.[Id], pv.[SellingPrice], pv.[Mrp]
        FROM [catalog].[ProductVariants] pv
        WHERE pv.[ProductId] = p.[Id] AND pv.[IsDeleted] = 0 AND pv.[IsActive] = 1
        ORDER BY pv.[SellingPrice], pv.[SortOrder], pv.[Id]
    ) dv
    OUTER APPLY
    (
        SELECT COUNT(*) AS [VariantCount],
               MAX(CAST(FLOOR((pv.[Mrp] - pv.[SellingPrice]) * 100 / pv.[Mrp]) AS TINYINT)) AS [MaxDiscount]
        FROM [catalog].[ProductVariants] pv
        WHERE pv.[ProductId] = p.[Id] AND pv.[IsDeleted] = 0 AND pv.[IsActive] = 1
    ) agg
    OUTER APPLY
    (
        SELECT TOP (1) pi.[Url]
        FROM [catalog].[ProductImages] pi
        WHERE pi.[ProductId] = p.[Id]
        ORDER BY pi.[SortOrder], pi.[Id]
    ) img
    WHERE p.[Id] = @ProductId;
END
GO

-- Stored Procedures/catalog/usp_Product_Save.sql
-- Creates (@ProductId NULL) or updates a seller's product with all its variants, specs, highlights and attribute
-- values in one transaction. Images are managed separately (usp_ProductImage_*); stock by inventory procedures.
--
-- Status after saving:  Draft -> Draft, Pending -> Pending, Rejected -> Draft, Disabled -> Disabled,
--                       Live -> Pending (or stays Live when @AutoApprove = 1, e.g. the official store),
--                       Paused -> Draft (or stays Paused when @AutoApprove = 1).
-- The link (slug) can change only until the product has been approved once.
-- Variant ids are stable: rows with an Id are updated, rows without one are added, missing ones are soft-deleted.
-- Result sets: (1) Id, ProductCode, Slug, Status, (2) RowKey -> VariantId for every saved variant.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_Save]
    @SellerId          BIGINT,
    @ProductId         BIGINT          = NULL,
    @RowVer            BINARY (8)      = NULL,
    @CategoryId        INT,
    @BrandId           INT             = NULL,
    @Name              NVARCHAR (200),
    @Slug              VARCHAR (160),
    @ShortDescription  NVARCHAR (300)  = NULL,
    @Description       NVARCHAR (4000) = NULL,
    @HsnCode           VARCHAR (8)     = NULL,
    @GstRate           DECIMAL (5, 2),
    @ReturnPolicyDays  TINYINT         = 7,
    @IsCodAllowed      BIT             = 1,
    @ImageNote         NVARCHAR (200)  = NULL,
    @Variants          [catalog].[VariantTvp] READONLY,
    @VariantValues     [catalog].[VariantValueTvp] READONLY,
    @Specs             [catalog].[TextPairTvp] READONLY,
    @Highlights        [catalog].[TextPairTvp] READONLY,
    @AttributeValueIds [catalog].[IdListTvp] READONLY,
    @AutoApprove       BIT             = 0,
    @UserId            BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @OldStatus TINYINT, @NewStatus TINYINT, @ApprovedAt DATETIME2 (3), @Code CHAR (10), @FinalSlug VARCHAR (160);
    DECLARE @VariantCount INT = (SELECT COUNT(*) FROM @Variants);

    SET @Name = LTRIM(RTRIM(@Name));
    SET @Slug = LOWER(LTRIM(RTRIM(@Slug)));
    SET @HsnCode = NULLIF(LTRIM(RTRIM(@HsnCode)), '');

    -- ---- Header checks ----
    IF LEN(@Name) < 3
        THROW 53400, N'Catalog.ProductNameRequired|Enter a product name of at least 3 characters.', 1;
    IF LEN(@Slug) < 3 OR @Slug LIKE '%[^a-z0-9-]%'
        THROW 53400, N'Catalog.InvalidSlug|The product link can use lower-case letters, numbers and hyphens.', 1;
    IF @HsnCode IS NOT NULL AND (LEN(@HsnCode) NOT IN (4, 6, 8) OR @HsnCode LIKE '%[^0-9]%')
        THROW 53400, N'Catalog.InvalidHsn|The HSN code must be 4, 6 or 8 digits.', 1;
    IF @GstRate NOT IN (0, 0.25, 1.5, 3, 5, 12, 18, 28, 40)
        THROW 53400, N'Catalog.InvalidGstRate|Choose a valid GST rate.', 1;
    IF @ReturnPolicyDays > 30
        THROW 53400, N'Catalog.InvalidReturnDays|The return window can be at most 30 days.', 1;

    IF NOT EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [Id] = @CategoryId AND [IsActive] = 1)
        THROW 53400, N'Catalog.CategoryNotFound|Choose an active category.', 1;
    IF EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [ParentId] = @CategoryId)
        THROW 53400, N'Catalog.CategoryNotLeaf|Choose the most specific sub-category for this product.', 1;
    IF @BrandId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Brands] WHERE [Id] = @BrandId AND [IsActive] = 1)
        THROW 53400, N'Catalog.BrandNotFound|Choose an active brand, or leave the brand empty.', 1;

    -- ---- Variant checks ----
    IF @VariantCount = 0
        THROW 53400, N'Catalog.VariantRequired|Add at least one variant with a price.', 1;
    IF @VariantCount > 100
        THROW 53400, N'Catalog.TooManyVariants|A product can have at most 100 variants.', 1;
    IF NOT EXISTS (SELECT 1 FROM @Variants WHERE [IsActive] = 1)
        THROW 53400, N'Catalog.ActiveVariantRequired|At least one variant must be active.', 1;
    IF EXISTS (SELECT 1 FROM @Variants WHERE LEN(LTRIM(RTRIM([Sku]))) < 2 OR [Sku] LIKE '%[^A-Za-z0-9._/-]%')
        THROW 53400, N'Catalog.InvalidSku|SKUs can use letters, numbers and . _ / - (2 to 40 characters).', 1;
    IF EXISTS (SELECT UPPER([Sku]) FROM @Variants GROUP BY UPPER([Sku]) HAVING COUNT(*) > 1)
        THROW 53400, N'Catalog.DuplicateSku|Each variant needs its own SKU.', 1;
    IF EXISTS (SELECT 1 FROM @Variants WHERE [SellingPrice] <= 0 OR [Mrp] < [SellingPrice] OR [SellingPrice] > 10000000)
        THROW 53400, N'Catalog.InvalidPrice|The selling price must be more than 0 and not above the MRP.', 1;
    IF EXISTS (SELECT 1 FROM @Variants WHERE [WeightGrams] < 1 OR [WeightGrams] > 100000)
        THROW 53400, N'Catalog.InvalidWeight|Enter the packed weight in grams (1 to 100000).', 1;
    IF EXISTS (SELECT 1 FROM @Variants WHERE [LengthCm] <= 0 OR [BreadthCm] <= 0 OR [HeightCm] <= 0)
        THROW 53400, N'Catalog.InvalidDimensions|Package dimensions must be more than 0 cm.', 1;
    IF EXISTS (SELECT 1 FROM @VariantValues vv WHERE NOT EXISTS (SELECT 1 FROM @Variants v WHERE v.[RowKey] = vv.[RowKey]))
        THROW 53400, N'Catalog.InvalidVariantValue|A variant option does not belong to any variant.', 1;

    -- Effective attributes of the category (own + inherited).
    DECLARE @Effective TABLE ([AttributeId] INT PRIMARY KEY, [IsRequired] BIT, [IsVariantAxis] BIT, [SortOrder] INT);
    WITH [Up] AS
    (
        SELECT [Id], [ParentId], 0 AS [Distance] FROM [catalog].[Categories] WHERE [Id] = @CategoryId
        UNION ALL
        SELECT c.[Id], c.[ParentId], u.[Distance] + 1 FROM [catalog].[Categories] c JOIN [Up] u ON c.[Id] = u.[ParentId]
    ),
    [Ranked] AS
    (
        SELECT ca.[AttributeId], ca.[IsRequired], ca.[SortOrder], ROW_NUMBER() OVER (PARTITION BY ca.[AttributeId] ORDER BY u.[Distance]) AS [Rn]
        FROM [Up] u JOIN [catalog].[CategoryAttributes] ca ON ca.[CategoryId] = u.[Id]
    )
    INSERT INTO @Effective ([AttributeId], [IsRequired], [IsVariantAxis], [SortOrder])
    SELECT r.[AttributeId], r.[IsRequired], a.[IsVariantAxis], r.[SortOrder]
    FROM [Ranked] r JOIN [catalog].[Attributes] a ON a.[Id] = r.[AttributeId]
    WHERE r.[Rn] = 1 AND a.[IsActive] = 1;

    -- Variant options: each value must exist, belong to a variant attribute of this category, one per attribute.
    DECLARE @VV TABLE ([RowKey] INT, [AttributeId] INT, [AttributeValueId] INT, [Value] NVARCHAR (60), [SortOrder] INT,
                       PRIMARY KEY ([RowKey], [AttributeId]));
    IF EXISTS (SELECT 1 FROM @VariantValues vv
               LEFT JOIN [catalog].[AttributeValues] av ON av.[Id] = vv.[AttributeValueId]
               LEFT JOIN @Effective e ON e.[AttributeId] = av.[AttributeId] AND e.[IsVariantAxis] = 1
               WHERE av.[Id] IS NULL OR e.[AttributeId] IS NULL)
        THROW 53400, N'Catalog.InvalidVariantValue|A variant option is not available for this category.', 1;
    IF EXISTS (SELECT 1 FROM @VariantValues vv JOIN [catalog].[AttributeValues] av ON av.[Id] = vv.[AttributeValueId]
               GROUP BY vv.[RowKey], av.[AttributeId] HAVING COUNT(*) > 1)
        THROW 53400, N'Catalog.DuplicateVariantAttribute|A variant can have only one value per option (e.g. one colour).', 1;

    INSERT INTO @VV ([RowKey], [AttributeId], [AttributeValueId], [Value], [SortOrder])
    SELECT vv.[RowKey], av.[AttributeId], av.[Id], av.[Value], e.[SortOrder] * 1000 + ISNULL(a.[SortOrder], 0)
    FROM @VariantValues vv
    JOIN [catalog].[AttributeValues] av ON av.[Id] = vv.[AttributeValueId]
    JOIN [catalog].[Attributes] a ON a.[Id] = av.[AttributeId]
    JOIN @Effective e ON e.[AttributeId] = av.[AttributeId];

    -- Every variant uses the same set of options, and no two variants have the same combination.
    IF EXISTS (
        SELECT 1 FROM @Variants v
        WHERE (SELECT COUNT(*) FROM @VV x WHERE x.[RowKey] = v.[RowKey]) <> (SELECT COUNT(DISTINCT [AttributeId]) FROM @VV)
           OR EXISTS (SELECT 1 FROM (SELECT DISTINCT [AttributeId] FROM @VV) d
                      WHERE NOT EXISTS (SELECT 1 FROM @VV x WHERE x.[RowKey] = v.[RowKey] AND x.[AttributeId] = d.[AttributeId])))
        THROW 53400, N'Catalog.InconsistentVariants|Every variant must have a value for the same options (for example colour and size).', 1;
    IF @VariantCount > 1 AND NOT EXISTS (SELECT 1 FROM @VV)
        THROW 53400, N'Catalog.VariantOptionsRequired|With more than one variant, pick the options (colour, size ...) that tell them apart.', 1;
    IF EXISTS (
        SELECT k FROM (
            SELECT v.[RowKey], STRING_AGG(CAST(x.[AttributeValueId] AS VARCHAR (MAX)), ',') WITHIN GROUP (ORDER BY x.[AttributeId]) AS k
            FROM @Variants v JOIN @VV x ON x.[RowKey] = v.[RowKey]
            GROUP BY v.[RowKey]) c
        GROUP BY k HAVING COUNT(*) > 1)
        THROW 53400, N'Catalog.DuplicateVariant|Two variants have the same options.', 1;
    IF EXISTS (SELECT 1 FROM @Effective e WHERE e.[IsVariantAxis] = 1 AND e.[IsRequired] = 1
               AND NOT EXISTS (SELECT 1 FROM @VV x WHERE x.[AttributeId] = e.[AttributeId]))
        THROW 53400, N'Catalog.RequiredVariantOption|This category requires a variant option that is missing (for example size).', 1;

    -- Product-level attribute values: must be a non-variant attribute of the category.
    IF EXISTS (SELECT 1 FROM @AttributeValueIds i
               LEFT JOIN [catalog].[AttributeValues] av ON av.[Id] = i.[Id]
               LEFT JOIN @Effective e ON e.[AttributeId] = av.[AttributeId] AND e.[IsVariantAxis] = 0
               WHERE av.[Id] IS NULL OR e.[AttributeId] IS NULL)
        THROW 53400, N'Catalog.InvalidAttributeValue|One of the product details is not available for this category.', 1;

    -- ---- Specs and highlights ----
    IF (SELECT COUNT(*) FROM @Specs) > 40
        THROW 53400, N'Catalog.TooManySpecs|Add at most 40 specifications.', 1;
    IF EXISTS (SELECT 1 FROM @Specs WHERE LEN(LTRIM(RTRIM([Label]))) = 0 OR LEN([Label]) > 60 OR LEN(LTRIM(RTRIM(ISNULL([Value], N'')))) = 0)
        THROW 53400, N'Catalog.InvalidSpec|Each specification needs a name (up to 60 characters) and a value.', 1;
    IF (SELECT COUNT(*) FROM @Highlights) > 10
        THROW 53400, N'Catalog.TooManyHighlights|Add at most 10 highlights.', 1;
    IF EXISTS (SELECT 1 FROM @Highlights WHERE LEN(LTRIM(RTRIM([Label]))) = 0)
        THROW 53400, N'Catalog.InvalidHighlight|Highlights cannot be empty.', 1;

    BEGIN TRAN;

    IF @ProductId IS NOT NULL
    BEGIN
        SELECT @OldStatus = [Status], @ApprovedAt = [ApprovedAt], @Code = [ProductCode], @FinalSlug = [Slug]
        FROM [catalog].[Products] WITH (UPDLOCK, HOLDLOCK)
        WHERE [Id] = @ProductId AND [SellerId] = @SellerId AND [IsDeleted] = 0;

        IF @OldStatus IS NULL
            THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
        IF @RowVer IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Id] = @ProductId AND [RowVer] = @RowVer)
            THROW 53409, N'Catalog.ProductChanged|This product was changed in another window. Reload and try again.', 1;
        IF EXISTS (SELECT 1 FROM @Variants v WHERE v.[Id] IS NOT NULL
                   AND NOT EXISTS (SELECT 1 FROM [catalog].[ProductVariants] pv WHERE pv.[Id] = v.[Id] AND pv.[ProductId] = @ProductId AND pv.[IsDeleted] = 0))
            THROW 53400, N'Catalog.VariantNotFound|One of the variants does not belong to this product.', 1;
    END

    -- SKUs must be unique across the seller's other products.
    IF EXISTS (SELECT 1 FROM @Variants v
               JOIN [catalog].[ProductVariants] pv ON pv.[SellerId] = @SellerId AND pv.[Sku] = v.[Sku] AND pv.[IsDeleted] = 0
               WHERE pv.[ProductId] <> ISNULL(@ProductId, 0))
        THROW 53409, N'Catalog.SkuTaken|One of the SKUs is already used by another of your products.', 1;

    -- Slug: free until first approval. On a clash, add the product code's last characters (and retry with more).
    IF @ProductId IS NULL OR @ApprovedAt IS NULL
    BEGIN
        IF @ProductId IS NULL
        BEGIN
            DECLARE @Alphabet CHAR (32) = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ', @Bytes VARBINARY (8), @i INT, @NewCode VARCHAR (10);
            WHILE 1 = 1
            BEGIN
                SET @Bytes = CRYPT_GEN_RANDOM(8);
                SET @NewCode = 'VP';
                SET @i = 1;
                WHILE @i <= 8
                BEGIN
                    SET @NewCode = @NewCode + SUBSTRING(@Alphabet, CAST(SUBSTRING(@Bytes, @i, 1) AS INT) % 32 + 1, 1);
                    SET @i = @i + 1;
                END
                IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [ProductCode] = @NewCode) BREAK;
            END
            SET @Code = @NewCode;
        END

        SET @FinalSlug = LEFT(@Slug, 160);
        IF EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = @FinalSlug AND [Id] <> ISNULL(@ProductId, 0))
            SET @FinalSlug = LEFT(@Slug, 149) + '-' + LOWER(RIGHT(@Code, 4));
        IF EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = @FinalSlug AND [Id] <> ISNULL(@ProductId, 0))
            SET @FinalSlug = LEFT(@Slug, 149) + '-' + LOWER(RIGHT(@Code, 8));
    END

    SET @NewStatus = CASE
        WHEN @ProductId IS NULL THEN 1
        WHEN @OldStatus = 3 THEN CASE WHEN @AutoApprove = 1 THEN 3 ELSE 2 END
        WHEN @OldStatus = 4 THEN 1
        WHEN @OldStatus = 6 THEN CASE WHEN @AutoApprove = 1 THEN 6 ELSE 1 END
        ELSE @OldStatus END;

    IF @ProductId IS NULL
    BEGIN
        INSERT INTO [catalog].[Products]
            ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode],
             [GstRate], [Status], [ReturnPolicyDays], [IsCodAllowed], [ImageNote], [CreatedAt], [CreatedBy])
        VALUES
            (@Code, @SellerId, @CategoryId, @BrandId, @Name, @FinalSlug, NULLIF(LTRIM(RTRIM(@ShortDescription)), N''),
             NULLIF(LTRIM(RTRIM(@Description)), N''), @HsnCode, @GstRate, 1, @ReturnPolicyDays, @IsCodAllowed,
             NULLIF(LTRIM(RTRIM(@ImageNote)), N''), @Now, @UserId);
        SET @ProductId = SCOPE_IDENTITY();

        INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
        VALUES (@ProductId, NULL, 1, N'Product created.', @UserId, @Now);
    END
    ELSE
    BEGIN
        UPDATE [catalog].[Products]
        SET [CategoryId] = @CategoryId, [BrandId] = @BrandId, [Name] = @Name, [Slug] = @FinalSlug,
            [ShortDescription] = NULLIF(LTRIM(RTRIM(@ShortDescription)), N''), [Description] = NULLIF(LTRIM(RTRIM(@Description)), N''),
            [HsnCode] = @HsnCode, [GstRate] = @GstRate, [ReturnPolicyDays] = @ReturnPolicyDays, [IsCodAllowed] = @IsCodAllowed,
            [ImageNote] = NULLIF(LTRIM(RTRIM(@ImageNote)), N''), [Status] = @NewStatus,
            [SubmittedAt] = CASE WHEN @NewStatus = 2 AND @OldStatus <> 2 THEN @Now ELSE [SubmittedAt] END,
            [UpdatedAt] = @Now, [UpdatedBy] = @UserId
        WHERE [Id] = @ProductId;

        IF @NewStatus <> @OldStatus
            INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
            VALUES (@ProductId, @OldStatus, @NewStatus,
                    CASE WHEN @NewStatus = 2 THEN N'Edited after approval; sent for review again.'
                         ELSE N'Edited by the seller; submit it for approval again.' END,
                    @UserId, @Now);
    END

    -- ---- Variants ----
    -- Soft-delete variants that are no longer in the list (first, so their SKUs are free for reuse).
    UPDATE pv
    SET [IsDeleted] = 1, [IsActive] = 0, [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    FROM [catalog].[ProductVariants] pv
    WHERE pv.[ProductId] = @ProductId AND pv.[IsDeleted] = 0
      AND NOT EXISTS (SELECT 1 FROM @Variants v WHERE v.[Id] = pv.[Id]);

    DECLARE @Map TABLE ([RowKey] INT PRIMARY KEY, [VariantId] BIGINT);

    MERGE [catalog].[ProductVariants] AS t
    USING (SELECT v.*, ROW_NUMBER() OVER (ORDER BY v.[RowKey]) AS [Ord] FROM @Variants v) AS s
    ON t.[Id] = s.[Id] AND t.[ProductId] = @ProductId
    WHEN MATCHED THEN UPDATE SET
        [Sku] = LTRIM(RTRIM(s.[Sku])), [Mrp] = s.[Mrp], [SellingPrice] = s.[SellingPrice], [WeightGrams] = s.[WeightGrams],
        [LengthCm] = s.[LengthCm], [BreadthCm] = s.[BreadthCm], [HeightCm] = s.[HeightCm], [IsActive] = s.[IsActive],
        [SortOrder] = s.[Ord], [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    WHEN NOT MATCHED BY TARGET THEN
        INSERT ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [LengthCm], [BreadthCm], [HeightCm],
                [IsActive], [SortOrder], [CreatedAt], [CreatedBy])
        VALUES (@ProductId, @SellerId, LTRIM(RTRIM(s.[Sku])), s.[Mrp], s.[SellingPrice], s.[WeightGrams], s.[LengthCm],
                s.[BreadthCm], s.[HeightCm], s.[IsActive], s.[Ord], @Now, @UserId)
    OUTPUT s.[RowKey], inserted.[Id] INTO @Map ([RowKey], [VariantId]);

    DELETE vav
    FROM [catalog].[VariantAttributeValues] vav
    JOIN [catalog].[ProductVariants] pv ON pv.[Id] = vav.[VariantId]
    WHERE pv.[ProductId] = @ProductId;

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT m.[VariantId], x.[AttributeId], x.[AttributeValueId]
    FROM @VV x JOIN @Map m ON m.[RowKey] = x.[RowKey];

    UPDATE pv
    SET [VariantText] = t.[Text]
    FROM [catalog].[ProductVariants] pv
    JOIN @Map m ON m.[VariantId] = pv.[Id]
    OUTER APPLY (SELECT STRING_AGG(x.[Value], N' / ') WITHIN GROUP (ORDER BY x.[SortOrder]) AS [Text]
                 FROM @VV x WHERE x.[RowKey] = m.[RowKey]) t;

    -- ---- Specs, highlights, product attribute values (replace) ----
    DELETE FROM [catalog].[ProductSpecs] WHERE [ProductId] = @ProductId;
    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    SELECT @ProductId, LTRIM(RTRIM([Label])), LTRIM(RTRIM([Value])), [Ordinal] FROM @Specs;

    DELETE FROM [catalog].[ProductHighlights] WHERE [ProductId] = @ProductId;
    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    SELECT @ProductId, LTRIM(RTRIM([Label])), [Ordinal] FROM @Highlights;

    DELETE FROM [catalog].[ProductAttributeValues] WHERE [ProductId] = @ProductId;
    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, av.[Id], av.[AttributeId]
    FROM @AttributeValueIds i JOIN [catalog].[AttributeValues] av ON av.[Id] = i.[Id];

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;

    COMMIT;

    SELECT p.[Id], p.[ProductCode], p.[Slug], p.[Status] FROM [catalog].[Products] p WHERE p.[Id] = @ProductId;
    SELECT [RowKey], [VariantId] FROM @Map ORDER BY [RowKey];
END
GO

-- Stored Procedures/catalog/usp_Product_Submit.sql
-- Seller sends a Draft (or edited Rejected) product for approval: Draft -> Pending, or straight to Live when
-- @AutoApprove = 1 (trusted sellers such as the official store). Checks the product is complete first:
-- at least one image, one active variant, and every required product detail of the category.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_Submit]
    @SellerId    BIGINT,
    @ProductId   BIGINT,
    @AutoApprove BIT = 0,
    @UserId      BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Status TINYINT, @CategoryId INT, @NewStatus TINYINT;

    BEGIN TRAN;

    SELECT @Status = [Status], @CategoryId = [CategoryId]
    FROM [catalog].[Products] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ProductId AND [SellerId] = @SellerId AND [IsDeleted] = 0;

    IF @Status IS NULL
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
    IF @Status NOT IN (1, 4)
        THROW 53409, N'Catalog.NotSubmittable|Only draft or rejected products can be sent for approval.', 1;
    IF NOT EXISTS (SELECT 1 FROM [catalog].[ProductImages] WHERE [ProductId] = @ProductId)
        THROW 53400, N'Catalog.ImageRequired|Add at least one product photo before sending it for approval.', 1;
    IF NOT EXISTS (SELECT 1 FROM [catalog].[ProductVariants] WHERE [ProductId] = @ProductId AND [IsDeleted] = 0 AND [IsActive] = 1)
        THROW 53400, N'Catalog.ActiveVariantRequired|At least one variant must be active.', 1;
    IF NOT EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [Id] = @CategoryId AND [IsActive] = 1)
        THROW 53400, N'Catalog.CategoryInactive|The product''s category is no longer available. Choose another category.', 1;

    -- Required non-variant details of the category (own + inherited).
    DECLARE @Required TABLE ([AttributeId] INT PRIMARY KEY);
    WITH [Up] AS
    (
        SELECT [Id], [ParentId], 0 AS [Distance] FROM [catalog].[Categories] WHERE [Id] = @CategoryId
        UNION ALL
        SELECT c.[Id], c.[ParentId], u.[Distance] + 1 FROM [catalog].[Categories] c JOIN [Up] u ON c.[Id] = u.[ParentId]
    ),
    [Ranked] AS
    (
        SELECT ca.[AttributeId], ca.[IsRequired], ROW_NUMBER() OVER (PARTITION BY ca.[AttributeId] ORDER BY u.[Distance]) AS [Rn]
        FROM [Up] u JOIN [catalog].[CategoryAttributes] ca ON ca.[CategoryId] = u.[Id]
    )
    INSERT INTO @Required ([AttributeId])
    SELECT r.[AttributeId]
    FROM [Ranked] r JOIN [catalog].[Attributes] a ON a.[Id] = r.[AttributeId]
    WHERE r.[Rn] = 1 AND r.[IsRequired] = 1 AND a.[IsActive] = 1 AND a.[IsVariantAxis] = 0;

    IF EXISTS (SELECT 1 FROM @Required r
               WHERE NOT EXISTS (SELECT 1 FROM [catalog].[ProductAttributeValues] pav WHERE pav.[ProductId] = @ProductId AND pav.[AttributeId] = r.[AttributeId]))
        THROW 53400, N'Catalog.RequiredDetailMissing|Fill in all required product details before sending it for approval.', 1;

    SET @NewStatus = CASE WHEN @AutoApprove = 1 THEN 3 ELSE 2 END;

    UPDATE [catalog].[Products]
    SET [Status] = @NewStatus, [SubmittedAt] = @Now, [ReviewNote] = NULL,
        [ApprovedAt] = CASE WHEN @NewStatus = 3 THEN @Now ELSE [ApprovedAt] END,
        [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    WHERE [Id] = @ProductId;

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, @Status, @NewStatus,
            CASE WHEN @NewStatus = 3 THEN N'Published (auto-approved seller).' ELSE N'Sent for approval.' END, @UserId, @Now);

    COMMIT;

    SELECT @ProductId AS [Id], @NewStatus AS [Status];
END
GO

-- Stored Procedures/catalog/usp_Product_ChangeStatus.sql
-- Moderation and seller visibility actions. @SellerId is set for seller actions (and restricts to their product),
-- NULL for admin actions. Allowed changes:
--   Admin:  Pending -> Live (approve), Pending -> Rejected (reason required), Live -> Disabled (reason required),
--           Disabled -> Live (reinstate).
--   Seller: Live -> Paused, Paused -> Live (only when the product was approved before), Pending -> Draft (withdraw).
-- @RowVer (optional) stops two admins acting on the same product at once.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_ChangeStatus]
    @ProductId BIGINT,
    @SellerId  BIGINT          = NULL,
    @ToStatus  TINYINT,
    @Reason    NVARCHAR (1000) = NULL,
    @RowVer    BINARY (8)      = NULL,
    @ByUserId  BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT, @ApprovedAt DATETIME2 (3), @OwnerSellerId BIGINT, @Allowed BIT = 0;

    SET @Reason = NULLIF(LTRIM(RTRIM(@Reason)), N'');

    BEGIN TRAN;

    SELECT @From = [Status], @ApprovedAt = [ApprovedAt], @OwnerSellerId = [SellerId]
    FROM [catalog].[Products] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ProductId AND [IsDeleted] = 0 AND (@SellerId IS NULL OR [SellerId] = @SellerId);

    IF @From IS NULL
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
    IF @RowVer IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Id] = @ProductId AND [RowVer] = @RowVer)
        THROW 53409, N'Catalog.ProductChanged|This product was changed meanwhile. Reload and try again.', 1;

    IF @SellerId IS NULL
        SET @Allowed = CASE
            WHEN @From = 2 AND @ToStatus IN (3, 4) THEN 1
            WHEN @From = 3 AND @ToStatus = 5 THEN 1
            WHEN @From = 5 AND @ToStatus = 3 THEN 1
            ELSE 0 END;
    ELSE
        SET @Allowed = CASE
            WHEN @From = 3 AND @ToStatus = 6 THEN 1
            WHEN @From = 6 AND @ToStatus = 3 AND @ApprovedAt IS NOT NULL THEN 1
            WHEN @From = 2 AND @ToStatus = 1 THEN 1
            ELSE 0 END;

    IF @Allowed = 0
        THROW 53409, N'Catalog.InvalidStatusChange|This action is not possible in the product''s current status.', 1;
    IF @ToStatus IN (4, 5) AND @Reason IS NULL
        THROW 53400, N'Catalog.ReasonRequired|Give a reason; the seller will see it.', 1;
    IF @ToStatus = 3 AND NOT EXISTS (SELECT 1 FROM [catalog].[ProductVariants] WHERE [ProductId] = @ProductId AND [IsDeleted] = 0 AND [IsActive] = 1)
        THROW 53400, N'Catalog.ActiveVariantRequired|The product has no active variant.', 1;

    UPDATE [catalog].[Products]
    SET [Status] = @ToStatus,
        [ReviewNote] = CASE WHEN @ToStatus IN (4, 5) THEN @Reason WHEN @ToStatus = 3 AND @SellerId IS NULL THEN NULL ELSE [ReviewNote] END,
        [ApprovedAt] = CASE WHEN @ToStatus = 3 AND @From = 2 THEN @Now ELSE [ApprovedAt] END,
        [UpdatedAt] = @Now, [UpdatedBy] = @ByUserId
    WHERE [Id] = @ProductId;

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, @From, @ToStatus, @Reason, @ByUserId, @Now);

    COMMIT;

    SELECT p.[Id], p.[ProductCode], p.[Name], p.[SellerId], @From AS [FromStatus], p.[Status] AS [ToStatus], p.[ReviewNote]
    FROM [catalog].[Products] p WHERE p.[Id] = @ProductId;
END
GO

-- Stored Procedures/catalog/usp_Product_Delete.sql
-- Seller deletes a product that is not live (pause it first). Soft delete: orders and stock history keep their rows.
-- The product's variants are soft-deleted too, so their SKUs can be reused.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_Delete]
    @SellerId  BIGINT,
    @ProductId BIGINT,
    @UserId    BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME(), @Status TINYINT;

    BEGIN TRAN;

    SELECT @Status = [Status]
    FROM [catalog].[Products] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ProductId AND [SellerId] = @SellerId AND [IsDeleted] = 0;

    IF @Status IS NULL
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
    IF @Status = 3
        THROW 53409, N'Catalog.ProductIsLive|Pause the product before deleting it.', 1;

    UPDATE [catalog].[Products]
    SET [IsDeleted] = 1, [DeletedAt] = @Now, [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    WHERE [Id] = @ProductId;

    UPDATE [catalog].[ProductVariants]
    SET [IsDeleted] = 1, [IsActive] = 0, [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    WHERE [ProductId] = @ProductId AND [IsDeleted] = 0;

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, @Status, @Status, N'Deleted by the seller.', @UserId, @Now);

    COMMIT;
END
GO

-- Stored Procedures/catalog/usp_Product_SetFeatured.sql
-- Admin marks a product as featured (shown in home page sections) or not.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_SetFeatured]
    @ProductId  BIGINT,
    @IsFeatured BIT,
    @UserId     BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [catalog].[Products]
    SET [IsFeatured] = @IsFeatured, [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId
    WHERE [Id] = @ProductId AND [IsDeleted] = 0;

    IF @@ROWCOUNT = 0
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
END
GO

-- Stored Procedures/catalog/usp_Variant_UpdatePrices.sql
-- Quick price change for a seller's variants (inventory screen). Does not send the product back for review.
CREATE OR ALTER PROCEDURE [catalog].[usp_Variant_UpdatePrices]
    @SellerId BIGINT,
    @Prices   [catalog].[VariantPriceTvp] READONLY,
    @UserId   BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF EXISTS (SELECT 1 FROM @Prices WHERE [SellingPrice] <= 0 OR [Mrp] < [SellingPrice] OR [SellingPrice] > 10000000)
        THROW 53400, N'Catalog.InvalidPrice|The selling price must be more than 0 and not above the MRP.', 1;
    IF EXISTS (SELECT 1 FROM @Prices x
               WHERE NOT EXISTS (SELECT 1 FROM [catalog].[ProductVariants] pv WHERE pv.[Id] = x.[VariantId] AND pv.[SellerId] = @SellerId AND pv.[IsDeleted] = 0))
        THROW 53404, N'Catalog.VariantNotFound|One of the variants was not found.', 1;

    DECLARE @Products TABLE ([ProductId] BIGINT PRIMARY KEY);

    BEGIN TRAN;

    UPDATE pv
    SET [Mrp] = x.[Mrp], [SellingPrice] = x.[SellingPrice], [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    FROM [catalog].[ProductVariants] pv
    JOIN @Prices x ON x.[VariantId] = pv.[Id]
    WHERE pv.[SellerId] = @SellerId
      AND (pv.[Mrp] <> x.[Mrp] OR pv.[SellingPrice] <> x.[SellingPrice]);

    INSERT INTO @Products ([ProductId])
    SELECT DISTINCT pv.[ProductId] FROM [catalog].[ProductVariants] pv JOIN @Prices x ON x.[VariantId] = pv.[Id];

    DECLARE @Pid BIGINT;
    DECLARE [cur] CURSOR LOCAL FAST_FORWARD FOR SELECT [ProductId] FROM @Products;
    OPEN [cur];
    FETCH NEXT FROM [cur] INTO @Pid;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @Pid;
        UPDATE [catalog].[Products] SET [UpdatedAt] = @Now, [UpdatedBy] = @UserId WHERE [Id] = @Pid;
        FETCH NEXT FROM [cur] INTO @Pid;
    END
    CLOSE [cur];
    DEALLOCATE [cur];

    COMMIT;
END
GO

-- Stored Procedures/catalog/usp_ProductImage_Add.sql
-- Adds a photo to a seller's product (at most 10). A new photo on a live product sends it back for review unless
-- @AutoApprove = 1. @AttributeValueId optionally ties the photo to a colour used by the product's variants.
CREATE OR ALTER PROCEDURE [catalog].[usp_ProductImage_Add]
    @SellerId         BIGINT,
    @ProductId        BIGINT,
    @FileKey          NVARCHAR (300) = NULL,
    @Url              NVARCHAR (500),
    @AltText          NVARCHAR (200) = NULL,
    @AttributeValueId INT            = NULL,
    @SizeBytes        BIGINT         = NULL,
    @AutoApprove      BIT            = 0,
    @UserId           BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME(), @Status TINYINT, @ImageId BIGINT;

    BEGIN TRAN;

    SELECT @Status = [Status]
    FROM [catalog].[Products] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ProductId AND [SellerId] = @SellerId AND [IsDeleted] = 0;

    IF @Status IS NULL
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
    IF (SELECT COUNT(*) FROM [catalog].[ProductImages] WHERE [ProductId] = @ProductId) >= 10
        THROW 53400, N'Catalog.TooManyImages|A product can have at most 10 photos.', 1;
    IF @AttributeValueId IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM [catalog].[VariantAttributeValues] vav
        JOIN [catalog].[ProductVariants] pv ON pv.[Id] = vav.[VariantId]
        WHERE pv.[ProductId] = @ProductId AND pv.[IsDeleted] = 0 AND vav.[AttributeValueId] = @AttributeValueId)
        THROW 53400, N'Catalog.InvalidImageOption|The photo can only be linked to an option this product''s variants use.', 1;

    INSERT INTO [catalog].[ProductImages] ([ProductId], [AttributeValueId], [FileKey], [Url], [AltText], [SizeBytes], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @AttributeValueId, @FileKey, @Url, NULLIF(LTRIM(RTRIM(@AltText)), N''), @SizeBytes,
            ISNULL((SELECT MAX([SortOrder]) + 1 FROM [catalog].[ProductImages] WHERE [ProductId] = @ProductId), 0), @Now, @UserId);
    SET @ImageId = SCOPE_IDENTITY();

    IF @Status = 3 AND @AutoApprove = 0
    BEGIN
        UPDATE [catalog].[Products] SET [Status] = 2, [SubmittedAt] = @Now WHERE [Id] = @ProductId;
        INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
        VALUES (@ProductId, 3, 2, N'New photo added; sent for review again.', @UserId, @Now);
    END

    UPDATE [catalog].[Products] SET [UpdatedAt] = @Now, [UpdatedBy] = @UserId WHERE [Id] = @ProductId;
    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;

    COMMIT;

    SELECT [Id], [ProductId], [AttributeValueId], [Url], [AltText], [SortOrder] FROM [catalog].[ProductImages] WHERE [Id] = @ImageId;
END
GO

-- Stored Procedures/catalog/usp_ProductImage_Delete.sql
-- Removes a photo from a seller's product and returns its FileKey (NULL for seeded images) so the file can be deleted.
-- A live or pending product must keep at least one photo.
CREATE OR ALTER PROCEDURE [catalog].[usp_ProductImage_Delete]
    @SellerId  BIGINT,
    @ProductId BIGINT,
    @ImageId   BIGINT,
    @UserId    BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Status TINYINT, @FileKey NVARCHAR (300);

    BEGIN TRAN;

    SELECT @Status = [Status]
    FROM [catalog].[Products] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ProductId AND [SellerId] = @SellerId AND [IsDeleted] = 0;

    IF @Status IS NULL
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
    IF NOT EXISTS (SELECT 1 FROM [catalog].[ProductImages] WHERE [Id] = @ImageId AND [ProductId] = @ProductId)
        THROW 53404, N'Catalog.ImageNotFound|Photo not found.', 1;
    IF @Status IN (2, 3) AND (SELECT COUNT(*) FROM [catalog].[ProductImages] WHERE [ProductId] = @ProductId) <= 1
        THROW 53409, N'Catalog.LastImage|A live or pending product needs at least one photo. Add another photo first.', 1;

    SELECT @FileKey = [FileKey] FROM [catalog].[ProductImages] WHERE [Id] = @ImageId;
    DELETE FROM [catalog].[ProductImages] WHERE [Id] = @ImageId;

    UPDATE [catalog].[Products] SET [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId WHERE [Id] = @ProductId;
    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;

    COMMIT;

    SELECT @FileKey AS [FileKey];
END
GO

-- Stored Procedures/catalog/usp_ProductImage_Reorder.sql
-- Sets the photo order of a seller's product. @ImageIds must list every photo once; Ordinal = new position.
-- The first photo becomes the primary image.
CREATE OR ALTER PROCEDURE [catalog].[usp_ProductImage_Reorder]
    @SellerId  BIGINT,
    @ProductId BIGINT,
    @ImageIds  [catalog].[IdListTvp] READONLY,
    @UserId    BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WITH (UPDLOCK, HOLDLOCK)
                   WHERE [Id] = @ProductId AND [SellerId] = @SellerId AND [IsDeleted] = 0)
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;

    IF (SELECT COUNT(*) FROM @ImageIds) <> (SELECT COUNT(*) FROM [catalog].[ProductImages] WHERE [ProductId] = @ProductId)
       OR EXISTS (SELECT 1 FROM @ImageIds i WHERE NOT EXISTS (SELECT 1 FROM [catalog].[ProductImages] pi WHERE pi.[Id] = i.[Id] AND pi.[ProductId] = @ProductId))
        THROW 53400, N'Catalog.InvalidImageOrder|Send every photo of the product exactly once.', 1;

    UPDATE pi
    SET [SortOrder] = i.[Ordinal]
    FROM [catalog].[ProductImages] pi
    JOIN @ImageIds i ON i.[Id] = pi.[Id];

    UPDATE [catalog].[Products] SET [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId WHERE [Id] = @ProductId;
    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;

    COMMIT;
END
GO

-- Stored Procedures/catalog/usp_Product_Get.sql
-- One product with everything needed to show or edit it. Look up by @ProductId or @Slug.
--   @PublicOnly = 1 (storefront): only a live product of an approved seller in an active category tree.
--   @SellerId set (seller panel): only that seller's product, any status.
--   Neither (admin): any non-deleted product.
-- Result sets: (1) product, (2) variants with stock, (3) variant option values, (4) images, (5) specs,
-- (6) highlights, (7) product attribute values, (8) status history (empty when @PublicOnly = 1).
-- Reads sellers.Sellers (store name, approval) and inventory.Stock (availability) for display: public catalogue read.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_Get]
    @ProductId  BIGINT        = NULL,
    @Slug       VARCHAR (160) = NULL,
    @SellerId   BIGINT        = NULL,
    @PublicOnly BIT           = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id BIGINT;

    SELECT @Id = p.[Id]
    FROM [catalog].[Products] p
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    WHERE p.[IsDeleted] = 0
      AND ((@ProductId IS NOT NULL AND p.[Id] = @ProductId) OR (@ProductId IS NULL AND p.[Slug] = LOWER(@Slug)))
      AND (@SellerId IS NULL OR p.[SellerId] = @SellerId)
      AND (@PublicOnly = 0 OR (p.[Status] = 3 AND s.[Status] = 5));

    -- Storefront: every category up the tree must be active.
    IF @Id IS NOT NULL AND @PublicOnly = 1
    BEGIN
        DECLARE @CategoryId INT = (SELECT [CategoryId] FROM [catalog].[Products] WHERE [Id] = @Id);
        WITH [Up] AS
        (
            SELECT [Id], [ParentId], [IsActive] FROM [catalog].[Categories] WHERE [Id] = @CategoryId
            UNION ALL
            SELECT c.[Id], c.[ParentId], c.[IsActive] FROM [catalog].[Categories] c JOIN [Up] u ON c.[Id] = u.[ParentId]
        )
        SELECT @Id = CASE WHEN EXISTS (SELECT 1 FROM [Up] WHERE [IsActive] = 0) THEN NULL ELSE @Id END;
    END

    SELECT
        p.[Id], p.[ProductCode], p.[SellerId], p.[CategoryId], p.[BrandId], p.[Name], p.[Slug], p.[ShortDescription],
        p.[Description], p.[HsnCode], p.[GstRate], p.[Status], p.[ReturnPolicyDays], p.[IsCodAllowed], p.[IsFeatured],
        p.[ImageNote], p.[AvgRating], p.[RatingCount], p.[MinPrice], p.[MinPriceMrp], p.[MaxDiscountPercent],
        p.[VariantCount], p.[DefaultVariantId], p.[PrimaryImageUrl], p.[ReviewNote], p.[SubmittedAt], p.[ApprovedAt],
        p.[CreatedAt], p.[UpdatedAt], p.[RowVer],
        c.[Name] AS [CategoryName], c.[Slug] AS [CategorySlug],
        b.[Name] AS [BrandName], b.[Slug] AS [BrandSlug],
        s.[StoreName] AS [SellerName], s.[Slug] AS [SellerSlug], s.[SellerCode], s.[IsOfficialStore], s.[Status] AS [SellerStatus]
    FROM [catalog].[Products] p
    JOIN [catalog].[Categories] c ON c.[Id] = p.[CategoryId]
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    LEFT JOIN [catalog].[Brands] b ON b.[Id] = p.[BrandId]
    WHERE p.[Id] = @Id;

    SELECT pv.[Id], pv.[Sku], pv.[VariantText], pv.[Mrp], pv.[SellingPrice], pv.[WeightGrams], pv.[LengthCm],
           pv.[BreadthCm], pv.[HeightCm], pv.[SortOrder], pv.[IsActive], pv.[RowVer],
           ISNULL(st.[OnHand], 0) AS [OnHand], ISNULL(st.[Reserved], 0) AS [Reserved], ISNULL(st.[Available], 0) AS [Available],
           ISNULL(st.[LowStockThreshold], 5) AS [LowStockThreshold]
    FROM [catalog].[ProductVariants] pv
    LEFT JOIN [inventory].[Stock] st ON st.[VariantId] = pv.[Id]
    WHERE pv.[ProductId] = @Id AND pv.[IsDeleted] = 0 AND (@PublicOnly = 0 OR pv.[IsActive] = 1)
    ORDER BY pv.[SortOrder], pv.[Id];

    SELECT vav.[VariantId], vav.[AttributeId], a.[Code] AS [AttributeCode], a.[Name] AS [AttributeName], a.[InputType],
           vav.[AttributeValueId], av.[Value], av.[ColourHex], a.[SortOrder] AS [AttributeSortOrder], av.[SortOrder] AS [ValueSortOrder]
    FROM [catalog].[VariantAttributeValues] vav
    JOIN [catalog].[ProductVariants] pv ON pv.[Id] = vav.[VariantId]
    JOIN [catalog].[Attributes] a ON a.[Id] = vav.[AttributeId]
    JOIN [catalog].[AttributeValues] av ON av.[Id] = vav.[AttributeValueId]
    WHERE pv.[ProductId] = @Id AND pv.[IsDeleted] = 0 AND (@PublicOnly = 0 OR pv.[IsActive] = 1)
    ORDER BY a.[SortOrder], av.[SortOrder];

    SELECT pi.[Id], pi.[AttributeValueId], pi.[Url], pi.[AltText], pi.[SortOrder]
    FROM [catalog].[ProductImages] pi
    WHERE pi.[ProductId] = @Id
    ORDER BY pi.[SortOrder], pi.[Id];

    SELECT ps.[Label], ps.[Value], ps.[SortOrder]
    FROM [catalog].[ProductSpecs] ps
    WHERE ps.[ProductId] = @Id
    ORDER BY ps.[SortOrder], ps.[Id];

    SELECT ph.[Text], ph.[SortOrder]
    FROM [catalog].[ProductHighlights] ph
    WHERE ph.[ProductId] = @Id
    ORDER BY ph.[SortOrder], ph.[Id];

    SELECT pav.[AttributeId], a.[Code] AS [AttributeCode], a.[Name] AS [AttributeName], pav.[AttributeValueId], av.[Value], av.[ColourHex]
    FROM [catalog].[ProductAttributeValues] pav
    JOIN [catalog].[Attributes] a ON a.[Id] = pav.[AttributeId]
    JOIN [catalog].[AttributeValues] av ON av.[Id] = pav.[AttributeValueId]
    WHERE pav.[ProductId] = @Id
    ORDER BY a.[SortOrder], av.[SortOrder];

    SELECT h.[FromStatus], h.[ToStatus], h.[Reason], h.[ByUserId], h.[At]
    FROM [catalog].[ProductStatusHistory] h
    WHERE h.[ProductId] = @Id AND @PublicOnly = 0
    ORDER BY h.[At] DESC, h.[Id] DESC;
END
GO

-- Stored Procedures/catalog/usp_Product_List.sql
-- Paged product list for the seller panel (@SellerId set) and the admin moderation screen (@SellerId NULL).
-- Filters: @Status, @CategoryId (direct), @Search (name, product code, SKU). @SortBy: updatedAt (default),
-- createdAt, submittedAt, name, price, stock. Two result sets: rows, then TotalCount.
-- Reads sellers.Sellers (store name) and inventory.Stock (total stock) for display.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_List]
    @SellerId   BIGINT         = NULL,
    @Status     TINYINT        = NULL,
    @CategoryId INT            = NULL,
    @Search     NVARCHAR (100) = NULL,
    @LowStock   BIT            = 0,
    @PageNumber INT            = 1,
    @PageSize   INT            = 20,
    @SortBy     VARCHAR (30)   = NULL,
    @SortDir    VARCHAR (4)    = 'desc'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Like NVARCHAR (210) = NULL;
    SET @Search = NULLIF(LTRIM(RTRIM(@Search)), N'');
    IF @Search IS NOT NULL
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(@Search, N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    SET @PageNumber = CASE WHEN @PageNumber < 1 THEN 1 ELSE @PageNumber END;
    SET @PageSize = CASE WHEN @PageSize < 1 THEN 20 WHEN @PageSize > 100 THEN 100 ELSE @PageSize END;
    SET @SortBy = ISNULL(@SortBy, 'updatedAt');
    SET @SortDir = CASE WHEN LOWER(@SortDir) = 'asc' THEN 'asc' ELSE 'desc' END;

    CREATE TABLE #Rows
    (
        [Id]         BIGINT PRIMARY KEY,
        [TotalStock] INT,
        [LowStock]   BIT
    );

    INSERT INTO #Rows ([Id], [TotalStock], [LowStock])
    SELECT p.[Id], ISNULL(st.[Total], 0), ISNULL(st.[AnyLow], 0)
    FROM [catalog].[Products] p
    OUTER APPLY
    (
        SELECT SUM(s.[Available]) AS [Total],
               MAX(CASE WHEN s.[Available] <= s.[LowStockThreshold] THEN 1 ELSE 0 END) AS [AnyLow]
        FROM [catalog].[ProductVariants] pv
        JOIN [inventory].[Stock] s ON s.[VariantId] = pv.[Id]
        WHERE pv.[ProductId] = p.[Id] AND pv.[IsDeleted] = 0 AND pv.[IsActive] = 1
    ) st
    WHERE p.[IsDeleted] = 0
      AND (@SellerId IS NULL OR p.[SellerId] = @SellerId)
      AND (@Status IS NULL OR p.[Status] = @Status)
      AND (@CategoryId IS NULL OR p.[CategoryId] = @CategoryId)
      AND (@Like IS NULL
           OR p.[Name] LIKE @Like
           OR p.[ProductCode] LIKE @Like
           OR EXISTS (SELECT 1 FROM [catalog].[ProductVariants] pv WHERE pv.[ProductId] = p.[Id] AND pv.[IsDeleted] = 0 AND pv.[Sku] LIKE @Like));

    IF @LowStock = 1
        DELETE FROM #Rows WHERE [LowStock] = 0;

    SELECT
        p.[Id], p.[ProductCode], p.[Name], p.[Slug], p.[Status], p.[SellerId], p.[CategoryId], p.[BrandId],
        p.[MinPrice], p.[MinPriceMrp], p.[MaxDiscountPercent], p.[VariantCount], p.[PrimaryImageUrl], p.[IsFeatured],
        p.[ReviewNote], p.[SubmittedAt], p.[ApprovedAt], p.[CreatedAt], p.[UpdatedAt], p.[RowVer],
        c.[Name] AS [CategoryName], b.[Name] AS [BrandName], s.[StoreName] AS [SellerName], s.[IsOfficialStore],
        r.[TotalStock], r.[LowStock]
    FROM #Rows r
    JOIN [catalog].[Products] p ON p.[Id] = r.[Id]
    JOIN [catalog].[Categories] c ON c.[Id] = p.[CategoryId]
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    LEFT JOIN [catalog].[Brands] b ON b.[Id] = p.[BrandId]
    ORDER BY
        CASE WHEN @SortBy = 'name'        AND @SortDir = 'asc'  THEN p.[Name] END ASC,
        CASE WHEN @SortBy = 'name'        AND @SortDir = 'desc' THEN p.[Name] END DESC,
        CASE WHEN @SortBy = 'price'       AND @SortDir = 'asc'  THEN p.[MinPrice] END ASC,
        CASE WHEN @SortBy = 'price'       AND @SortDir = 'desc' THEN p.[MinPrice] END DESC,
        CASE WHEN @SortBy = 'stock'       AND @SortDir = 'asc'  THEN r.[TotalStock] END ASC,
        CASE WHEN @SortBy = 'stock'       AND @SortDir = 'desc' THEN r.[TotalStock] END DESC,
        CASE WHEN @SortBy = 'createdAt'   AND @SortDir = 'asc'  THEN p.[CreatedAt] END ASC,
        CASE WHEN @SortBy = 'createdAt'   AND @SortDir = 'desc' THEN p.[CreatedAt] END DESC,
        CASE WHEN @SortBy = 'submittedAt' AND @SortDir = 'asc'  THEN p.[SubmittedAt] END ASC,
        CASE WHEN @SortBy = 'submittedAt' AND @SortDir = 'desc' THEN p.[SubmittedAt] END DESC,
        CASE WHEN @SortBy NOT IN ('name', 'price', 'stock', 'createdAt', 'submittedAt') AND @SortDir = 'asc'  THEN ISNULL(p.[UpdatedAt], p.[CreatedAt]) END ASC,
        CASE WHEN @SortBy NOT IN ('name', 'price', 'stock', 'createdAt', 'submittedAt') AND @SortDir = 'desc' THEN ISNULL(p.[UpdatedAt], p.[CreatedAt]) END DESC,
        p.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount] FROM #Rows;
END
GO

-- Stored Procedures/catalog/usp_Product_StatusCounts.sql
-- Number of products in each status (filter tabs). @SellerId NULL = all sellers (admin).
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_StatusCounts]
    @SellerId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT v.[Status], COUNT(p.[Id]) AS [Count]
    FROM (VALUES (1), (2), (3), (4), (5), (6)) AS v ([Status])
    LEFT JOIN [catalog].[Products] p ON p.[Status] = v.[Status] AND p.[IsDeleted] = 0 AND (@SellerId IS NULL OR p.[SellerId] = @SellerId)
    GROUP BY v.[Status]
    ORDER BY v.[Status];
END
GO

-- Stored Procedures/catalog/usp_Product_Search.sql
-- Storefront search and listing: live products of approved sellers in active categories.
-- Filters: @Search (every word must match the product's search text), @CategoryId (includes sub-categories),
--   @SellerId, @BrandIds, @AttributeValueIds (OR within one attribute, AND across attributes, e.g. (Red OR Blue) AND M),
--   @MinPrice / @MaxPrice (cheapest variant), @MinDiscount (%), @MinRating, @InStockOnly, @FeaturedOnly.
-- @SortBy: relevance (default with a search), newest (default otherwise), price_asc, price_desc, discount, rating.
-- Result sets: (1) page of products, (2) TotalCount, (3) category facet (direct sub-categories of @CategoryId, or top
--   level), (4) brand facet, (5) attribute value facet (filterable attributes), (6) price range.
-- Facet counts are taken over the search/category/seller scope before the other filters, so options do not vanish
-- while the shopper ticks them.
-- Reads sellers.Sellers (approval, store name) and inventory.Stock (availability): public catalogue read (see README).
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_Search]
    @Search            NVARCHAR (100)  = NULL,
    @CategoryId        INT             = NULL,
    @SellerId          BIGINT          = NULL,
    @BrandIds          [catalog].[IdListTvp] READONLY,
    @AttributeValueIds [catalog].[IdListTvp] READONLY,
    @MinPrice          DECIMAL (12, 2) = NULL,
    @MaxPrice          DECIMAL (12, 2) = NULL,
    @MinDiscount       TINYINT         = NULL,
    @MinRating         DECIMAL (3, 2)  = NULL,
    @InStockOnly       BIT             = 0,
    @FeaturedOnly      BIT             = 0,
    @PageNumber        INT             = 1,
    @PageSize          INT             = 24,
    @SortBy            VARCHAR (20)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @PageNumber = CASE WHEN @PageNumber < 1 THEN 1 ELSE @PageNumber END;
    SET @PageSize = CASE WHEN @PageSize < 1 THEN 24 WHEN @PageSize > 100 THEN 100 ELSE @PageSize END;
    SET @Search = NULLIF(LTRIM(RTRIM(@Search)), N'');
    SET @SortBy = CASE WHEN @SortBy IN ('relevance', 'newest', 'price_asc', 'price_desc', 'discount', 'rating') THEN @SortBy
                       WHEN @Search IS NOT NULL THEN 'relevance' ELSE 'newest' END;

    -- 1. Visible categories (active, with all parents active), and the requested subtree.
    CREATE TABLE #Cats ([Id] INT PRIMARY KEY, [InScope] BIT NOT NULL);

    WITH [Tree] AS
    (
        SELECT c.[Id], CAST(CASE WHEN @CategoryId IS NULL OR c.[Id] = @CategoryId THEN 1 ELSE 0 END AS BIT) AS [InScope]
        FROM [catalog].[Categories] c
        WHERE c.[ParentId] IS NULL AND c.[IsActive] = 1
        UNION ALL
        SELECT c.[Id], CAST(CASE WHEN t.[InScope] = 1 OR c.[Id] = @CategoryId THEN 1 ELSE 0 END AS BIT)
        FROM [catalog].[Categories] c
        JOIN [Tree] t ON t.[Id] = c.[ParentId]
        WHERE c.[IsActive] = 1
    )
    INSERT INTO #Cats ([Id], [InScope]) SELECT [Id], [InScope] FROM [Tree];

    -- 2. Search words (up to 8), escaped for LIKE. Simple English stemming so "sealer", "sealers" and "sealing"
    --    all match "seal": common endings are removed from words longer than 4 letters.
    DECLARE @Words TABLE ([Pattern] NVARCHAR (120) PRIMARY KEY);
    IF @Search IS NOT NULL
        INSERT INTO @Words ([Pattern])
        SELECT DISTINCT TOP (8) N'%' + REPLACE(REPLACE(REPLACE(s.[Stem], N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%'
        FROM STRING_SPLIT(REPLACE(REPLACE(@Search, N',', N' '), N'  ', N' '), N' ') w
        CROSS APPLY (SELECT LOWER(LTRIM(RTRIM(w.[value]))) AS [Word]) x
        CROSS APPLY (SELECT CASE
            WHEN LEN(x.[Word]) > 5 AND x.[Word] LIKE N'%ers' THEN LEFT(x.[Word], LEN(x.[Word]) - 3)
            WHEN LEN(x.[Word]) > 5 AND x.[Word] LIKE N'%ing' THEN LEFT(x.[Word], LEN(x.[Word]) - 3)
            WHEN LEN(x.[Word]) > 4 AND x.[Word] LIKE N'%er' THEN LEFT(x.[Word], LEN(x.[Word]) - 2)
            WHEN LEN(x.[Word]) > 4 AND x.[Word] LIKE N'%es' AND x.[Word] NOT LIKE N'%ses' THEN LEFT(x.[Word], LEN(x.[Word]) - 2)
            WHEN LEN(x.[Word]) > 3 AND x.[Word] LIKE N'%s' AND x.[Word] NOT LIKE N'%ss' THEN LEFT(x.[Word], LEN(x.[Word]) - 1)
            ELSE x.[Word] END AS [Stem]) s
        WHERE LEN(x.[Word]) > 0;

    DECLARE @WordCount INT = (SELECT COUNT(*) FROM @Words);
    DECLARE @NameLike NVARCHAR (210) = CASE WHEN @Search IS NULL THEN NULL
        ELSE N'%' + REPLACE(REPLACE(REPLACE(LOWER(@Search), N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%' END;

    -- 3. Scope: live products in visible categories, of approved sellers, matching every search word.
    CREATE TABLE #Scope
    (
        [Id]          BIGINT PRIMARY KEY,
        [CategoryId]  INT,
        [BrandId]     INT,
        [MinPrice]    DECIMAL (12, 2),
        [Discount]    TINYINT,
        [AvgRating]   DECIMAL (3, 2),
        [ApprovedAt]  DATETIME2 (3),
        [IsFeatured]  BIT,
        [Relevance]   INT,
        [InStock]     BIT
    );

    INSERT INTO #Scope ([Id], [CategoryId], [BrandId], [MinPrice], [Discount], [AvgRating], [ApprovedAt], [IsFeatured], [Relevance], [InStock])
    SELECT p.[Id], p.[CategoryId], p.[BrandId], p.[MinPrice], p.[MaxDiscountPercent], p.[AvgRating], p.[ApprovedAt], p.[IsFeatured],
           CASE WHEN @NameLike IS NULL THEN 0
                WHEN p.[Name] LIKE @NameLike THEN 3
                ELSE 1 END,
           0
    FROM [catalog].[Products] p
    JOIN #Cats c ON c.[Id] = p.[CategoryId] AND c.[InScope] = 1
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId] AND s.[Status] = 5
    WHERE p.[Status] = 3 AND p.[IsDeleted] = 0 AND p.[MinPrice] IS NOT NULL
      AND (@SellerId IS NULL OR p.[SellerId] = @SellerId)
      AND (@WordCount = 0 OR (SELECT COUNT(*) FROM @Words w WHERE p.[SearchText] LIKE w.[Pattern]) = @WordCount);

    UPDATE sc
    SET [InStock] = 1
    FROM #Scope sc
    WHERE EXISTS (SELECT 1 FROM [catalog].[ProductVariants] pv
                  JOIN [inventory].[Stock] st ON st.[VariantId] = pv.[Id]
                  WHERE pv.[ProductId] = sc.[Id] AND pv.[IsDeleted] = 0 AND pv.[IsActive] = 1 AND st.[Available] > 0);

    -- Attribute values of every product in scope (variant options of active variants + product details).
    CREATE TABLE #Pv ([ProductId] BIGINT, [AttributeId] INT, [AttributeValueId] INT, PRIMARY KEY ([ProductId], [AttributeValueId]));

    INSERT INTO #Pv ([ProductId], [AttributeId], [AttributeValueId])
    SELECT DISTINCT x.[ProductId], x.[AttributeId], x.[AttributeValueId]
    FROM
    (
        SELECT pv.[ProductId], vav.[AttributeId], vav.[AttributeValueId]
        FROM #Scope sc
        JOIN [catalog].[ProductVariants] pv ON pv.[ProductId] = sc.[Id] AND pv.[IsDeleted] = 0 AND pv.[IsActive] = 1
        JOIN [catalog].[VariantAttributeValues] vav ON vav.[VariantId] = pv.[Id]
        UNION ALL
        SELECT pav.[ProductId], pav.[AttributeId], pav.[AttributeValueId]
        FROM #Scope sc
        JOIN [catalog].[ProductAttributeValues] pav ON pav.[ProductId] = sc.[Id]
    ) x;

    -- 4. Apply the remaining filters.
    DECLARE @Selected TABLE ([AttributeId] INT, [AttributeValueId] INT PRIMARY KEY);
    INSERT INTO @Selected ([AttributeId], [AttributeValueId])
    SELECT av.[AttributeId], av.[Id] FROM @AttributeValueIds i JOIN [catalog].[AttributeValues] av ON av.[Id] = i.[Id];

    DECLARE @HasBrands BIT = CASE WHEN EXISTS (SELECT 1 FROM @BrandIds) THEN 1 ELSE 0 END;

    CREATE TABLE #Result ([Id] BIGINT PRIMARY KEY);

    INSERT INTO #Result ([Id])
    SELECT sc.[Id]
    FROM #Scope sc
    WHERE (@HasBrands = 0 OR sc.[BrandId] IN (SELECT [Id] FROM @BrandIds))
      AND (@MinPrice IS NULL OR sc.[MinPrice] >= @MinPrice)
      AND (@MaxPrice IS NULL OR sc.[MinPrice] <= @MaxPrice)
      AND (@MinDiscount IS NULL OR sc.[Discount] >= @MinDiscount)
      AND (@MinRating IS NULL OR sc.[AvgRating] >= @MinRating)
      AND (@InStockOnly = 0 OR sc.[InStock] = 1)
      AND (@FeaturedOnly = 0 OR sc.[IsFeatured] = 1)
      AND NOT EXISTS (
          SELECT 1 FROM (SELECT DISTINCT [AttributeId] FROM @Selected) g
          WHERE NOT EXISTS (SELECT 1 FROM #Pv pv JOIN @Selected s ON s.[AttributeValueId] = pv.[AttributeValueId]
                            WHERE pv.[ProductId] = sc.[Id] AND s.[AttributeId] = g.[AttributeId]));

    -- 5. Page of products.
    SELECT
        p.[Id], p.[ProductCode], p.[Slug], p.[Name], p.[ShortDescription], p.[CategoryId], c.[Name] AS [CategoryName],
        c.[Slug] AS [CategorySlug], p.[BrandId], b.[Name] AS [BrandName], p.[SellerId], s.[StoreName] AS [SellerName],
        s.[Slug] AS [SellerSlug], s.[IsOfficialStore], p.[MinPrice] AS [Price], p.[MinPriceMrp] AS [Mrp],
        p.[MaxDiscountPercent], p.[VariantCount], p.[DefaultVariantId], p.[PrimaryImageUrl], p.[ImageNote],
        p.[AvgRating], p.[RatingCount], p.[IsFeatured], sc.[InStock], p.[ApprovedAt]
    FROM #Result r
    JOIN #Scope sc ON sc.[Id] = r.[Id]
    JOIN [catalog].[Products] p ON p.[Id] = r.[Id]
    JOIN [catalog].[Categories] c ON c.[Id] = p.[CategoryId]
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    LEFT JOIN [catalog].[Brands] b ON b.[Id] = p.[BrandId]
    ORDER BY
        sc.[InStock] DESC,
        CASE WHEN @SortBy = 'relevance' THEN sc.[Relevance] END DESC,
        CASE WHEN @SortBy = 'price_asc' THEN sc.[MinPrice] END ASC,
        CASE WHEN @SortBy = 'price_desc' THEN sc.[MinPrice] END DESC,
        CASE WHEN @SortBy = 'discount' THEN sc.[Discount] END DESC,
        CASE WHEN @SortBy = 'rating' THEN sc.[AvgRating] END DESC,
        CASE WHEN @SortBy IN ('relevance', 'newest') THEN sc.[IsFeatured] END DESC,
        sc.[ApprovedAt] DESC,
        p.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount] FROM #Result;

    -- 6. Facets over the scope.
    -- Categories: the direct children of @CategoryId (or the top level), counting products in their subtrees.
    WITH [Child] AS
    (
        SELECT c.[Id] AS [FacetId], c.[Id]
        FROM [catalog].[Categories] c
        JOIN #Cats v ON v.[Id] = c.[Id]
        WHERE (@CategoryId IS NULL AND c.[ParentId] IS NULL) OR c.[ParentId] = @CategoryId
        UNION ALL
        SELECT ch.[FacetId], c.[Id]
        FROM [catalog].[Categories] c
        JOIN #Cats v ON v.[Id] = c.[Id]
        JOIN [Child] ch ON c.[ParentId] = ch.[Id]
    )
    SELECT c.[Id], c.[Name], c.[Slug], COUNT(sc.[Id]) AS [Count]
    FROM [Child] ch
    JOIN [catalog].[Categories] c ON c.[Id] = ch.[FacetId]
    LEFT JOIN #Scope sc ON sc.[CategoryId] = ch.[Id]
    GROUP BY c.[Id], c.[Name], c.[Slug], c.[SortOrder]
    HAVING COUNT(sc.[Id]) > 0
    ORDER BY c.[SortOrder], c.[Name];

    SELECT b.[Id], b.[Name], b.[Slug], COUNT(*) AS [Count]
    FROM #Scope sc
    JOIN [catalog].[Brands] b ON b.[Id] = sc.[BrandId]
    GROUP BY b.[Id], b.[Name], b.[Slug]
    ORDER BY COUNT(*) DESC, b.[Name];

    SELECT a.[Id] AS [AttributeId], a.[Code] AS [AttributeCode], a.[Name] AS [AttributeName], a.[InputType],
           av.[Id] AS [AttributeValueId], av.[Value], av.[ColourHex], COUNT(DISTINCT pv.[ProductId]) AS [Count]
    FROM #Pv pv
    JOIN [catalog].[Attributes] a ON a.[Id] = pv.[AttributeId] AND a.[IsFilterable] = 1 AND a.[IsActive] = 1
    JOIN [catalog].[AttributeValues] av ON av.[Id] = pv.[AttributeValueId]
    GROUP BY a.[Id], a.[Code], a.[Name], a.[InputType], a.[SortOrder], av.[Id], av.[Value], av.[ColourHex], av.[SortOrder]
    ORDER BY a.[SortOrder], a.[Name], av.[SortOrder], av.[Value];

    SELECT MIN([MinPrice]) AS [MinPrice], MAX([MinPrice]) AS [MaxPrice] FROM #Scope;
END
GO

-- Stored Procedures/catalog/usp_Variant_GetMany.sql
-- Current details of the given variants (for the cart and, later, checkout): price, stock and whether the variant can
-- be bought right now (live product of an approved seller, active variant). Unknown ids are simply not returned.
-- Reads sellers.Sellers and inventory.Stock: public catalogue read.
CREATE OR ALTER PROCEDURE [catalog].[usp_Variant_GetMany]
    @VariantIds [catalog].[IdListTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;

    SELECT pv.[Id] AS [VariantId], pv.[ProductId], pv.[Sku], pv.[VariantText], pv.[Mrp], pv.[SellingPrice], pv.[WeightGrams],
           p.[ProductCode], p.[Name] AS [ProductName], p.[Slug] AS [ProductSlug], p.[CategoryId], p.[IsCodAllowed],
           p.[ReturnPolicyDays], p.[GstRate], p.[HsnCode],
           ISNULL(img.[Url], p.[PrimaryImageUrl]) AS [ImageUrl],
           p.[SellerId], s.[StoreName] AS [SellerName], s.[Slug] AS [SellerSlug],
           ISNULL(st.[Available], 0) AS [Available],
           CAST(CASE WHEN p.[Status] = 3 AND p.[IsDeleted] = 0 AND s.[Status] = 5 AND pv.[IsActive] = 1 AND pv.[IsDeleted] = 0
                     THEN 1 ELSE 0 END AS BIT) AS [IsPurchasable]
    FROM @VariantIds i
    JOIN [catalog].[ProductVariants] pv ON pv.[Id] = i.[Id]
    JOIN [catalog].[Products] p ON p.[Id] = pv.[ProductId]
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    LEFT JOIN [inventory].[Stock] st ON st.[VariantId] = pv.[Id]
    OUTER APPLY
    (
        -- A photo for the variant's colour, if there is one.
        SELECT TOP (1) pi.[Url]
        FROM [catalog].[ProductImages] pi
        JOIN [catalog].[VariantAttributeValues] vav ON vav.[VariantId] = pv.[Id] AND vav.[AttributeValueId] = pi.[AttributeValueId]
        WHERE pi.[ProductId] = p.[Id]
        ORDER BY pi.[SortOrder], pi.[Id]
    ) img
    ORDER BY i.[Ordinal];
END
GO

-- Stored Procedures/inventory/usp_Stock_Set.sql
-- Sets absolute stock levels for a seller's variants and records a movement for every change.
-- @AllowCreate = 1 (product save) creates missing stock rows for new variants; the caller has just saved those
-- variants for @SellerId. @AllowCreate = 0 (bulk update) only updates rows the seller already owns.
-- @Reason: 1 = Initial, 2 = Restock, 3 = Adjustment. On-hand stock cannot go below what is reserved for checkouts.
CREATE OR ALTER PROCEDURE [inventory].[usp_Stock_Set]
    @SellerId    BIGINT,
    @Items       [inventory].[StockSetTvp] READONLY,
    @Reason      TINYINT        = 3,
    @Note        NVARCHAR (200) = NULL,
    @AllowCreate BIT            = 0,
    @ByUserId    BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF EXISTS (SELECT 1 FROM @Items WHERE [OnHand] < 0 OR [OnHand] > 1000000)
        THROW 55400, N'Inventory.InvalidQuantity|Stock must be between 0 and 1,000,000.', 1;
    IF EXISTS (SELECT 1 FROM @Items WHERE [LowStockThreshold] < 0 OR [LowStockThreshold] > 100000)
        THROW 55400, N'Inventory.InvalidThreshold|The low-stock alert level must be between 0 and 100,000.', 1;
    IF @Reason NOT IN (1, 2, 3)
        THROW 55400, N'Inventory.InvalidReason|Invalid stock change reason.', 1;

    BEGIN TRAN;

    IF EXISTS (SELECT 1 FROM @Items i JOIN [inventory].[Stock] s WITH (UPDLOCK, HOLDLOCK) ON s.[VariantId] = i.[VariantId]
               WHERE s.[SellerId] <> @SellerId)
        THROW 55404, N'Inventory.VariantNotFound|One of the variants was not found.', 1;
    IF @AllowCreate = 0 AND EXISTS (SELECT 1 FROM @Items i WHERE NOT EXISTS (SELECT 1 FROM [inventory].[Stock] s WHERE s.[VariantId] = i.[VariantId]))
        THROW 55404, N'Inventory.VariantNotFound|One of the variants was not found.', 1;
    IF EXISTS (SELECT 1 FROM @Items i JOIN [inventory].[Stock] s ON s.[VariantId] = i.[VariantId] WHERE i.[OnHand] < s.[Reserved])
        THROW 55409, N'Inventory.BelowReserved|Stock cannot be set below the quantity reserved by shoppers checking out right now.', 1;

    DECLARE @Changes TABLE ([VariantId] BIGINT PRIMARY KEY, [Delta] INT, [OnHandAfter] INT, [IsNew] BIT);

    INSERT INTO @Changes ([VariantId], [Delta], [OnHandAfter], [IsNew])
    SELECT i.[VariantId], i.[OnHand] - ISNULL(s.[OnHand], 0), i.[OnHand], CASE WHEN s.[VariantId] IS NULL THEN 1 ELSE 0 END
    FROM @Items i
    LEFT JOIN [inventory].[Stock] s ON s.[VariantId] = i.[VariantId];

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    SELECT i.[VariantId], @SellerId, i.[OnHand], 0, ISNULL(i.[LowStockThreshold], 5), @Now, @ByUserId
    FROM @Items i
    JOIN @Changes c ON c.[VariantId] = i.[VariantId] AND c.[IsNew] = 1;

    UPDATE s
    SET [OnHand] = i.[OnHand],
        [LowStockThreshold] = ISNULL(i.[LowStockThreshold], s.[LowStockThreshold]),
        [UpdatedAt] = @Now, [UpdatedBy] = @ByUserId
    FROM [inventory].[Stock] s
    JOIN @Items i ON i.[VariantId] = s.[VariantId]
    JOIN @Changes c ON c.[VariantId] = i.[VariantId] AND c.[IsNew] = 0
    WHERE s.[OnHand] <> i.[OnHand] OR (i.[LowStockThreshold] IS NOT NULL AND s.[LowStockThreshold] <> i.[LowStockThreshold]);

    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    SELECT c.[VariantId], c.[Delta], c.[OnHandAfter], CASE WHEN c.[IsNew] = 1 THEN 1 ELSE @Reason END,
           NULLIF(LTRIM(RTRIM(@Note)), N''), @ByUserId, @Now
    FROM @Changes c
    WHERE c.[Delta] <> 0 OR c.[IsNew] = 1;

    COMMIT;
END
GO

-- Stored Procedures/inventory/usp_Stock_List.sql
-- Paged stock list per variant: a seller's own (@SellerId) or every seller's (admin, @SellerId NULL).
-- Filters: @Search (product name, SKU, product code), @StockFilter: 'low' (at or below the alert level), 'out' (none
-- available), NULL = all. @SortBy: available (default), name, sku, updatedAt. Two result sets: rows, then TotalCount.
-- Reads catalog (names, prices, status) and sellers (store name) for display.
CREATE OR ALTER PROCEDURE [inventory].[usp_Stock_List]
    @SellerId    BIGINT         = NULL,
    @Search      NVARCHAR (100) = NULL,
    @StockFilter VARCHAR (10)   = NULL,
    @PageNumber  INT            = 1,
    @PageSize    INT            = 50,
    @SortBy      VARCHAR (30)   = NULL,
    @SortDir     VARCHAR (4)    = 'asc'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Like NVARCHAR (210) = NULL;
    SET @Search = NULLIF(LTRIM(RTRIM(@Search)), N'');
    IF @Search IS NOT NULL
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(@Search, N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    SET @PageNumber = CASE WHEN @PageNumber < 1 THEN 1 ELSE @PageNumber END;
    SET @PageSize = CASE WHEN @PageSize < 1 THEN 50 WHEN @PageSize > 200 THEN 200 ELSE @PageSize END;
    SET @SortBy = ISNULL(@SortBy, 'available');
    SET @SortDir = CASE WHEN LOWER(@SortDir) = 'desc' THEN 'desc' ELSE 'asc' END;

    CREATE TABLE #Ids ([VariantId] BIGINT PRIMARY KEY);

    INSERT INTO #Ids ([VariantId])
    SELECT s.[VariantId]
    FROM [inventory].[Stock] s
    JOIN [catalog].[ProductVariants] pv ON pv.[Id] = s.[VariantId] AND pv.[IsDeleted] = 0
    JOIN [catalog].[Products] p ON p.[Id] = pv.[ProductId] AND p.[IsDeleted] = 0
    WHERE (@SellerId IS NULL OR s.[SellerId] = @SellerId)
      AND (@StockFilter IS NULL
           OR (@StockFilter = 'low' AND s.[Available] <= s.[LowStockThreshold])
           OR (@StockFilter = 'out' AND s.[Available] <= 0))
      AND (@Like IS NULL OR p.[Name] LIKE @Like OR pv.[Sku] LIKE @Like OR p.[ProductCode] LIKE @Like);

    SELECT s.[VariantId], pv.[ProductId], p.[ProductCode], p.[Name] AS [ProductName], p.[Status] AS [ProductStatus],
           p.[PrimaryImageUrl], pv.[Sku], pv.[VariantText], pv.[Mrp], pv.[SellingPrice], pv.[IsActive],
           s.[SellerId], sl.[StoreName] AS [SellerName],
           s.[OnHand], s.[Reserved], s.[Available], s.[LowStockThreshold], s.[UpdatedAt], s.[RowVer]
    FROM #Ids i
    JOIN [inventory].[Stock] s ON s.[VariantId] = i.[VariantId]
    JOIN [catalog].[ProductVariants] pv ON pv.[Id] = s.[VariantId]
    JOIN [catalog].[Products] p ON p.[Id] = pv.[ProductId]
    JOIN [sellers].[Sellers] sl ON sl.[Id] = s.[SellerId]
    ORDER BY
        CASE WHEN @SortBy = 'name'      AND @SortDir = 'asc'  THEN p.[Name] END ASC,
        CASE WHEN @SortBy = 'name'      AND @SortDir = 'desc' THEN p.[Name] END DESC,
        CASE WHEN @SortBy = 'sku'       AND @SortDir = 'asc'  THEN pv.[Sku] END ASC,
        CASE WHEN @SortBy = 'sku'       AND @SortDir = 'desc' THEN pv.[Sku] END DESC,
        CASE WHEN @SortBy = 'updatedAt' AND @SortDir = 'asc'  THEN s.[UpdatedAt] END ASC,
        CASE WHEN @SortBy = 'updatedAt' AND @SortDir = 'desc' THEN s.[UpdatedAt] END DESC,
        CASE WHEN @SortBy NOT IN ('name', 'sku', 'updatedAt') AND @SortDir = 'asc'  THEN s.[Available] END ASC,
        CASE WHEN @SortBy NOT IN ('name', 'sku', 'updatedAt') AND @SortDir = 'desc' THEN s.[Available] END DESC,
        p.[Name], pv.[SortOrder]
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount] FROM #Ids;
END
GO

-- Stored Procedures/inventory/usp_Stock_Summary.sql
-- Stock counts for a seller's dashboard (or all sellers when @SellerId is NULL): variants tracked, low and out of stock.
CREATE OR ALTER PROCEDURE [inventory].[usp_Stock_Summary]
    @SellerId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT COUNT(*) AS [VariantCount],
           ISNULL(SUM(CASE WHEN s.[Available] > 0 AND s.[Available] <= s.[LowStockThreshold] THEN 1 ELSE 0 END), 0) AS [LowStockCount],
           ISNULL(SUM(CASE WHEN s.[Available] <= 0 THEN 1 ELSE 0 END), 0) AS [OutOfStockCount],
           ISNULL(SUM(s.[Available]), 0) AS [UnitsAvailable]
    FROM [inventory].[Stock] s
    WHERE @SellerId IS NULL OR s.[SellerId] = @SellerId;
END
GO

-- Stored Procedures/sellers/usp_SellerStore_Save.sql
-- Saves the Store profile step (6): store name, public link (slug), description, support contacts and the
-- categories the seller wants to sell in (@CategorySlugs = comma-separated slugs, 1 to 10).
-- Phase 3: each slug must be an active top-level category in catalog.Categories (read only, to resolve CategoryId).
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerStore_Save]
    @SellerId      BIGINT,
    @StoreName     NVARCHAR (100),
    @Slug          VARCHAR (120),
    @Description   NVARCHAR (2000) = NULL,
    @SupportEmail  NVARCHAR (256)  = NULL,
    @SupportPhone  VARCHAR (16)    = NULL,
    @CategorySlugs VARCHAR (2000),
    @UpdatedBy     BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Categories TABLE ([Slug] VARCHAR (120) PRIMARY KEY);

    SET @StoreName = LTRIM(RTRIM(@StoreName));
    SET @Slug = LOWER(LTRIM(RTRIM(@Slug)));

    IF LEN(@StoreName) < 3
        THROW 54400, N'Sellers.StoreNameRequired|Enter a store name of at least 3 characters.', 1;

    IF LEN(@Slug) < 3 OR @Slug LIKE '%[^a-z0-9-]%' OR @Slug LIKE '-%' OR @Slug LIKE '%-'
        THROW 54400, N'Sellers.InvalidSlug|The store link can use lower-case letters, numbers and hyphens (3 to 120 characters).', 1;

    INSERT INTO @Categories ([Slug])
    SELECT DISTINCT LOWER(LTRIM(RTRIM([value])))
    FROM STRING_SPLIT(@CategorySlugs, ',')
    WHERE LTRIM(RTRIM([value])) <> '';

    IF NOT EXISTS (SELECT 1 FROM @Categories)
        THROW 54400, N'Sellers.CategoriesRequired|Choose at least one category you want to sell in.', 1;

    IF (SELECT COUNT(*) FROM @Categories) > 10
        THROW 54400, N'Sellers.TooManyCategories|Choose up to 10 categories.', 1;

    IF EXISTS (SELECT 1 FROM @Categories x
               WHERE NOT EXISTS (SELECT 1 FROM [catalog].[Categories] c WHERE c.[Slug] = x.[Slug] AND c.[ParentId] IS NULL AND c.[IsActive] = 1))
        THROW 54400, N'Sellers.InvalidCategory|One of the selected categories is not available.', 1;

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    IF EXISTS (SELECT 1 FROM [sellers].[Sellers] WHERE [Slug] = @Slug AND [Id] <> @SellerId)
        THROW 54409, N'Sellers.SlugTaken|This store link is already taken. Try a different one.', 1;

    IF EXISTS (SELECT 1 FROM [sellers].[Sellers] WHERE [StoreName] = @StoreName AND [Id] <> @SellerId)
        THROW 54409, N'Sellers.StoreNameTaken|Another seller already uses this store name. Please choose another.', 1;

    UPDATE [sellers].[Sellers]
    SET [StoreName]    = @StoreName,
        [Slug]         = @Slug,
        [Description]  = NULLIF(LTRIM(RTRIM(@Description)), N''),
        [SupportEmail] = NULLIF(LTRIM(RTRIM(@SupportEmail)), N''),
        [SupportPhone] = NULLIF(@SupportPhone, ''),
        [UpdatedAt]    = @Now,
        [UpdatedBy]    = @UpdatedBy
    WHERE [Id] = @SellerId;

    DELETE FROM [sellers].[SellerCategories] WHERE [SellerId] = @SellerId;

    INSERT INTO [sellers].[SellerCategories] ([SellerId], [CategorySlug], [CategoryId], [CreatedAt])
    SELECT @SellerId, x.[Slug], c.[Id], @Now
    FROM @Categories x
    JOIN [catalog].[Categories] c ON c.[Slug] = x.[Slug];

    EXEC [sellers].[usp_SellerStep_Mark] @SellerId = @SellerId, @Step = 6;

    COMMIT;
END
GO

-- Stored Procedures/sellers/usp_Seller_GetPublic.sql
-- Public shop page of an approved seller, by slug. Returns nothing for any other status.
-- Reads people.Addresses / States for the pickup city (display only).
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_GetPublic]
    @Slug VARCHAR (120)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT s.[Id], s.[SellerCode], s.[StoreName], s.[Slug], s.[LogoUrl], s.[BannerUrl], s.[Description], s.[SupportEmail],
           s.[IsOfficialStore], s.[Rating], s.[ApprovedAt], a.[City], st.[Name] AS [StateName]
    FROM [sellers].[Sellers] s
    LEFT JOIN [sellers].[SellerAddresses] sa ON sa.[SellerId] = s.[Id] AND sa.[Type] = 2 AND sa.[IsDeleted] = 0
    LEFT JOIN [people].[Addresses] a ON a.[Id] = sa.[AddressId]
    LEFT JOIN [people].[States] st ON st.[Id] = a.[StateId]
    WHERE s.[Slug] = LOWER(LTRIM(RTRIM(@Slug))) AND s.[Status] = 5;

    SELECT sc.[CategorySlug], sc.[CategoryId]
    FROM [sellers].[SellerCategories] sc
    JOIN [sellers].[Sellers] s ON s.[Id] = sc.[SellerId]
    WHERE s.[Slug] = LOWER(LTRIM(RTRIM(@Slug))) AND s.[Status] = 5;
END
GO

-- Stored Procedures/sellers/usp_Seller_ListPublic.sql
-- Approved sellers for the storefront (home page shops, seller directory): official store first, then newest.
-- Reads people.Addresses / States for the city and catalog.Products for the live product count (display only).
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_ListPublic]
    @Top INT = 24
AS
BEGIN
    SET NOCOUNT ON;

    SET @Top = CASE WHEN @Top < 1 THEN 24 WHEN @Top > 100 THEN 100 ELSE @Top END;

    SELECT TOP (@Top)
        s.[Id], s.[SellerCode], s.[StoreName], s.[Slug], s.[LogoUrl], s.[Description], s.[IsOfficialStore], s.[Rating],
        s.[ApprovedAt], a.[City], st.[Name] AS [StateName],
        (SELECT COUNT(*) FROM [catalog].[Products] p WHERE p.[SellerId] = s.[Id] AND p.[Status] = 3 AND p.[IsDeleted] = 0) AS [LiveProductCount],
        (SELECT STRING_AGG(sc.[CategorySlug], ',') FROM [sellers].[SellerCategories] sc WHERE sc.[SellerId] = s.[Id]) AS [CategorySlugs]
    FROM [sellers].[Sellers] s
    LEFT JOIN [sellers].[SellerAddresses] sa ON sa.[SellerId] = s.[Id] AND sa.[Type] = 2 AND sa.[IsDeleted] = 0
    LEFT JOIN [people].[Addresses] a ON a.[Id] = sa.[AddressId]
    LEFT JOIN [people].[States] st ON st.[Id] = a.[StateId]
    WHERE s.[Status] = 5
    ORDER BY s.[IsOfficialStore] DESC, s.[ApprovedAt] DESC, s.[Id] DESC;
END
GO

PRINT N'--- Seed data ---';
GO

-- Seed/catalog.Categories_Attributes.sql
-- Seed: category tree, attributes and values, category-attribute mapping, and the VIENTo brand. Safe to re-run:
-- rows are matched on their slug / code and only inserted when missing, so admin edits are never overwritten.
-- The 12 top-level categories match the storefront demo; products are listed in the sub-categories.

-- ---- Top-level categories ----
INSERT INTO [catalog].[Categories] ([ParentId], [Name], [Slug], [Description], [IconKey], [ImageUrl], [Colour], [Depth], [SortOrder], [IsActive], [CommissionPercent], [DefaultHsnCode], [DefaultGstRate])
SELECT NULL, s.[Name], s.[Slug], s.[Description], s.[IconKey], s.[ImageUrl], s.[Colour], 0, s.[SortOrder], 1, s.[Commission], NULL, s.[Gst]
FROM (VALUES
    (N'Home Decoration',         'home-decor-gifts',      N'Hand-beaded cushion covers, placemats and table runners that bring warmth and festive sparkle to every room.', 'sparkles',     N'/images/products/decor-runner-gold-circles.jpeg', '#db2777', 1,  12.00, 5.00),
    (N'Power Tools',             'power-tools',           N'Sealing machines, air blowers, genuine spare parts and accessories for homes, shops and workshops.',          'wrench',       N'/images/products/sealer-blue-studio.jpeg',        '#ea580c', 2,  8.00,  18.00),
    (N'Home & Kitchen',          'home-kitchen',          N'Handcrafted dinnerware and everyday kitchen essentials for modern Indian homes.',                             'cooking-pot',  N'/images/products/kitchen-thali-set.jpeg',         '#ca8a04', 3,  10.00, 18.00),
    (N'Women Ethnic',            'women-ethnic',          N'Sarees, kurtis, suits and dupattas from trusted sellers across India.',                                       'shirt',        NULL, '#e11d48', 4,  15.00, 5.00),
    (N'Women Western',           'women-western',         N'Tops, dresses, jeans and co-ord sets for everyday style.',                                                    'shopping-bag', NULL, '#9333ea', 5,  15.00, 5.00),
    (N'Men',                     'men',                   N'Shirts, t-shirts, kurtas and everyday essentials for men.',                                                   'shirt',        NULL, '#2563eb', 6,  15.00, 5.00),
    (N'Kids & Toys',             'kids-toys',             N'Clothing, toys and baby care for little ones.',                                                               'baby',         NULL, '#0891b2', 7,  12.00, 5.00),
    (N'Beauty & Health',         'beauty-health',         N'Skincare, makeup, haircare and wellness products.',                                                           'heart-pulse',  NULL, '#c026d3', 8,  12.00, 18.00),
    (N'Jewellery & Accessories', 'jewellery-accessories', N'Fashion jewellery, watches, bags and accessories.',                                                           'gem',          NULL, '#d97706', 9,  15.00, 3.00),
    (N'Bags & Footwear',         'footwear',              N'Sandals, sneakers, handbags and travel bags.',                                                                'footprints',   NULL, '#16a34a', 10, 12.00, 5.00),
    (N'Electronics',             'electronics',           N'Mobile accessories, audio, smart gadgets and appliances.',                                                    'smartphone',   NULL, '#4f46e5', 11, 6.00,  18.00),
    (N'Sports & Fitness',        'sports-fitness',        N'Gym gear, yoga mats, sportswear and outdoor equipment.',                                                      'dumbbell',     NULL, '#059669', 12, 10.00, 18.00)
) AS s ([Name], [Slug], [Description], [IconKey], [ImageUrl], [Colour], [SortOrder], [Commission], [Gst])
WHERE NOT EXISTS (SELECT 1 FROM [catalog].[Categories] c WHERE c.[Slug] = s.[Slug]);
GO

-- ---- Sub-categories (level 2) ----
INSERT INTO [catalog].[Categories] ([ParentId], [Name], [Slug], [Description], [IconKey], [Colour], [Depth], [SortOrder], [IsActive])
SELECT p.[Id], s.[Name], s.[Slug], s.[Description], p.[IconKey], p.[Colour], 1, s.[SortOrder], 1
FROM (VALUES
    ('home-decor-gifts',      N'Cushion Covers',             'cushion-covers',      N'Hand-beaded and embroidered cushion covers.', 1),
    ('home-decor-gifts',      N'Placemats & Table Runners',  'table-linen',         N'Beaded placemats, table runners and table sets.', 2),
    ('home-decor-gifts',      N'Festive Decor & Gifts',      'festive-decor',       N'Decorations and gift sets for every festival.', 3),
    ('power-tools',           N'Sealing Machines',           'sealing-machines',    N'Hand, impulse and continuous band sealers.', 1),
    ('power-tools',           N'Spare Parts & Accessories',  'tool-spares',         N'Heating elements, Teflon tape and accessory kits.', 2),
    ('power-tools',           N'Air Blowers',                'air-blowers',         N'Electric air blowers for cleaning and drying.', 3),
    ('home-kitchen',          N'Dinnerware',                 'dinnerware',          N'Thali sets, plates and bowls.', 1),
    ('home-kitchen',          N'Kitchen Tools & Storage',    'kitchen-tools',       N'Everyday kitchen tools and storage.', 2),
    ('women-ethnic',          N'Sarees',                     'sarees',              N'Silk, cotton and printed sarees.', 1),
    ('women-ethnic',          N'Kurtis & Suits',             'kurtis-suits',        N'Kurtis, kurta sets and salwar suits.', 2),
    ('women-ethnic',          N'Dupattas',                   'dupattas',            N'Bandhej, printed and embroidered dupattas.', 3),
    ('women-western',         N'Tops & Dresses',             'tops-dresses',        N'Tops, tunics and dresses.', 1),
    ('women-western',         N'Jeans & Trousers',           'jeans-trousers',      N'Jeans, trousers and palazzos.', 2),
    ('men',                   N'Shirts',                     'men-shirts',          N'Casual and formal shirts.', 1),
    ('men',                   N'T-Shirts',                   'men-tshirts',         N'Round neck, polo and printed t-shirts.', 2),
    ('men',                   N'Kurtas & Ethnic Wear',       'men-ethnic',          N'Kurtas, kurta sets and Nehru jackets.', 3),
    ('kids-toys',             N'Kids Clothing',              'kids-clothing',       N'Clothing for babies and kids.', 1),
    ('kids-toys',             N'Toys & Games',               'toys-games',          N'Wooden toys, puzzles and games.', 2),
    ('beauty-health',         N'Skincare',                   'skincare',            N'Face, body and sun care.', 1),
    ('beauty-health',         N'Makeup',                     'makeup',              N'Lips, eyes and face makeup.', 2),
    ('beauty-health',         N'Haircare',                   'haircare',            N'Hair oils, shampoos and styling.', 3),
    ('jewellery-accessories', N'Fashion Jewellery',          'fashion-jewellery',   N'Earrings, necklaces, bangles and sets.', 1),
    ('jewellery-accessories', N'Watches',                    'watches',             N'Analog and digital watches.', 2),
    ('footwear',              N'Women Footwear',             'women-footwear',      N'Sandals, flats and heels.', 1),
    ('footwear',              N'Men Footwear',               'men-footwear',        N'Sneakers, sandals and formal shoes.', 2),
    ('footwear',              N'Handbags & Travel Bags',     'bags',                N'Handbags, backpacks and travel bags.', 3),
    ('electronics',           N'Mobile Accessories',         'mobile-accessories',  N'Chargers, cables, cases and power banks.', 1),
    ('electronics',           N'Audio',                      'audio',               N'Earphones, headphones and speakers.', 2),
    ('sports-fitness',        N'Gym & Fitness Equipment',    'fitness-equipment',   N'Dumbbells, bands and home gym gear.', 1),
    ('sports-fitness',        N'Yoga',                       'yoga',                N'Yoga mats, blocks and straps.', 2),
    ('sports-fitness',        N'Sportswear',                 'sportswear',          N'Track pants, t-shirts and shorts for sport.', 3)
) AS s ([ParentSlug], [Name], [Slug], [Description], [SortOrder])
JOIN [catalog].[Categories] p ON p.[Slug] = s.[ParentSlug]
WHERE NOT EXISTS (SELECT 1 FROM [catalog].[Categories] c WHERE c.[Slug] = s.[Slug]);
GO

-- ---- Attributes ----
INSERT INTO [catalog].[Attributes] ([Code], [Name], [InputType], [IsVariantAxis], [IsFilterable], [SortOrder], [IsActive])
SELECT s.[Code], s.[Name], s.[InputType], s.[IsVariantAxis], 1, s.[SortOrder], 1
FROM (VALUES
    ('colour',    N'Colour',    2, 1, 1),
    ('size',      N'Size',      1, 1, 2),
    ('shoe-size', N'Shoe size', 1, 1, 3),
    ('material',  N'Material',  1, 0, 4),
    ('occasion',  N'Occasion',  1, 0, 5)
) AS s ([Code], [Name], [InputType], [IsVariantAxis], [SortOrder])
WHERE NOT EXISTS (SELECT 1 FROM [catalog].[Attributes] a WHERE a.[Code] = s.[Code]);
GO

INSERT INTO [catalog].[AttributeValues] ([AttributeId], [Value], [Slug], [ColourHex], [SortOrder], [IsActive])
SELECT a.[Id], s.[Value], s.[Slug], s.[Hex], s.[SortOrder], 1
FROM (VALUES
    ('colour', N'Black', 'black', '#111827', 1),       ('colour', N'White', 'white', '#ffffff', 2),
    ('colour', N'Grey', 'grey', '#9ca3af', 3),         ('colour', N'Red', 'red', '#dc2626', 4),
    ('colour', N'Maroon', 'maroon', '#7f1d1d', 5),     ('colour', N'Pink', 'pink', '#ec4899', 6),
    ('colour', N'Coral', 'coral', '#f97362', 7),       ('colour', N'Orange', 'orange', '#f97316', 8),
    ('colour', N'Yellow', 'yellow', '#facc15', 9),     ('colour', N'Gold', 'gold', '#d4a017', 10),
    ('colour', N'Beige', 'beige', '#e7d8b8', 11),      ('colour', N'Ivory', 'ivory', '#fffaf0', 12),
    ('colour', N'Brown', 'brown', '#92400e', 13),      ('colour', N'Green', 'green', '#16a34a', 14),
    ('colour', N'Emerald', 'emerald', '#047857', 15),  ('colour', N'Blue', 'blue', '#2563eb', 16),
    ('colour', N'Royal Blue', 'royal-blue', '#1d4ed8', 17), ('colour', N'Navy', 'navy', '#1e3a8a', 18),
    ('colour', N'Purple', 'purple', '#7c3aed', 19),    ('colour', N'Silver', 'silver', '#c0c0c0', 20),
    ('colour', N'Multicolour', 'multicolour', '#a855f7', 21),
    ('size', N'XS', 'xs', NULL, 1), ('size', N'S', 's', NULL, 2), ('size', N'M', 'm', NULL, 3), ('size', N'L', 'l', NULL, 4),
    ('size', N'XL', 'xl', NULL, 5), ('size', N'XXL', 'xxl', NULL, 6), ('size', N'3XL', '3xl', NULL, 7),
    ('size', N'Free Size', 'free-size', NULL, 8),
    ('shoe-size', N'UK 3', 'uk-3', NULL, 1), ('shoe-size', N'UK 4', 'uk-4', NULL, 2), ('shoe-size', N'UK 5', 'uk-5', NULL, 3),
    ('shoe-size', N'UK 6', 'uk-6', NULL, 4), ('shoe-size', N'UK 7', 'uk-7', NULL, 5), ('shoe-size', N'UK 8', 'uk-8', NULL, 6),
    ('shoe-size', N'UK 9', 'uk-9', NULL, 7), ('shoe-size', N'UK 10', 'uk-10', NULL, 8), ('shoe-size', N'UK 11', 'uk-11', NULL, 9),
    ('material', N'Cotton', 'cotton', NULL, 1), ('material', N'Silk', 'silk', NULL, 2), ('material', N'Rayon', 'rayon', NULL, 3),
    ('material', N'Polyester', 'polyester', NULL, 4), ('material', N'Linen', 'linen', NULL, 5), ('material', N'Georgette', 'georgette', NULL, 6),
    ('material', N'Velvet', 'velvet', NULL, 7), ('material', N'Glass Beads', 'glass-beads', NULL, 8), ('material', N'Leather', 'leather', NULL, 9),
    ('material', N'Metal', 'metal', NULL, 10), ('material', N'Brass', 'brass', NULL, 11), ('material', N'Bronze Finish', 'bronze-finish', NULL, 12),
    ('material', N'Stainless Steel', 'stainless-steel', NULL, 13), ('material', N'Plastic', 'plastic', NULL, 14), ('material', N'Wood', 'wood', NULL, 15),
    ('occasion', N'Casual', 'casual', NULL, 1), ('occasion', N'Festive', 'festive', NULL, 2), ('occasion', N'Party', 'party', NULL, 3),
    ('occasion', N'Wedding', 'wedding', NULL, 4), ('occasion', N'Office', 'office', NULL, 5)
) AS s ([Code], [Value], [Slug], [Hex], [SortOrder])
JOIN [catalog].[Attributes] a ON a.[Code] = s.[Code]
WHERE NOT EXISTS (SELECT 1 FROM [catalog].[AttributeValues] v WHERE v.[AttributeId] = a.[Id] AND v.[Slug] = s.[Slug]);
GO

-- ---- Which attributes each top-level category uses (sub-categories inherit them) ----
INSERT INTO [catalog].[CategoryAttributes] ([CategoryId], [AttributeId], [IsRequired], [SortOrder])
SELECT c.[Id], a.[Id], s.[IsRequired], s.[SortOrder]
FROM (VALUES
    ('home-decor-gifts', 'colour', 0, 1), ('home-decor-gifts', 'material', 0, 2), ('home-decor-gifts', 'occasion', 0, 3),
    ('power-tools', 'colour', 0, 1),
    ('home-kitchen', 'colour', 0, 1), ('home-kitchen', 'material', 0, 2),
    ('women-ethnic', 'colour', 0, 1), ('women-ethnic', 'size', 0, 2), ('women-ethnic', 'material', 1, 3), ('women-ethnic', 'occasion', 0, 4),
    ('women-western', 'colour', 0, 1), ('women-western', 'size', 1, 2), ('women-western', 'material', 0, 3), ('women-western', 'occasion', 0, 4),
    ('men', 'colour', 0, 1), ('men', 'size', 1, 2), ('men', 'material', 0, 3), ('men', 'occasion', 0, 4),
    ('kids-toys', 'colour', 0, 1), ('kids-toys', 'size', 0, 2), ('kids-toys', 'material', 0, 3),
    ('beauty-health', 'colour', 0, 1),
    ('jewellery-accessories', 'colour', 0, 1), ('jewellery-accessories', 'material', 0, 2), ('jewellery-accessories', 'occasion', 0, 3),
    ('footwear', 'colour', 0, 1), ('footwear', 'shoe-size', 0, 2), ('footwear', 'material', 0, 3),
    ('electronics', 'colour', 0, 1),
    ('sports-fitness', 'colour', 0, 1), ('sports-fitness', 'size', 0, 2), ('sports-fitness', 'material', 0, 3)
) AS s ([CategorySlug], [Code], [IsRequired], [SortOrder])
JOIN [catalog].[Categories] c ON c.[Slug] = s.[CategorySlug]
JOIN [catalog].[Attributes] a ON a.[Code] = s.[Code]
WHERE NOT EXISTS (SELECT 1 FROM [catalog].[CategoryAttributes] x WHERE x.[CategoryId] = c.[Id] AND x.[AttributeId] = a.[Id]);
GO

-- ---- Brands ----
INSERT INTO [catalog].[Brands] ([Name], [Slug], [IsActive])
SELECT s.[Name], s.[Slug], 1
FROM (VALUES (N'VIENTo', 'viento')) AS s ([Name], [Slug])
WHERE NOT EXISTS (SELECT 1 FROM [catalog].[Brands] b WHERE b.[Slug] = s.[Slug]);
GO

-- Seed/sellers.OfficialStore.sql
-- Seed: the VIENTo Official Store, the platform's own seller (approved, auto-approves its products).
-- Its owner is a seller login on @OwnerMobile: sign in on /sell with that number (OTP) to manage the official products.
-- CHANGE @OwnerMobile to a number the VIENTo team controls before running this in production. The number must not
-- belong to an admin (admins sign in on /admin/login only). Safe to re-run: nothing is inserted twice.
DECLARE @OwnerMobile VARCHAR (16) = '+919000000000';
DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
DECLARE @UserId BIGINT, @PersonId BIGINT, @SellerId BIGINT;

SELECT @UserId = [Id], @PersonId = [PersonId] FROM [identity].[Users] WHERE [MobileE164] = @OwnerMobile;

IF @UserId IS NULL
BEGIN
    INSERT INTO [people].[Persons] ([FirstName], [LastName], [Email], [CreatedAt])
    VALUES (N'VIENTo', N'Official Store', N'store@vientodemo.com', @Now);
    SET @PersonId = SCOPE_IDENTITY();

    INSERT INTO [identity].[Users] ([PersonId], [MobileE164], [MobileVerifiedAt], [Status], [CreatedAt])
    VALUES (@PersonId, @OwnerMobile, @Now, 1, @Now);
    SET @UserId = SCOPE_IDENTITY();
    PRINT N'Created the official store owner login ' + @OwnerMobile;
END
ELSE IF @PersonId IS NULL
BEGIN
    INSERT INTO [people].[Persons] ([FirstName], [LastName], [CreatedAt]) VALUES (N'VIENTo', N'Official Store', @Now);
    SET @PersonId = SCOPE_IDENTITY();
    UPDATE [identity].[Users] SET [PersonId] = @PersonId, [UpdatedAt] = @Now WHERE [Id] = @UserId;
END

IF EXISTS (SELECT 1 FROM [identity].[UserRoles] ur JOIN [identity].[Roles] r ON r.[Id] = ur.[RoleId]
           WHERE ur.[UserId] = @UserId AND r.[Name] IN ('Admin', 'SuperAdmin'))
    THROW 50400, N'Seed.OwnerIsAdmin|The official store owner mobile belongs to an admin. Change @OwnerMobile and run again.', 1;

IF NOT EXISTS (SELECT 1 FROM [identity].[UserRoles] WHERE [UserId] = @UserId AND [RoleId] = 2)
    INSERT INTO [identity].[UserRoles] ([UserId], [RoleId], [CreatedAt]) VALUES (@UserId, 2, @Now);

SELECT @SellerId = [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official';

IF @SellerId IS NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [sellers].[Sellers] WHERE [OwnerUserId] = @UserId)
        THROW 50409, N'Seed.OwnerHasSeller|This mobile already owns another seller account. Change @OwnerMobile and run again.', 1;

    INSERT INTO [sellers].[Sellers]
        ([SellerCode], [OwnerUserId], [StoreName], [Slug], [Description], [SupportEmail], [Status], [IsOfficialStore],
         [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VSVIENTO01', @UserId, N'VIENTo Official Store', 'viento-official',
         N'Sealing machines, handcrafted décor and dinnerware, sold and shipped directly by VIENTo.',
         N'store@vientodemo.com', 5, 1, @Now, @Now, @Now, @UserId);
    SET @SellerId = SCOPE_IDENTITY();

    INSERT INTO [sellers].[SellerContacts] ([SellerId], [PersonId], [Role], [CreatedAt], [CreatedBy])
    VALUES (@SellerId, @PersonId, 1, @Now, @UserId);

    INSERT INTO [sellers].[SellerStatusHistory] ([SellerId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@SellerId, NULL, 5, N'Platform official store (seed).', @UserId, @Now);

    PRINT N'Created the VIENTo Official Store';
END

INSERT INTO [sellers].[SellerCategories] ([SellerId], [CategorySlug], [CategoryId], [CreatedAt])
SELECT @SellerId, c.[Slug], c.[Id], @Now
FROM [catalog].[Categories] c
WHERE c.[Slug] IN ('power-tools', 'home-decor-gifts', 'home-kitchen')
  AND NOT EXISTS (SELECT 1 FROM [sellers].[SellerCategories] x WHERE x.[SellerId] = @SellerId AND x.[CategorySlug] = c.[Slug]);
GO

-- Seed/catalog.OfficialStoreProducts.sql
-- Seed: the original VIENTo products, listed by the VIENTo Official Store (generated from the demo UI's seed data).
-- Run after sellers.OfficialStore.sql. Each product is inserted only when its slug does not exist yet, so edits made
-- later in the seller panel are never overwritten. Images point at the web app's /images/products folder.

-- VIENTo Poly Sealing Machine 12" (Orange)
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-poly-sealing-machine-12-orange')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'sealing-machines');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPX762V7FF', @SellerId, @CategoryId, @BrandId, N'VIENTo Poly Sealing Machine 12" (Orange)', 'viento-poly-sealing-machine-12-orange',
         N'Countertop hand sealer with 8-level temperature control and a 12-inch seal.',
         N'The VIENTo Poly Sealing Machine is built for everyday packing in retail counters, sweet shops, bakeries and home businesses. Its electronic circuit control heats instantly, so there is no warm-up time, and the timer knob lets you match heat to film thickness for a clean, airtight seal every time. The powder-coated metal body sits firmly on the bench while the lever arm closes with a light press.',
         '8422', 18, 3, 7, 1, 1, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HS12-OR', 1999.00, 1499.00, 2400, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'orange';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'orange') WHERE [Id] = @VariantId;

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 42, 0, 10, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 42, 42, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-orange-studio.jpeg', N'VIENTo Poly Sealing Machine 12" (Orange)', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-orange-features.jpeg', N'VIENTo Poly Sealing Machine 12" (Orange)', 1, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-orange-kit.jpeg', N'VIENTo Poly Sealing Machine 12" (Orange)', 2, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-orange-why.jpeg', N'VIENTo Poly Sealing Machine 12" (Orange)', 3, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Seal length', N'300 mm (12")', 0),
        (@ProductId, N'Seal width', N'2 mm', 1),
        (@ProductId, N'Power', N'300 W', 2),
        (@ProductId, N'Voltage', N'220–240 V AC, 50 Hz', 3),
        (@ProductId, N'Film thickness', N'Up to 0.15 mm', 4),
        (@ProductId, N'Body', N'Powder-coated metal', 5),
        (@ProductId, N'Weight', N'2.4 kg', 6),
        (@ProductId, N'Warranty', N'1 year', 7);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'No warm-up needed: seals in 2–3 seconds', 0),
        (@ProductId, N'8-level temperature adjustment for different films', 1),
        (@ProductId, N'Electronic circuit control with timer knob', 2),
        (@ProductId, N'Includes 2 free heating elements and Teflon cloth', 3),
        (@ProductId, N'1-year manufacturer guarantee', 4);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-poly-sealing-machine-12-orange';
END
GO

-- VIENTo Poly Sealing Machine 12" (Royal Blue)
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-poly-sealing-machine-12-royal-blue')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'sealing-machines');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPUGQWMJLG', @SellerId, @CategoryId, @BrandId, N'VIENTo Poly Sealing Machine 12" (Royal Blue)', 'viento-poly-sealing-machine-12-royal-blue',
         N'The same trusted 12-inch hand sealer in a royal blue finish.',
         N'Our best-selling 12-inch hand sealer in a royal blue finish. It seals polythene, PP and laminated pouches for snacks, spices, dry fruits, stationery and hardware. Electronic heat control and an audible cycle indicator make it easy for new staff to get a smooth, consistent seal from the first day.',
         '8422', 18, 3, 7, 1, 1, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HS12-BL', 1999.00, 1499.00, 2400, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'royal-blue';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'royal-blue') WHERE [Id] = @VariantId;

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 35, 0, 10, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 35, 35, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-blue-studio.jpeg', N'VIENTo Poly Sealing Machine 12" (Royal Blue)', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-blue-features.jpeg', N'VIENTo Poly Sealing Machine 12" (Royal Blue)', 1, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-blue-kit.jpeg', N'VIENTo Poly Sealing Machine 12" (Royal Blue)', 2, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-blue-guide.jpeg', N'VIENTo Poly Sealing Machine 12" (Royal Blue)', 3, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Seal length', N'300 mm (12")', 0),
        (@ProductId, N'Seal width', N'2 mm', 1),
        (@ProductId, N'Power', N'300 W', 2),
        (@ProductId, N'Voltage', N'220–240 V AC, 50 Hz', 3),
        (@ProductId, N'Film thickness', N'Up to 0.15 mm', 4),
        (@ProductId, N'Body', N'Powder-coated metal', 5),
        (@ProductId, N'Weight', N'2.4 kg', 6),
        (@ProductId, N'Warranty', N'1 year', 7);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Instant heating with electronic circuit control', 0),
        (@ProductId, N'Adjustable timer for thin and thick films', 1),
        (@ProductId, N'Light-press lever arm with comfort grip knob', 2),
        (@ProductId, N'Includes 2 free heating elements', 3),
        (@ProductId, N'1-year manufacturer guarantee', 4);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-poly-sealing-machine-12-royal-blue';
END
GO

-- VIENTo Heavy Duty Impulse Sealer 16"
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-heavy-duty-impulse-sealer-16')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'sealing-machines');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPXHZZML2R', @SellerId, @CategoryId, @BrandId, N'VIENTo Heavy Duty Impulse Sealer 16"', 'viento-heavy-duty-impulse-sealer-16',
         N'Longer 16-inch seal and wider 5 mm seam for thick and laminated bags.',
         N'Designed for grocery wholesalers, rice and pulse packers and hardware suppliers, the Heavy Duty Impulse Sealer delivers a 5 mm wide seam across 16 inches. The reinforced arm and higher-wattage element handle thicker laminated films without wrinkling, and the impulse design only draws power during the sealing cycle.',
         '8422', 18, 3, 7, 1, 1, N'Representative image. Final photography for this model is pending.', @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-IS16-HD', 3499.00, 2899.00, 4100, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 8, 0, 10, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 8, 8, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-orange-why.jpeg', N'VIENTo Heavy Duty Impulse Sealer 16"', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-orange-studio.jpeg', N'VIENTo Heavy Duty Impulse Sealer 16"', 1, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Seal length', N'400 mm (16")', 0),
        (@ProductId, N'Seal width', N'5 mm', 1),
        (@ProductId, N'Power', N'600 W', 2),
        (@ProductId, N'Voltage', N'220–240 V AC, 50 Hz', 3),
        (@ProductId, N'Film thickness', N'Up to 0.30 mm', 4),
        (@ProductId, N'Weight', N'4.1 kg', 5),
        (@ProductId, N'Warranty', N'1 year', 6);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'16-inch seal length with 5 mm wide seam', 0),
        (@ProductId, N'Handles laminated and thick LDPE bags', 1),
        (@ProductId, N'Reinforced arm for continuous shift use', 2),
        (@ProductId, N'Power draw only during the sealing cycle', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-heavy-duty-impulse-sealer-16';
END
GO

-- VIENTo Continuous Band Sealer FR-900
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-continuous-band-sealer-fr900')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'sealing-machines');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VP6JBCYAR8', @SellerId, @CategoryId, @BrandId, N'VIENTo Continuous Band Sealer FR-900', 'viento-continuous-band-sealer-fr900',
         N'Conveyor band sealer with digital temperature control and batch coding.',
         N'The FR-900 continuous band sealer moves pouches along a conveyor while sealing, making it ideal for food processing units, pharma packers and FMCG distributors. Digital temperature control, adjustable conveyor speed and an embossed date coder keep output consistent at production volumes.',
         '8422', 18, 3, 7, 1, 1, N'Representative image. Final photography for this model is pending.', @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-BS900', 16900.00, 14500.00, 28000, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 4, 0, 5, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 4, 4, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-blue-features.jpeg', N'VIENTo Continuous Band Sealer FR-900', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-blue-guide.jpeg', N'VIENTo Continuous Band Sealer FR-900', 1, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Sealing speed', N'0–12 m/min', 0),
        (@ProductId, N'Seal width', N'10 mm', 1),
        (@ProductId, N'Temperature range', N'0–300 °C', 2),
        (@ProductId, N'Power', N'770 W', 3),
        (@ProductId, N'Max load on conveyor', N'3 kg', 4),
        (@ProductId, N'Weight', N'28 kg', 5),
        (@ProductId, N'Warranty', N'1 year', 6);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Continuous conveyor sealing up to 12 m/min', 0),
        (@ProductId, N'Digital temperature controller', 1),
        (@ProductId, N'Embossed batch and date coding', 2),
        (@ProductId, N'Horizontal and vertical operation', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-continuous-band-sealer-fr900';
END
GO

-- VIENTo Portable Sealing Machine 8"
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-portable-sealing-machine-8')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'sealing-machines');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPR9R2CR4F', @SellerId, @CategoryId, @BrandId, N'VIENTo Portable Sealing Machine 8"', 'viento-portable-sealing-machine-8',
         N'Compact 8-inch sealer for home kitchens, stalls and small batches.',
         N'A lighter 8-inch version of the VIENTo hand sealer for home kitchens, market stalls and exhibitions. It takes up very little counter space, packs easily into a carry bag and gives the same clean seal on snack, spice and grocery pouches.',
         '8422', 18, 3, 7, 1, 0, N'Representative image. Final photography for this model is pending.', @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HS08-PT', 1399.00, 1099.00, 1500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 0, 0, 10, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 0, 0, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-orange-kit.jpeg', N'VIENTo Portable Sealing Machine 8"', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-orange-studio.jpeg', N'VIENTo Portable Sealing Machine 8"', 1, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Seal length', N'200 mm (8")', 0),
        (@ProductId, N'Seal width', N'2 mm', 1),
        (@ProductId, N'Power', N'200 W', 2),
        (@ProductId, N'Voltage', N'220–240 V AC, 50 Hz', 3),
        (@ProductId, N'Weight', N'1.5 kg', 4),
        (@ProductId, N'Warranty', N'1 year', 5);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Compact 8-inch seal length', 0),
        (@ProductId, N'Lightweight and easy to carry', 1),
        (@ProductId, N'Adjustable heat for thin films', 2),
        (@ProductId, N'Ideal for home and small businesses', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-portable-sealing-machine-8';
END
GO

-- VIENTo Packaging Machine Accessories Kit
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-sealing-machine-accessories-kit')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'tool-spares');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VP7LTDPTEB', @SellerId, @CategoryId, @BrandId, N'VIENTo Packaging Machine Accessories Kit', 'viento-sealing-machine-accessories-kit',
         N'Teflon cloth strips, heating elements and a screwdriver for routine care.',
         N'Everything you need to keep a VIENTo hand sealer running smoothly: two Teflon cloth strips, two nichrome heating elements and a compact screwdriver. Replacing worn Teflon cloth keeps seals smooth and stops film from sticking to the bar.',
         '8422', 18, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-ACC-KIT12', 349.00, 349.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 120, 0, 20, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 120, 120, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-blue-kit.jpeg', N'VIENTo Packaging Machine Accessories Kit', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-orange-kit.jpeg', N'VIENTo Packaging Machine Accessories Kit', 1, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Compatible with', N'VIENTo 12" hand sealers', 0),
        (@ProductId, N'Contents', N'2 Teflon strips, 2 elements, 1 screwdriver', 1),
        (@ProductId, N'Teflon strip size', N'320 × 20 mm', 2);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'2 × Teflon cloth strips', 0),
        (@ProductId, N'2 × nichrome heating elements', 1),
        (@ProductId, N'Compact screwdriver included', 2),
        (@ProductId, N'Fits VIENTo 12" hand sealers', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-sealing-machine-accessories-kit';
END
GO

-- VIENTo Replacement Heating Element 12" (Pack of 2)
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-replacement-heating-element-12')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'tool-spares');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPLDJC3ZAM', @SellerId, @CategoryId, @BrandId, N'VIENTo Replacement Heating Element 12" (Pack of 2)', 'viento-replacement-heating-element-12',
         N'Genuine nichrome heating elements with a step-by-step replacement guide.',
         N'Genuine VIENTo nichrome heating elements made for even heat across the full seal length. Each pack contains two elements and comes with the four-step replacement guide: loosen the screws and remove the cover, replace the heat seal strip, reset the cover and cloth, then tighten the screws.',
         '8422', 18, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-SP-HE12', 199.00, 199.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 200, 0, 25, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 200, 200, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-blue-guide.jpeg', N'VIENTo Replacement Heating Element 12" (Pack of 2)', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-blue-kit.jpeg', N'VIENTo Replacement Heating Element 12" (Pack of 2)', 1, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Length', N'300 mm (12")', 0),
        (@ProductId, N'Width', N'2 mm', 1),
        (@ProductId, N'Material', N'Nichrome', 2),
        (@ProductId, N'Pack size', N'2 elements', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Pack of 2 genuine elements', 0),
        (@ProductId, N'Even heat across the full 12" bar', 1),
        (@ProductId, N'Replace in under five minutes', 2),
        (@ProductId, N'Fits VIENTo 12" hand sealers', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-replacement-heating-element-12';
END
GO

-- VIENTo Teflon Cloth Tape Roll (10 m)
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-teflon-cloth-tape-roll')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'tool-spares');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPKLKH3WP6', @SellerId, @CategoryId, @BrandId, N'VIENTo Teflon Cloth Tape Roll (10 m)', 'viento-teflon-cloth-tape-roll',
         N'Heat-resistant PTFE tape that stops film from sticking to the sealing bar.',
         N'A 10-metre roll of heat-resistant PTFE-coated glass cloth tape. Cut it to length for hand, impulse and band sealers. It protects the heating element and keeps the seal surface smooth.',
         '3919', 18, 3, 7, 1, 0, N'Representative image. Final photography for this model is pending.', @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-ACC-PTFE10', 249.00, 249.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 64, 0, 15, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 64, 64, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-orange-kit.jpeg', N'VIENTo Teflon Cloth Tape Roll (10 m)', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Length', N'10 m', 0),
        (@ProductId, N'Width', N'20 mm', 1),
        (@ProductId, N'Thickness', N'0.13 mm', 2),
        (@ProductId, N'Max temperature', N'260 °C', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'10 m roll, 20 mm wide', 0),
        (@ProductId, N'Heat resistant up to 260 °C', 1),
        (@ProductId, N'Self-adhesive backing', 2),
        (@ProductId, N'Cut to any sealer length', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-teflon-cloth-tape-roll';
END
GO

-- VIENTo Electric Air Blower 700W
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-electric-air-blower-700w')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'air-blowers');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPLSVRVZKT', @SellerId, @CategoryId, @BrandId, N'VIENTo Electric Air Blower 700W', 'viento-electric-air-blower-700w',
         N'Powerful 700 W, 16,000 RPM blower for home, car, workshop and electronics cleaning.',
         N'Blow strong, clean fast. The VIENTo Electric Air Blower pairs a high-speed 700 W motor with a lightweight 1.3 kg ABS body, so you can clear dust from keyboards and CPUs, car interiors, workshop benches and garden paths in seconds. Attach the nozzle, plug in and direct the airflow where you need it.',
         '8414', 18, 3, 7, 1, 1, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-PT-BLOW700', 1999.00, 1299.00, 1300, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 45, 0, 10, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 45, 45, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/power-air-blower-main.jpeg', N'VIENTo Electric Air Blower 700W', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/power-air-blower.jpeg', N'VIENTo Electric Air Blower 700W', 1, @At, @OwnerId),
        (@ProductId, N'/images/products/power-air-blower-infographic.jpeg', N'VIENTo Electric Air Blower 700W', 2, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Power', N'700 W', 0),
        (@ProductId, N'Speed', N'16,000 RPM', 1),
        (@ProductId, N'Air flow', N'2.8 m³/min', 2),
        (@ProductId, N'Voltage', N'220 V ~ 50 Hz', 3),
        (@ProductId, N'Weight', N'1.3 kg', 4),
        (@ProductId, N'Body', N'ABS housing', 5),
        (@ProductId, N'Continuous use', N'Up to 15–20 minutes, then let the motor cool', 6);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'High-speed 700 W motor, 16,000 RPM', 0),
        (@ProductId, N'Strong 2.8 m³/min airflow for fast cleaning', 1),
        (@ProductId, N'Lightweight 1.3 kg ergonomic design', 2),
        (@ProductId, N'Durable, high-quality ABS body', 3),
        (@ProductId, N'Ideal for home, car, workshop, electronics and garden cleaning', 4);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-electric-air-blower-700w';
END
GO

-- Hand-Beaded Cushion Cover – Palm Tree
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'beaded-cushion-cover-palm-tree')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'cushion-covers');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPG76PAPH9', @SellerId, @CategoryId, NULL, N'Hand-Beaded Cushion Cover – Palm Tree', 'beaded-cushion-cover-palm-tree',
         N'Ivory cushion cover with a hand-beaded green and brown palm tree.',
         N'Each cover is beaded by hand onto an ivory base to form a tall coconut palm in shades of green and brown. It adds a relaxed coastal feel to a sofa, bed or reading corner and makes a distinctive housewarming gift.',
         '6304', 5, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HD-CUSH-PALM', 2399.00, 1899.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'glass-beads';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 18, 0, 5, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 18, 18, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/decor-cushion-palm.jpeg', N'Hand-Beaded Cushion Cover – Palm Tree', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Size', N'40 × 40 cm (16 × 16 in)', 0),
        (@ProductId, N'Material', N'Glass beads on cotton backing', 1),
        (@ProductId, N'Closure', N'Concealed zip', 2),
        (@ProductId, N'Care', N'Spot clean or dry clean only', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Hand-beaded palm tree motif', 0),
        (@ProductId, N'Ivory beaded base', 1),
        (@ProductId, N'Concealed zip closure', 2),
        (@ProductId, N'Cover only, insert not included', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product beaded-cushion-cover-palm-tree';
END
GO

-- Hand-Beaded Cushion Cover – Coral
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'beaded-cushion-cover-coral')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'cushion-covers');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VP2JQATGZ5', @SellerId, @CategoryId, NULL, N'Hand-Beaded Cushion Cover – Coral', 'beaded-cushion-cover-coral',
         N'Sand and ivory beaded coral design with a fine bronze outline.',
         N'A branching coral pattern beaded in warm sand tones on an ivory base, edged with a fine bronze outline. The neutral palette suits modern and classic interiors alike.',
         '6304', 5, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HD-CUSH-CORAL', 2399.00, 1899.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'coral';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'coral') WHERE [Id] = @VariantId;

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'glass-beads';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 22, 0, 5, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 22, 22, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/decor-cushion-coral.jpeg', N'Hand-Beaded Cushion Cover – Coral', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Size', N'40 × 40 cm (16 × 16 in)', 0),
        (@ProductId, N'Material', N'Glass beads on cotton backing', 1),
        (@ProductId, N'Closure', N'Concealed zip', 2),
        (@ProductId, N'Care', N'Spot clean or dry clean only', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Hand-beaded coral motif', 0),
        (@ProductId, N'Neutral sand, ivory and bronze palette', 1),
        (@ProductId, N'Concealed zip closure', 2),
        (@ProductId, N'Cover only, insert not included', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product beaded-cushion-cover-coral';
END
GO

-- Beaded Round Placemat – Christmas Tree
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'beaded-placemat-christmas-tree')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'table-linen');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPH6PY7JBZ', @SellerId, @CategoryId, NULL, N'Beaded Round Placemat – Christmas Tree', 'beaded-placemat-christmas-tree',
         N'Festive red placemat with white beaded trees, a star and a dove.',
         N'A round red placemat hand-beaded with white Christmas trees, a star and a dove. Use it under dinner plates during the holidays or beneath a centrepiece. It also makes a cheerful festive gift.',
         '6304', 5, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HD-PM-XMAS', 899.00, 699.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'glass-beads';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 40, 0, 10, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 40, 40, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/decor-placemat-christmas.jpeg', N'Beaded Round Placemat – Christmas Tree', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Diameter', N'35 cm (14 in)', 0),
        (@ProductId, N'Material', N'Glass beads, felt backing', 1),
        (@ProductId, N'Pieces', N'1', 2),
        (@ProductId, N'Care', N'Wipe with a damp cloth', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Hand-beaded festive design', 0),
        (@ProductId, N'Red and white colourway', 1),
        (@ProductId, N'Felt-backed to protect tables', 2),
        (@ProductId, N'Doubles as a centrepiece base', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product beaded-placemat-christmas-tree';
END
GO

-- Beaded Round Placemat – Emerald Serpent
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'beaded-placemat-emerald-serpent')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'table-linen');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VP94QYQK3R', @SellerId, @CategoryId, NULL, N'Beaded Round Placemat – Emerald Serpent', 'beaded-placemat-emerald-serpent',
         N'Shimmering emerald bugle beads with a coiled gold serpent.',
         N'Emerald bugle beads form the base of this statement placemat, with a coiled serpent worked in gold beads. It brings a bold, luxurious look to dinner parties and festive tables.',
         '6304', 5, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HD-PM-SERP', 1099.00, 899.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'emerald';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'emerald') WHERE [Id] = @VariantId;

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'glass-beads';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 25, 0, 6, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 25, 25, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/decor-placemat-serpent.jpeg', N'Beaded Round Placemat – Emerald Serpent', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Diameter', N'35 cm (14 in)', 0),
        (@ProductId, N'Material', N'Glass bugle beads, felt backing', 1),
        (@ProductId, N'Pieces', N'1', 2),
        (@ProductId, N'Care', N'Wipe with a damp cloth', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Hand-beaded emerald and gold design', 0),
        (@ProductId, N'Shimmering bugle-bead finish', 1),
        (@ProductId, N'Felt-backed to protect tables', 2),
        (@ProductId, N'Statement piece for festive tables', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product beaded-placemat-emerald-serpent';
END
GO

-- Beaded Round Placemat – Ivory & Gold Fern
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'beaded-placemat-ivory-gold-fern')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'table-linen');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPH5LH4HPL', @SellerId, @CategoryId, NULL, N'Beaded Round Placemat – Ivory & Gold Fern', 'beaded-placemat-ivory-gold-fern',
         N'Pearl-ivory beads with sweeping gold fern leaves.',
         N'An elegant round placemat in pearl-ivory beads with sweeping gold fern leaves. It suits weddings, festive dinners and everyday tables that need a little sparkle.',
         '6304', 5, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HD-PM-FERN', 999.00, 799.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'ivory';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'ivory') WHERE [Id] = @VariantId;

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'glass-beads';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 30, 0, 8, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 30, 30, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/decor-placemat-fern-ivory.jpeg', N'Beaded Round Placemat – Ivory & Gold Fern', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Diameter', N'35 cm (14 in)', 0),
        (@ProductId, N'Material', N'Glass beads, felt backing', 1),
        (@ProductId, N'Pieces', N'1', 2),
        (@ProductId, N'Care', N'Wipe with a damp cloth', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Hand-beaded gold fern motif', 0),
        (@ProductId, N'Pearl-ivory base', 1),
        (@ProductId, N'Felt-backed to protect tables', 2),
        (@ProductId, N'Pairs with gold and white tableware', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product beaded-placemat-ivory-gold-fern';
END
GO

-- Beaded Table Set – Black & Gold Fern (Runner + 4 Mats)
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'beaded-table-set-black-gold-fern')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'table-linen');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPPYGSUCAN', @SellerId, @CategoryId, NULL, N'Beaded Table Set – Black & Gold Fern (Runner + 4 Mats)', 'beaded-table-set-black-gold-fern',
         N'Matching runner and four placemats in black with gold beaded fern leaves.',
         N'A coordinated dining set with one table runner and four rectangular placemats, each hand-beaded with gold fern leaves on a black base. It dresses a four-seater dining table in one go and makes a generous wedding or housewarming gift.',
         '6304', 5, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HD-SET-FERN', 5499.00, 4499.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'black';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'black') WHERE [Id] = @VariantId;

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'glass-beads';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 10, 0, 3, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 10, 10, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/decor-table-set-fern-black.jpeg', N'Beaded Table Set – Black & Gold Fern (Runner + 4 Mats)', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Runner', N'90 × 35 cm', 0),
        (@ProductId, N'Placemats', N'45 × 30 cm each', 1),
        (@ProductId, N'Pieces', N'5', 2),
        (@ProductId, N'Material', N'Glass beads, felt backing', 3),
        (@ProductId, N'Care', N'Wipe with a damp cloth', 4);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'1 table runner and 4 placemats', 0),
        (@ProductId, N'Hand-beaded gold fern motif on black', 1),
        (@ProductId, N'Felt-backed to protect tables', 2),
        (@ProductId, N'Gift-ready set', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product beaded-table-set-black-gold-fern';
END
GO

-- Beaded Table Runner – Gold & Ivory Circles
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'beaded-table-runner-gold-circles')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'table-linen');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPTJCX5T29', @SellerId, @CategoryId, NULL, N'Beaded Table Runner – Gold & Ivory Circles', 'beaded-table-runner-gold-circles',
         N'Interlinked gold and ivory beaded circles in a sculpted runner.',
         N'A sculpted table runner made from interlinked circles of gold and ivory beads. Lay it down the centre of a dining or console table under candles, vases or a festive centrepiece.',
         '6304', 5, 3, 7, 1, 1, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HD-RUN-GOLD', 2999.00, 2499.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'gold';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'gold') WHERE [Id] = @VariantId;

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'glass-beads';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 14, 0, 4, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 14, 14, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/decor-runner-gold-circles.jpeg', N'Beaded Table Runner – Gold & Ivory Circles', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Size', N'100 × 35 cm (approx.)', 0),
        (@ProductId, N'Material', N'Glass beads, felt backing', 1),
        (@ProductId, N'Pieces', N'1', 2),
        (@ProductId, N'Care', N'Wipe with a damp cloth', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Hand-beaded interlinked circle design', 0),
        (@ProductId, N'Gold and ivory colourway', 1),
        (@ProductId, N'Felt-backed to protect tables', 2),
        (@ProductId, N'Sized for 4 to 6 seater tables', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product beaded-table-runner-gold-circles';
END
GO

-- Golden Bronze Thali Dinner Set (6 Pieces)
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'golden-bronze-thali-dinner-set-6-pieces')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'dinnerware');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VP5RCWPDGR', @SellerId, @CategoryId, NULL, N'Golden Bronze Thali Dinner Set (6 Pieces)', 'golden-bronze-thali-dinner-set-6-pieces',
         N'Mirror-polished thali, glass, three katoris and a spoon with engraved floral detail.',
         N'Bring a touch of tradition to every meal. This six-piece dinner set includes a wide thali, a tall glass, three katoris and a serving spoon, each finished to a warm golden mirror polish with delicate engraved floral motifs. Each piece is finished by skilled artisans to blend tradition with minimalism, making the set as suited to festive feasts and gifting as it is to everyday dining.',
         '7418', 18, 3, 7, 1, 1, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HK-THALI6', 3999.00, 2999.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'gold';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'gold') WHERE [Id] = @VariantId;

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'bronze-finish';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 24, 0, 6, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 24, 24, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/kitchen-thali-set.jpeg', N'Golden Bronze Thali Dinner Set (6 Pieces)', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/kitchen-thali-serving.jpeg', N'Golden Bronze Thali Dinner Set (6 Pieces)', 1, @At, @OwnerId),
        (@ProductId, N'/images/products/kitchen-thali-artisan.jpeg', N'Golden Bronze Thali Dinner Set (6 Pieces)', 2, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Pieces', N'6', 0),
        (@ProductId, N'Contents', N'Thali, glass, 3 katoris, spoon', 1),
        (@ProductId, N'Material', N'Bronze (Kansa)', 2),
        (@ProductId, N'Finish', N'Mirror polish with engraved motifs', 3),
        (@ProductId, N'Care', N'Hand wash with mild soap and dry immediately', 4);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'6 pieces: 1 thali, 1 glass, 3 katoris, 1 spoon', 0),
        (@ProductId, N'Warm golden mirror-polish finish', 1),
        (@ProductId, N'Engraved floral motifs by skilled artisans', 2),
        (@ProductId, N'Ideal for festive dining and gifting', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product golden-bronze-thali-dinner-set-6-pieces';
END
GO

-- Back-fill sellers.SellerCategories.CategoryId from the slug (rows saved during Phase 2).
UPDATE sc
SET [CategoryId] = c.[Id]
FROM [sellers].[SellerCategories] sc
JOIN [catalog].[Categories] c ON c.[Slug] = sc.[CategorySlug]
WHERE sc.[CategoryId] IS NULL;
PRINT CONCAT(N'Back-filled CategoryId on ', @@ROWCOUNT, N' seller category rows');
GO

PRINT N'Phase 3 deployment complete.';
GO
