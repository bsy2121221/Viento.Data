/* =====================================================================
   VIENTO - Phase 6 deployment script (Reviews and ratings, Notifications centre, Content (CMS) and Support tickets)
   Run in SSMS against the Viento database, after the Phase 0, 1, 2, 3, 4 and 5 deploy scripts.
   Safe to run more than once: tables, indexes and types are created only if missing, procedures use
   CREATE OR ALTER, and seed rows are inserted only when missing (admin edits to templates, pages and settings are kept).
   Generated from the individual files in this project; edit those, not this file.
   ===================================================================== */
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF SCHEMA_ID(N'notifications') IS NULL
    EXEC (N'CREATE SCHEMA [notifications] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'reviews') IS NULL
    EXEC (N'CREATE SCHEMA [reviews] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'content') IS NULL
    EXEC (N'CREATE SCHEMA [content] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'support') IS NULL
    EXEC (N'CREATE SCHEMA [support] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'ordering') IS NULL
    EXEC (N'CREATE SCHEMA [ordering] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'catalog') IS NULL
    EXEC (N'CREATE SCHEMA [catalog] AUTHORIZATION [dbo];');
GO

IF SCHEMA_ID(N'sellers') IS NULL
    EXEC (N'CREATE SCHEMA [sellers] AUTHORIZATION [dbo];');
GO

PRINT N'--- Tables ---';
GO

-- Tables/notifications/NotificationTemplates.sql
-- Message text for every notification event, one row per (Code, Channel). Edited by admins (content.manage).
-- Channel: 1 = SMS, 2 = Email, 3 = In-app (the bell). Audience: 1 = Buyer, 2 = Seller, 3 = Admin.
-- Category (the user's preference group): 'orders', 'returns', 'reviews', 'support', 'account', 'offers'.
-- IsTransactional = 1: sent even when the user has switched the category off (order placed, refunds, account status).
-- Subject is the email subject / in-app title. Body holds {{placeholders}} filled from the event data; {{name}} and
-- {{link}} are always available. SMS bodies must match the DLT-registered text; DltTemplateId is the approved id.
IF OBJECT_ID(N'[notifications].[NotificationTemplates]', N'U') IS NULL
BEGIN
    CREATE TABLE [notifications].[NotificationTemplates]
    (
        [Id]              INT             IDENTITY (1, 1) NOT NULL,
        [Code]            VARCHAR (60)    NOT NULL,
        [Channel]         TINYINT         NOT NULL,
        [Audience]        TINYINT         NOT NULL,
        [Category]        VARCHAR (20)    NOT NULL,
        [IsTransactional] BIT             NOT NULL CONSTRAINT [DF_NotificationTemplates_IsTransactional] DEFAULT (0),
        [Name]            NVARCHAR (150)  NOT NULL,
        [Subject]         NVARCHAR (200)  NULL,
        [Body]            NVARCHAR (4000) NOT NULL,
        [DltTemplateId]   VARCHAR (30)    NULL,
        [IsActive]        BIT             NOT NULL CONSTRAINT [DF_NotificationTemplates_IsActive] DEFAULT (1),
        [CreatedAt]       DATETIME2 (3)   NOT NULL CONSTRAINT [DF_NotificationTemplates_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [UpdatedAt]       DATETIME2 (3)   NULL,
        [UpdatedBy]       BIGINT          NULL,
        [RowVer]          ROWVERSION      NOT NULL,
        CONSTRAINT [PK_NotificationTemplates] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [UQ_NotificationTemplates_Code_Channel] UNIQUE NONCLUSTERED ([Code] ASC, [Channel] ASC),
        CONSTRAINT [CK_NotificationTemplates_Channel] CHECK ([Channel] IN (1, 2, 3)),
        CONSTRAINT [CK_NotificationTemplates_Audience] CHECK ([Audience] IN (1, 2, 3)),
        CONSTRAINT [CK_NotificationTemplates_Category] CHECK ([Category] IN ('orders', 'returns', 'reviews', 'support', 'account', 'offers')),
        CONSTRAINT [CK_NotificationTemplates_Subject] CHECK ([Channel] = 1 OR [Subject] IS NOT NULL)
    );
    PRINT N'Created [notifications].[NotificationTemplates]';
END
GO

-- Tables/notifications/Notifications.sql
-- In-app notifications (the bell). One row per user per event. DedupKey (the outbox message id + channel) makes a
-- re-delivered outbox message harmless. Link is a site-relative path such as /orders/VN2612010001.
IF OBJECT_ID(N'[notifications].[Notifications]', N'U') IS NULL
BEGIN
    CREATE TABLE [notifications].[Notifications]
    (
        [Id]           BIGINT          IDENTITY (1, 1) NOT NULL,
        [UserId]       BIGINT          NOT NULL,
        [TemplateCode] VARCHAR (60)    NOT NULL,
        [Category]     VARCHAR (20)    NOT NULL,
        [Title]        NVARCHAR (200)  NOT NULL,
        [Body]         NVARCHAR (1000) NOT NULL,
        [Link]         NVARCHAR (400)  NULL,
        [DedupKey]     VARCHAR (100)   NULL,
        [ReadAt]       DATETIME2 (3)   NULL,
        [CreatedAt]    DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Notifications_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_Notifications] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_Notifications_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id])
    );
    PRINT N'Created [notifications].[Notifications]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Notifications_User' AND object_id = OBJECT_ID(N'[notifications].[Notifications]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Notifications_User]
        ON [notifications].[Notifications] ([UserId] ASC, [Id] DESC)
        INCLUDE ([ReadAt]);
    PRINT N'Created index IX_Notifications_User';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Notifications_DedupKey' AND object_id = OBJECT_ID(N'[notifications].[Notifications]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_Notifications_DedupKey]
        ON [notifications].[Notifications] ([DedupKey] ASC)
        WHERE ([DedupKey] IS NOT NULL);
    PRINT N'Created index UX_Notifications_DedupKey';
END
GO

-- Tables/notifications/SmsLogs.sql
-- Every SMS the notification service tried to send. The mobile is stored masked (+91******3210); UserId links to the
-- user when known. Status: 0 = Sending, 1 = Sent, 2 = Failed, 3 = Skipped (switched off by the user's preferences).
-- DedupKey (outbox message id + ":sms") stops a re-delivered message from sending the SMS twice.
IF OBJECT_ID(N'[notifications].[SmsLogs]', N'U') IS NULL
BEGIN
    CREATE TABLE [notifications].[SmsLogs]
    (
        [Id]            BIGINT          IDENTITY (1, 1) NOT NULL,
        [UserId]        BIGINT          NULL,
        [TemplateCode]  VARCHAR (60)    NOT NULL,
        [DltTemplateId] VARCHAR (30)    NULL,
        [MobileMasked]  VARCHAR (20)    NOT NULL,
        [Body]          NVARCHAR (1000) NOT NULL,
        [Status]        TINYINT         NOT NULL,
        [Error]         NVARCHAR (500)  NULL,
        [DedupKey]      VARCHAR (100)   NULL,
        [CreatedAt]     DATETIME2 (3)   NOT NULL CONSTRAINT [DF_SmsLogs_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CompletedAt]   DATETIME2 (3)   NULL,
        CONSTRAINT [PK_SmsLogs] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [CK_SmsLogs_Status] CHECK ([Status] IN (0, 1, 2, 3))
    );
    PRINT N'Created [notifications].[SmsLogs]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_SmsLogs_DedupKey' AND object_id = OBJECT_ID(N'[notifications].[SmsLogs]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_SmsLogs_DedupKey]
        ON [notifications].[SmsLogs] ([DedupKey] ASC)
        WHERE ([DedupKey] IS NOT NULL);
    PRINT N'Created index UX_SmsLogs_DedupKey';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SmsLogs_CreatedAt' AND object_id = OBJECT_ID(N'[notifications].[SmsLogs]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_SmsLogs_CreatedAt]
        ON [notifications].[SmsLogs] ([CreatedAt] DESC);
    PRINT N'Created index IX_SmsLogs_CreatedAt';
END
GO

-- Tables/notifications/EmailLogs.sql
-- Every email the notification service tried to send. The address is stored masked (pr***@gmail.com).
-- Status: 0 = Sending, 1 = Sent, 2 = Failed, 3 = Skipped (switched off by the user's preferences).
-- DedupKey (outbox message id + ":email") stops a re-delivered message from sending the email twice.
IF OBJECT_ID(N'[notifications].[EmailLogs]', N'U') IS NULL
BEGIN
    CREATE TABLE [notifications].[EmailLogs]
    (
        [Id]           BIGINT          IDENTITY (1, 1) NOT NULL,
        [UserId]       BIGINT          NULL,
        [TemplateCode] VARCHAR (60)    NOT NULL,
        [EmailMasked]  NVARCHAR (256)  NOT NULL,
        [Subject]      NVARCHAR (200)  NOT NULL,
        [Status]       TINYINT         NOT NULL,
        [Error]        NVARCHAR (500)  NULL,
        [DedupKey]     VARCHAR (100)   NULL,
        [CreatedAt]    DATETIME2 (3)   NOT NULL CONSTRAINT [DF_EmailLogs_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CompletedAt]  DATETIME2 (3)   NULL,
        CONSTRAINT [PK_EmailLogs] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [CK_EmailLogs_Status] CHECK ([Status] IN (0, 1, 2, 3))
    );
    PRINT N'Created [notifications].[EmailLogs]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_EmailLogs_DedupKey' AND object_id = OBJECT_ID(N'[notifications].[EmailLogs]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_EmailLogs_DedupKey]
        ON [notifications].[EmailLogs] ([DedupKey] ASC)
        WHERE ([DedupKey] IS NOT NULL);
    PRINT N'Created index UX_EmailLogs_DedupKey';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_EmailLogs_CreatedAt' AND object_id = OBJECT_ID(N'[notifications].[EmailLogs]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_EmailLogs_CreatedAt]
        ON [notifications].[EmailLogs] ([CreatedAt] DESC);
    PRINT N'Created index IX_EmailLogs_CreatedAt';
END
GO

-- Tables/notifications/UserNotificationPreferences.sql
-- A user's choice per category ('orders', 'returns', 'reviews', 'support', 'account', 'offers'). No row = everything on.
-- Transactional templates (NotificationTemplates.IsTransactional = 1) ignore these switches. In-app is always on.
IF OBJECT_ID(N'[notifications].[UserNotificationPreferences]', N'U') IS NULL
BEGIN
    CREATE TABLE [notifications].[UserNotificationPreferences]
    (
        [UserId]       BIGINT        NOT NULL,
        [Category]     VARCHAR (20)  NOT NULL,
        [SmsEnabled]   BIT           NOT NULL,
        [EmailEnabled] BIT           NOT NULL,
        [UpdatedAt]    DATETIME2 (3) NOT NULL CONSTRAINT [DF_UserNotificationPreferences_UpdatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_UserNotificationPreferences] PRIMARY KEY CLUSTERED ([UserId] ASC, [Category] ASC),
        CONSTRAINT [FK_UserNotificationPreferences_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [CK_UserNotificationPreferences_Category] CHECK ([Category] IN ('orders', 'returns', 'reviews', 'support', 'account', 'offers'))
    );
    PRINT N'Created [notifications].[UserNotificationPreferences]';
END
GO

-- Tables/reviews/Reviews.sql
-- A buyer's rating and review of a product they bought (verified purchase: one review per delivered order line).
-- Status: 1 = Pending (waiting for moderation), 2 = Published, 3 = Rejected (RejectReason), 4 = Hidden (taken down by
-- an admin after publishing). Editing a review sends it back to Pending. Deleting is soft (IsDeleted); the buyer can
-- then review the line again.
-- ProductName / ProductSlug / ImageUrl / VariantText / ReviewerName are display snapshots taken when the review is
-- written (from the order line and the buyer's profile), so lists need no cross-schema reads.
-- Only Published reviews count in catalog.Products.AvgRating / RatingCount.
IF OBJECT_ID(N'[reviews].[Reviews]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [reviews].[Reviews]';
END
GO

-- One live review per order line (a deleted review frees the line).
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Reviews_OrderItem' AND object_id = OBJECT_ID(N'[reviews].[Reviews]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_Reviews_OrderItem]
        ON [reviews].[Reviews] ([OrderItemId] ASC)
        WHERE ([IsDeleted] = 0);
    PRINT N'Created index UX_Reviews_OrderItem';
END
GO

-- Product page list and the rating summary.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Reviews_ProductPublished' AND object_id = OBJECT_ID(N'[reviews].[Reviews]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Reviews_ProductPublished]
        ON [reviews].[Reviews] ([ProductId] ASC, [PublishedAt] DESC)
        INCLUDE ([Rating], [HelpfulCount], [ImageCount])
        WHERE ([Status] = 2 AND [IsDeleted] = 0);
    PRINT N'Created index IX_Reviews_ProductPublished';
END
GO

-- Admin moderation queue.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Reviews_Status' AND object_id = OBJECT_ID(N'[reviews].[Reviews]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Reviews_Status]
        ON [reviews].[Reviews] ([Status] ASC, [CreatedAt] ASC)
        WHERE ([IsDeleted] = 0);
    PRINT N'Created index IX_Reviews_Status';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Reviews_User' AND object_id = OBJECT_ID(N'[reviews].[Reviews]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Reviews_User]
        ON [reviews].[Reviews] ([UserId] ASC, [CreatedAt] DESC)
        WHERE ([IsDeleted] = 0);
    PRINT N'Created index IX_Reviews_User';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Reviews_Seller' AND object_id = OBJECT_ID(N'[reviews].[Reviews]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Reviews_Seller]
        ON [reviews].[Reviews] ([SellerId] ASC, [CreatedAt] DESC)
        WHERE ([IsDeleted] = 0);
    PRINT N'Created index IX_Reviews_Seller';
END
GO

-- Tables/reviews/ReviewImages.sql
-- Photos attached to a review (up to 5). Public storage (folder "reviews/u{userId}"), shown on the product page once
-- the review is published. FileKey is the storage key, Url the public URL.
IF OBJECT_ID(N'[reviews].[ReviewImages]', N'U') IS NULL
BEGIN
    CREATE TABLE [reviews].[ReviewImages]
    (
        [Id]          BIGINT         IDENTITY (1, 1) NOT NULL,
        [ReviewId]    BIGINT         NOT NULL,
        [FileKey]     NVARCHAR (400) NOT NULL,
        [Url]         NVARCHAR (500) NOT NULL,
        [ContentType] VARCHAR (50)   NOT NULL,
        [SortOrder]   INT            NOT NULL,
        [CreatedAt]   DATETIME2 (3)  NOT NULL CONSTRAINT [DF_ReviewImages_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_ReviewImages] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_ReviewImages_Reviews] FOREIGN KEY ([ReviewId]) REFERENCES [reviews].[Reviews] ([Id])
    );
    PRINT N'Created [reviews].[ReviewImages]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ReviewImages_Review' AND object_id = OBJECT_ID(N'[reviews].[ReviewImages]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ReviewImages_Review]
        ON [reviews].[ReviewImages] ([ReviewId] ASC, [SortOrder] ASC);
    PRINT N'Created index IX_ReviewImages_Review';
END
GO

-- Tables/reviews/ReviewVotes.sql
-- (link) "Helpful" votes: one per signed-in user per review (not on their own review). Reviews.HelpfulCount is kept
-- in step by reviews.usp_ReviewVote_Set.
IF OBJECT_ID(N'[reviews].[ReviewVotes]', N'U') IS NULL
BEGIN
    CREATE TABLE [reviews].[ReviewVotes]
    (
        [ReviewId]  BIGINT        NOT NULL,
        [UserId]    BIGINT        NOT NULL,
        [CreatedAt] DATETIME2 (3) NOT NULL CONSTRAINT [DF_ReviewVotes_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_ReviewVotes] PRIMARY KEY CLUSTERED ([ReviewId] ASC, [UserId] ASC),
        CONSTRAINT [FK_ReviewVotes_Reviews] FOREIGN KEY ([ReviewId]) REFERENCES [reviews].[Reviews] ([Id]),
        CONSTRAINT [FK_ReviewVotes_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id])
    );
    PRINT N'Created [reviews].[ReviewVotes]';
END
GO

-- Tables/reviews/SellerRatings.sql
-- The buyer's rating of the seller for one delivered seller order (packing, delivery, communication). One per seller
-- order; the buyer can change it. sellers.Sellers.Rating is the average of these (written by sellers.usp_Seller_SetRating).
IF OBJECT_ID(N'[reviews].[SellerRatings]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [reviews].[SellerRatings]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SellerRatings_Seller' AND object_id = OBJECT_ID(N'[reviews].[SellerRatings]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_SellerRatings_Seller]
        ON [reviews].[SellerRatings] ([SellerId] ASC)
        INCLUDE ([Rating]);
    PRINT N'Created index IX_SellerRatings_Seller';
END
GO

-- Tables/reviews/ProductQuestions.sql
-- Product Q&A: a signed-in customer's question about a product. Published at once; an admin can hide it.
-- Status: 1 = Published, 2 = Hidden. SellerId is the product's seller (who answers it). ProductName / ProductSlug /
-- AskerName are display snapshots. AnswerCount counts published answers.
IF OBJECT_ID(N'[reviews].[ProductQuestions]', N'U') IS NULL
BEGIN
    CREATE TABLE [reviews].[ProductQuestions]
    (
        [Id]             BIGINT         IDENTITY (1, 1) NOT NULL,
        [ProductId]      BIGINT         NOT NULL,
        [SellerId]       BIGINT         NOT NULL,
        [UserId]         BIGINT         NOT NULL,
        [AskerName]      NVARCHAR (60)  NOT NULL,
        [ProductName]    NVARCHAR (200) NOT NULL,
        [ProductSlug]    VARCHAR (160)  NULL,
        [Question]       NVARCHAR (500) NOT NULL,
        [Status]         TINYINT        NOT NULL CONSTRAINT [DF_ProductQuestions_Status] DEFAULT (1),
        [AnswerCount]    INT            NOT NULL CONSTRAINT [DF_ProductQuestions_AnswerCount] DEFAULT (0),
        [LastAnsweredAt] DATETIME2 (3)  NULL,
        [ModeratedBy]    BIGINT         NULL,
        [ModeratedAt]    DATETIME2 (3)  NULL,
        [CreatedAt]      DATETIME2 (3)  NOT NULL CONSTRAINT [DF_ProductQuestions_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_ProductQuestions] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_ProductQuestions_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id]),
        CONSTRAINT [FK_ProductQuestions_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [FK_ProductQuestions_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [CK_ProductQuestions_Status] CHECK ([Status] IN (1, 2)),
        CONSTRAINT [CK_ProductQuestions_AnswerCount] CHECK ([AnswerCount] >= 0)
    );
    PRINT N'Created [reviews].[ProductQuestions]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ProductQuestions_Product' AND object_id = OBJECT_ID(N'[reviews].[ProductQuestions]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ProductQuestions_Product]
        ON [reviews].[ProductQuestions] ([ProductId] ASC, [CreatedAt] DESC)
        WHERE ([Status] = 1);
    PRINT N'Created index IX_ProductQuestions_Product';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ProductQuestions_Seller' AND object_id = OBJECT_ID(N'[reviews].[ProductQuestions]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ProductQuestions_Seller]
        ON [reviews].[ProductQuestions] ([SellerId] ASC, [AnswerCount] ASC, [CreatedAt] DESC);
    PRINT N'Created index IX_ProductQuestions_Seller';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ProductQuestions_User' AND object_id = OBJECT_ID(N'[reviews].[ProductQuestions]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ProductQuestions_User]
        ON [reviews].[ProductQuestions] ([UserId] ASC, [CreatedAt] DESC);
    PRINT N'Created index IX_ProductQuestions_User';
END
GO

-- Tables/reviews/ProductAnswers.sql
-- Answers to product questions, by the product's seller (AuthorType 1, SellerId set) or by VIENTO staff (AuthorType 2,
-- shown as "VIENTO"). Status: 1 = Published, 2 = Hidden (by an admin).
IF OBJECT_ID(N'[reviews].[ProductAnswers]', N'U') IS NULL
BEGIN
    CREATE TABLE [reviews].[ProductAnswers]
    (
        [Id]         BIGINT          IDENTITY (1, 1) NOT NULL,
        [QuestionId] BIGINT          NOT NULL,
        [UserId]     BIGINT          NOT NULL,
        [SellerId]   BIGINT          NULL,
        [AuthorType] TINYINT         NOT NULL,
        [AuthorName] NVARCHAR (150)  NOT NULL,
        [Answer]     NVARCHAR (1000) NOT NULL,
        [Status]     TINYINT         NOT NULL CONSTRAINT [DF_ProductAnswers_Status] DEFAULT (1),
        [CreatedAt]  DATETIME2 (3)   NOT NULL CONSTRAINT [DF_ProductAnswers_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [UpdatedAt]  DATETIME2 (3)   NULL,
        CONSTRAINT [PK_ProductAnswers] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_ProductAnswers_Questions] FOREIGN KEY ([QuestionId]) REFERENCES [reviews].[ProductQuestions] ([Id]),
        CONSTRAINT [FK_ProductAnswers_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [FK_ProductAnswers_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [CK_ProductAnswers_AuthorType] CHECK ([AuthorType] IN (1, 2) AND ([AuthorType] = 2 OR [SellerId] IS NOT NULL)),
        CONSTRAINT [CK_ProductAnswers_Status] CHECK ([Status] IN (1, 2))
    );
    PRINT N'Created [reviews].[ProductAnswers]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ProductAnswers_Question' AND object_id = OBJECT_ID(N'[reviews].[ProductAnswers]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_ProductAnswers_Question]
        ON [reviews].[ProductAnswers] ([QuestionId] ASC, [CreatedAt] ASC);
    PRINT N'Created index IX_ProductAnswers_Question';
END
GO

-- Tables/content/Banners.sql
-- Promotional banners shown on the storefront. Placement says where: 'home.hero' (main banner at the top of the home
-- page), 'home.promo' (the pair of promotional banners), 'home.feature' (wide product feature banner), or any other
-- lower-case code a home section points at. Only active banners inside their schedule (StartsAt/EndsAt, UTC) are shown.
-- Title: '|' starts a new line. {maxDiscount} is replaced by the biggest live discount; AltTitle is shown instead when
-- the title uses {maxDiscount} and nothing is discounted. Subtitle allows **bold**.
-- ImageUrl / LinkUrl: a site path ('/images/...', '/collections/...') or an absolute http(s) URL (uploaded images).
-- Theme: 'dark' (navy), 'light' (warm cream), 'photo' (full-bleed photo with dark overlay), 'cutout' (cut-out image on a
-- warm backdrop). PriceSource shows a live price: 'category:<slug>' (cheapest product) or 'product:<slug>'.
IF OBJECT_ID(N'[content].[Banners]', N'U') IS NULL
BEGIN
    CREATE TABLE [content].[Banners]
    (
        [Id]               INT             IDENTITY (1, 1) NOT NULL,
        [Placement]        VARCHAR (40)    NOT NULL,
        [Name]             NVARCHAR (100)  NOT NULL,
        [Eyebrow]          NVARCHAR (80)   NULL,
        [Title]            NVARCHAR (150)  NOT NULL,
        [AltTitle]         NVARCHAR (150)  NULL,
        [Subtitle]         NVARCHAR (400)  NULL,
        [ImageUrl]         NVARCHAR (500)  NULL,
        [MobileImageUrl]   NVARCHAR (500)  NULL,
        [ImageAlt]         NVARCHAR (200)  NULL,
        [LinkUrl]          NVARCHAR (500)  NULL,
        [CtaText]          NVARCHAR (60)   NULL,
        [SecondaryLinkUrl] NVARCHAR (500)  NULL,
        [SecondaryCtaText] NVARCHAR (60)   NULL,
        [Theme]            VARCHAR (20)    NOT NULL CONSTRAINT [DF_Banners_Theme] DEFAULT ('dark'),
        [AccentColour]     CHAR (7)        NULL,
        [PriceSource]      VARCHAR (160)   NULL,
        [SortOrder]        INT             NOT NULL CONSTRAINT [DF_Banners_SortOrder] DEFAULT (0),
        [StartsAt]         DATETIME2 (3)   NULL,
        [EndsAt]           DATETIME2 (3)   NULL,
        [IsActive]         BIT             NOT NULL CONSTRAINT [DF_Banners_IsActive] DEFAULT (1),
        [CreatedAt]        DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Banners_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy]        BIGINT          NULL,
        [UpdatedAt]        DATETIME2 (3)   NULL,
        [UpdatedBy]        BIGINT          NULL,
        [RowVer]           ROWVERSION      NOT NULL,
        CONSTRAINT [PK_Banners] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [CK_Banners_Theme] CHECK ([Theme] IN ('dark', 'light', 'photo', 'cutout')),
        CONSTRAINT [CK_Banners_Placement] CHECK ([Placement] NOT LIKE '%[^a-z0-9._-]%' AND LEN([Placement]) >= 3),
        CONSTRAINT [CK_Banners_AccentColour] CHECK ([AccentColour] IS NULL OR [AccentColour] LIKE '#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]'),
        CONSTRAINT [CK_Banners_Schedule] CHECK ([EndsAt] IS NULL OR [StartsAt] IS NULL OR [EndsAt] > [StartsAt])
    );
    PRINT N'Created [content].[Banners]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Banners_Placement' AND object_id = OBJECT_ID(N'[content].[Banners]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Banners_Placement]
        ON [content].[Banners] ([Placement] ASC, [SortOrder] ASC)
        INCLUDE ([IsActive], [StartsAt], [EndsAt]);
    PRINT N'Created index IX_Banners_Placement';
END
GO

-- Tables/content/HomeSections.sql
-- The blocks of the home page, in SortOrder. Page is 'home' for now (other landing pages can reuse the table later).
-- Type decides how the storefront draws the block:
--   'hero'           main banner(s) from Placement; 'scene' items are the cut-out pictures (up to 3) and quick links
--   'category_strip' every top-level category; Title may contain {categoryCount}
--   'category_tiles' 'tile' items (picture, title, button text, link; Variant 'contain' = cut-out picture)
--   'product_row'    a short product row from SourceRule
--   'banner_pair'    the banners of Placement side by side
--   'product_tabs'   best deals / one tab per category / new arrivals (SourceRule.limit)
--   'feature_banner' one wide banner from Placement, with 'spec' and 'chip' items (Subtitle = the chips heading)
--   'product_feed'   endless product grid from SourceRule
--   'seller_cta'     "sell on VIENTo" call-to-action with 'perk' items; Subtitle may contain {sellerCount}
--   'testimonials'   'testimonial' items (Title = name, Subtitle = who, Body = quote)
--   'promise'        'perk' items
--   'support'        'contact' items (Body may contain {{setting.key}}, e.g. {{support.email}})
--   'trust_bar'      'trust' items (icon, title, text, colour)
--   'rich_text'      Body as Markdown
-- SourceRule (JSON, product blocks): {"featured":true,"sort":"newest","category":"home-kitchen","inStock":true,
-- "limit":6,"pageSize":24,"showMaxDiscount":true}. Unknown keys are ignored.
IF OBJECT_ID(N'[content].[HomeSections]', N'U') IS NULL
BEGIN
    CREATE TABLE [content].[HomeSections]
    (
        [Id]         INT             IDENTITY (1, 1) NOT NULL,
        [Page]       VARCHAR (30)    NOT NULL CONSTRAINT [DF_HomeSections_Page] DEFAULT ('home'),
        [Type]       VARCHAR (30)    NOT NULL,
        [Name]       NVARCHAR (100)  NOT NULL,
        [Eyebrow]    NVARCHAR (80)   NULL,
        [Title]      NVARCHAR (200)  NULL,
        [Subtitle]   NVARCHAR (400)  NULL,
        [Body]       NVARCHAR (MAX)  NULL,
        [LinkUrl]    NVARCHAR (500)  NULL,
        [LinkText]   NVARCHAR (60)   NULL,
        [Placement]  VARCHAR (40)    NULL,
        [SourceRule] NVARCHAR (1000) NULL,
        [SortOrder]  INT             NOT NULL CONSTRAINT [DF_HomeSections_SortOrder] DEFAULT (0),
        [IsActive]   BIT             NOT NULL CONSTRAINT [DF_HomeSections_IsActive] DEFAULT (1),
        [StartsAt]   DATETIME2 (3)   NULL,
        [EndsAt]     DATETIME2 (3)   NULL,
        [CreatedAt]  DATETIME2 (3)   NOT NULL CONSTRAINT [DF_HomeSections_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy]  BIGINT          NULL,
        [UpdatedAt]  DATETIME2 (3)   NULL,
        [UpdatedBy]  BIGINT          NULL,
        [RowVer]     ROWVERSION      NOT NULL,
        CONSTRAINT [PK_HomeSections] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [CK_HomeSections_Type] CHECK ([Type] IN ('hero', 'category_strip', 'category_tiles', 'product_row', 'banner_pair',
            'product_tabs', 'feature_banner', 'product_feed', 'seller_cta', 'testimonials', 'promise', 'support', 'trust_bar', 'rich_text')),
        CONSTRAINT [CK_HomeSections_SourceRule] CHECK ([SourceRule] IS NULL OR ISJSON([SourceRule]) = 1),
        CONSTRAINT [CK_HomeSections_Schedule] CHECK ([EndsAt] IS NULL OR [StartsAt] IS NULL OR [EndsAt] > [StartsAt])
    );
    PRINT N'Created [content].[HomeSections]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_HomeSections_Page' AND object_id = OBJECT_ID(N'[content].[HomeSections]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_HomeSections_Page]
        ON [content].[HomeSections] ([Page] ASC, [SortOrder] ASC);
    PRINT N'Created index IX_HomeSections_Page';
END
GO

-- Tables/content/HomeSectionItems.sql
-- The entries inside a home section: tiles, testimonials, perks, specs, chips, contact cards, trust icons, hero scene
-- pictures. Saved together with their section (the list is replaced on every save).
-- ItemType: 'tile', 'scene', 'testimonial', 'perk', 'spec', 'chip', 'contact', 'trust', 'link'.
-- IconKey: a name from the storefront's icon list (e.g. 'truck', 'badge-check'). Variant: drawing option ('cover',
-- 'contain'). Colour: '#rrggbb'.
IF OBJECT_ID(N'[content].[HomeSectionItems]', N'U') IS NULL
BEGIN
    CREATE TABLE [content].[HomeSectionItems]
    (
        [Id]        INT             IDENTITY (1, 1) NOT NULL,
        [SectionId] INT             NOT NULL,
        [ItemType]  VARCHAR (20)    NOT NULL,
        [Title]     NVARCHAR (150)  NULL,
        [Subtitle]  NVARCHAR (300)  NULL,
        [Body]      NVARCHAR (1000) NULL,
        [ImageUrl]  NVARCHAR (500)  NULL,
        [ImageAlt]  NVARCHAR (200)  NULL,
        [LinkUrl]   NVARCHAR (500)  NULL,
        [CtaText]   NVARCHAR (60)   NULL,
        [IconKey]   VARCHAR (40)    NULL,
        [Colour]    CHAR (7)        NULL,
        [Variant]   VARCHAR (20)    NULL,
        [SortOrder] INT             NOT NULL CONSTRAINT [DF_HomeSectionItems_SortOrder] DEFAULT (0),
        [IsActive]  BIT             NOT NULL CONSTRAINT [DF_HomeSectionItems_IsActive] DEFAULT (1),
        [CreatedAt] DATETIME2 (3)   NOT NULL CONSTRAINT [DF_HomeSectionItems_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_HomeSectionItems] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_HomeSectionItems_HomeSections] FOREIGN KEY ([SectionId]) REFERENCES [content].[HomeSections] ([Id]) ON DELETE CASCADE,
        CONSTRAINT [CK_HomeSectionItems_ItemType] CHECK ([ItemType] IN ('tile', 'scene', 'testimonial', 'perk', 'spec', 'chip', 'contact', 'trust', 'link')),
        CONSTRAINT [CK_HomeSectionItems_Colour] CHECK ([Colour] IS NULL OR [Colour] LIKE '#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]')
    );
    PRINT N'Created [content].[HomeSectionItems]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_HomeSectionItems_Section' AND object_id = OBJECT_ID(N'[content].[HomeSectionItems]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_HomeSectionItems_Section]
        ON [content].[HomeSectionItems] ([SectionId] ASC, [SortOrder] ASC);
    PRINT N'Created index IX_HomeSectionItems_Section';
END
GO

-- Tables/content/CmsPages.sql
-- Static pages: About, Terms, Privacy, Returns, Shipping, FAQ and any page the admin adds. Body is Markdown (headings,
-- paragraphs, lists, bold/italic, links, images); the storefront renders it without raw HTML.
-- PageGroup: 'info' (about), 'policy' (listed in the policies side menu at /policies/{slug}), 'help' (FAQ / help centre).
-- IsSystem pages are linked from the site footer: they cannot be deleted and their slug cannot change.
IF OBJECT_ID(N'[content].[CmsPages]', N'U') IS NULL
BEGIN
    CREATE TABLE [content].[CmsPages]
    (
        [Id]              INT             IDENTITY (1, 1) NOT NULL,
        [Slug]            VARCHAR (80)    NOT NULL,
        [Title]           NVARCHAR (150)  NOT NULL,
        [MetaDescription] NVARCHAR (300)  NULL,
        [Body]            NVARCHAR (MAX)  NOT NULL,
        [PageGroup]       VARCHAR (20)    NOT NULL CONSTRAINT [DF_CmsPages_PageGroup] DEFAULT ('info'),
        [SortOrder]       INT             NOT NULL CONSTRAINT [DF_CmsPages_SortOrder] DEFAULT (0),
        [IsPublished]     BIT             NOT NULL CONSTRAINT [DF_CmsPages_IsPublished] DEFAULT (0),
        [IsSystem]        BIT             NOT NULL CONSTRAINT [DF_CmsPages_IsSystem] DEFAULT (0),
        [PublishedAt]     DATETIME2 (3)   NULL,
        [CreatedAt]       DATETIME2 (3)   NOT NULL CONSTRAINT [DF_CmsPages_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy]       BIGINT          NULL,
        [UpdatedAt]       DATETIME2 (3)   NULL,
        [UpdatedBy]       BIGINT          NULL,
        [RowVer]          ROWVERSION      NOT NULL,
        CONSTRAINT [PK_CmsPages] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [UQ_CmsPages_Slug] UNIQUE NONCLUSTERED ([Slug] ASC),
        CONSTRAINT [CK_CmsPages_Slug] CHECK ([Slug] NOT LIKE '%[^a-z0-9-]%' AND LEN([Slug]) >= 2),
        CONSTRAINT [CK_CmsPages_PageGroup] CHECK ([PageGroup] IN ('info', 'policy', 'help'))
    );
    PRINT N'Created [content].[CmsPages]';
END
GO

-- Tables/content/PlatformSettings.sql
-- Platform settings edited by admins (settings.manage): support contact details, announcement bar, social links,
-- WhatsApp chat and so on. Keys are seeded; admins change values only.
-- ValueType: 'text', 'multiline' (one entry per line), 'bool' ('true'/'false'), 'int', 'url', 'email', 'phone'.
-- IsPublic = 1: sent to the storefront (GET /settings). Private settings are visible to admins only.
IF OBJECT_ID(N'[content].[PlatformSettings]', N'U') IS NULL
BEGIN
    CREATE TABLE [content].[PlatformSettings]
    (
        [Key]         VARCHAR (80)    NOT NULL,
        [Value]       NVARCHAR (2000) NOT NULL CONSTRAINT [DF_PlatformSettings_Value] DEFAULT (N''),
        [ValueType]   VARCHAR (10)    NOT NULL CONSTRAINT [DF_PlatformSettings_ValueType] DEFAULT ('text'),
        [GroupName]   VARCHAR (30)    NOT NULL,
        [Label]       NVARCHAR (100)  NOT NULL,
        [Description] NVARCHAR (300)  NULL,
        [IsPublic]    BIT             NOT NULL CONSTRAINT [DF_PlatformSettings_IsPublic] DEFAULT (0),
        [SortOrder]   INT             NOT NULL CONSTRAINT [DF_PlatformSettings_SortOrder] DEFAULT (0),
        [UpdatedAt]   DATETIME2 (3)   NULL,
        [UpdatedBy]   BIGINT          NULL,
        [RowVer]      ROWVERSION      NOT NULL,
        CONSTRAINT [PK_PlatformSettings] PRIMARY KEY CLUSTERED ([Key] ASC),
        CONSTRAINT [CK_PlatformSettings_ValueType] CHECK ([ValueType] IN ('text', 'multiline', 'bool', 'int', 'url', 'email', 'phone')),
        CONSTRAINT [CK_PlatformSettings_Key] CHECK ([Key] NOT LIKE '%[^a-zA-Z0-9._]%')
    );
    PRINT N'Created [content].[PlatformSettings]';
END
GO

-- Tables/support/Tickets.sql
-- A support ticket raised by a buyer or a seller, handled by the VIENTO support team (admins with support.manage).
-- TicketNumber = "TK" + yyMM + 6-digit number derived from Id (TK2612000123).
-- RequesterType: 1 = Customer, 2 = Seller (UserId is the seller's owner login; SellerId is set).
-- Category: order, delivery, return_refund, payment, account, product, seller_payout, seller_account, other.
-- Status: 1 = Open (waiting for support), 2 = InProgress, 3 = AwaitingRequester (support replied), 4 = Resolved,
--         5 = Closed (final; resolved tickets are closed automatically after Support:AutoCloseDays).
-- Priority: 1 = Low, 2 = Normal, 3 = High, 4 = Urgent. LastReplyBy: 1 = Requester, 2 = Agent.
-- The requester's name, mobile and email and the order numbers are snapshots taken when the ticket is raised
-- (OrderId is checked against the requester's own orders by the API).
IF OBJECT_ID(N'[support].[Tickets]', N'U') IS NULL
BEGIN
    CREATE TABLE [support].[Tickets]
    (
        [Id]               BIGINT          IDENTITY (1, 1) NOT NULL,
        [TicketNumber]     VARCHAR (16)    NOT NULL,
        [UserId]           BIGINT          NOT NULL,
        [RequesterType]    TINYINT         NOT NULL,
        [RequesterName]    NVARCHAR (150)  NOT NULL,
        [RequesterMobile]  VARCHAR (16)    NULL,
        [RequesterEmail]   NVARCHAR (254)  NULL,
        [SellerId]         BIGINT          NULL,
        [SellerName]       NVARCHAR (150)  NULL,
        [OrderId]          BIGINT          NULL,
        [OrderNumber]      VARCHAR (16)    NULL,
        [SubOrderNumber]   VARCHAR (24)    NULL,
        [Category]         VARCHAR (20)    NOT NULL,
        [Subject]          NVARCHAR (200)  NOT NULL,
        [Status]           TINYINT         NOT NULL CONSTRAINT [DF_Tickets_Status] DEFAULT (1),
        [Priority]         TINYINT         NOT NULL CONSTRAINT [DF_Tickets_Priority] DEFAULT (2),
        [AssignedToUserId] BIGINT          NULL,
        [AssignedToName]   NVARCHAR (150)  NULL,
        [MessageCount]     INT             NOT NULL CONSTRAINT [DF_Tickets_MessageCount] DEFAULT (0),
        [LastMessageAt]    DATETIME2 (3)   NOT NULL,
        [LastReplyBy]      TINYINT         NOT NULL CONSTRAINT [DF_Tickets_LastReplyBy] DEFAULT (1),
        [FirstResponseAt]  DATETIME2 (3)   NULL,
        [ResolvedAt]       DATETIME2 (3)   NULL,
        [ClosedAt]         DATETIME2 (3)   NULL,
        [CreatedAt]        DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Tickets_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy]        BIGINT          NULL,
        [UpdatedAt]        DATETIME2 (3)   NULL,
        [UpdatedBy]        BIGINT          NULL,
        [RowVer]           ROWVERSION      NOT NULL,
        CONSTRAINT [PK_Tickets] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [UQ_Tickets_TicketNumber] UNIQUE NONCLUSTERED ([TicketNumber] ASC),
        CONSTRAINT [FK_Tickets_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [FK_Tickets_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [FK_Tickets_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
        CONSTRAINT [FK_Tickets_AssignedTo] FOREIGN KEY ([AssignedToUserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [CK_Tickets_RequesterType] CHECK ([RequesterType] IN (1, 2)),
        CONSTRAINT [CK_Tickets_Seller] CHECK ([RequesterType] = 1 OR [SellerId] IS NOT NULL),
        CONSTRAINT [CK_Tickets_Category] CHECK ([Category] IN ('order', 'delivery', 'return_refund', 'payment', 'account', 'product',
                                                              'seller_payout', 'seller_account', 'other')),
        CONSTRAINT [CK_Tickets_Status] CHECK ([Status] BETWEEN 1 AND 5),
        CONSTRAINT [CK_Tickets_Priority] CHECK ([Priority] BETWEEN 1 AND 4),
        CONSTRAINT [CK_Tickets_LastReplyBy] CHECK ([LastReplyBy] IN (1, 2))
    );
    PRINT N'Created [support].[Tickets]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Tickets_User' AND object_id = OBJECT_ID(N'[support].[Tickets]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Tickets_User]
        ON [support].[Tickets] ([UserId] ASC, [RequesterType] ASC, [LastMessageAt] DESC);
    PRINT N'Created index IX_Tickets_User';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Tickets_Queue' AND object_id = OBJECT_ID(N'[support].[Tickets]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Tickets_Queue]
        ON [support].[Tickets] ([Status] ASC, [LastMessageAt] DESC)
        INCLUDE ([Priority], [AssignedToUserId], [Category], [RequesterType]);
    PRINT N'Created index IX_Tickets_Queue';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Tickets_Order' AND object_id = OBJECT_ID(N'[support].[Tickets]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Tickets_Order]
        ON [support].[Tickets] ([OrderId] ASC)
        WHERE ([OrderId] IS NOT NULL);
    PRINT N'Created index IX_Tickets_Order';
END
GO

-- Tables/support/TicketMessages.sql
-- The conversation on a ticket, oldest first. AuthorRole: 1 = Requester, 2 = Agent (support team), 3 = System
-- (status, priority and assignment changes). IsInternal = 1: a support-team note (or an assignment/priority change),
-- never shown to the requester.
-- AuthorName is a snapshot (the requester sees agents as "VIENTO Support").
IF OBJECT_ID(N'[support].[TicketMessages]', N'U') IS NULL
BEGIN
    CREATE TABLE [support].[TicketMessages]
    (
        [Id]           BIGINT          IDENTITY (1, 1) NOT NULL,
        [TicketId]     BIGINT          NOT NULL,
        [AuthorUserId] BIGINT          NULL,
        [AuthorRole]   TINYINT         NOT NULL,
        [AuthorName]   NVARCHAR (150)  NULL,
        [Body]         NVARCHAR (4000) NOT NULL,
        [IsInternal]   BIT             NOT NULL CONSTRAINT [DF_TicketMessages_IsInternal] DEFAULT (0),
        [CreatedAt]    DATETIME2 (3)   NOT NULL CONSTRAINT [DF_TicketMessages_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_TicketMessages] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_TicketMessages_Tickets] FOREIGN KEY ([TicketId]) REFERENCES [support].[Tickets] ([Id]),
        CONSTRAINT [FK_TicketMessages_Users] FOREIGN KEY ([AuthorUserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [CK_TicketMessages_AuthorRole] CHECK ([AuthorRole] IN (1, 2, 3)),
        CONSTRAINT [CK_TicketMessages_Internal] CHECK ([IsInternal] = 0 OR [AuthorRole] IN (2, 3))
    );
    PRINT N'Created [support].[TicketMessages]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_TicketMessages_Ticket' AND object_id = OBJECT_ID(N'[support].[TicketMessages]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_TicketMessages_Ticket]
        ON [support].[TicketMessages] ([TicketId] ASC, [Id] ASC);
    PRINT N'Created index IX_TicketMessages_Ticket';
END
GO

-- Tables/support/TicketAttachments.sql
-- Files attached to a ticket message (photos or PDFs; private storage under tickets/, served through authorised
-- endpoints only). The API checks the file content (magic bytes) and the size before saving.
IF OBJECT_ID(N'[support].[TicketAttachments]', N'U') IS NULL
BEGIN
    CREATE TABLE [support].[TicketAttachments]
    (
        [Id]          BIGINT         IDENTITY (1, 1) NOT NULL,
        [TicketId]    BIGINT         NOT NULL,
        [MessageId]   BIGINT         NOT NULL,
        [FileKey]     NVARCHAR (400) NOT NULL,
        [FileName]    NVARCHAR (150) NOT NULL,
        [ContentType] VARCHAR (50)   NOT NULL,
        [SizeBytes]   BIGINT         NOT NULL,
        [CreatedAt]   DATETIME2 (3)  NOT NULL CONSTRAINT [DF_TicketAttachments_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_TicketAttachments] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_TicketAttachments_Tickets] FOREIGN KEY ([TicketId]) REFERENCES [support].[Tickets] ([Id]),
        CONSTRAINT [FK_TicketAttachments_Messages] FOREIGN KEY ([MessageId]) REFERENCES [support].[TicketMessages] ([Id]),
        CONSTRAINT [CK_TicketAttachments_Size] CHECK ([SizeBytes] > 0)
    );
    PRINT N'Created [support].[TicketAttachments]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_TicketAttachments_Ticket' AND object_id = OBJECT_ID(N'[support].[TicketAttachments]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_TicketAttachments_Ticket]
        ON [support].[TicketAttachments] ([TicketId] ASC, [MessageId] ASC);
    PRINT N'Created index IX_TicketAttachments_Ticket';
END
GO

PRINT N'--- Table types ---';
GO

-- Types/reviews/ReviewImageTvp.sql
-- Photos of a review being saved (already stored in public storage by the API). Replaces the review's photo list.
IF TYPE_ID(N'[reviews].[ReviewImageTvp]') IS NULL
BEGIN
    CREATE TYPE [reviews].[ReviewImageTvp] AS TABLE
    (
        [FileKey]     NVARCHAR (400) NOT NULL,
        [Url]         NVARCHAR (500) NOT NULL,
        [ContentType] VARCHAR (50)   NOT NULL,
        [SortOrder]   INT            NOT NULL,
        PRIMARY KEY ([SortOrder])
    );
    PRINT N'Created type [reviews].[ReviewImageTvp]';
END
GO

-- Types/content/HomeSectionItemTvp.sql
-- The items of a home section, saved with it (content.usp_HomeSection_Save replaces the section's item list).
IF TYPE_ID(N'[content].[HomeSectionItemTvp]') IS NULL
BEGIN
    CREATE TYPE [content].[HomeSectionItemTvp] AS TABLE
    (
        [SortOrder] INT             NOT NULL,
        [ItemType]  VARCHAR (20)    NOT NULL,
        [Title]     NVARCHAR (150)  NULL,
        [Subtitle]  NVARCHAR (300)  NULL,
        [Body]      NVARCHAR (1000) NULL,
        [ImageUrl]  NVARCHAR (500)  NULL,
        [ImageAlt]  NVARCHAR (200)  NULL,
        [LinkUrl]   NVARCHAR (500)  NULL,
        [CtaText]   NVARCHAR (60)   NULL,
        [IconKey]   VARCHAR (40)    NULL,
        [Colour]    CHAR (7)        NULL,
        [Variant]   VARCHAR (20)    NULL,
        [IsActive]  BIT             NOT NULL,
        PRIMARY KEY ([SortOrder])
    );
    PRINT N'Created type [content].[HomeSectionItemTvp]';
END
GO

-- Types/support/TicketAttachmentTvp.sql
-- Files attached to a new ticket message (already saved to private storage by the API).
IF TYPE_ID(N'[support].[TicketAttachmentTvp]') IS NULL
BEGIN
    CREATE TYPE [support].[TicketAttachmentTvp] AS TABLE
    (
        [FileKey]     NVARCHAR (400) NOT NULL,
        [FileName]    NVARCHAR (150) NOT NULL,
        [ContentType] VARCHAR (50)   NOT NULL,
        [SizeBytes]   BIGINT         NOT NULL,
        [SortOrder]   INT            NOT NULL,
        PRIMARY KEY ([SortOrder])
    );
    PRINT N'Created type [support].[TicketAttachmentTvp]';
END
GO

PRINT N'--- Stored procedures ---';
GO

-- Stored Procedures/notifications/usp_DeliveryLog_Begin.sql
-- Starts an SMS (@Channel 1) or email (@Channel 2) delivery log row before the API calls the provider.
-- Idempotent on @DedupKey: if a row already exists and was Sent or Skipped, Proceed = 0 (do not send again); if it
-- Failed or is still Sending (a crash mid-send), the row is reused and Proceed = 1.
-- @Status 3 (Skipped by the user's preferences) records a finished row straight away and returns Proceed = 0.
-- Results: LogId, Proceed.
CREATE OR ALTER PROCEDURE [notifications].[usp_DeliveryLog_Begin]
    @Channel       TINYINT,
    @UserId        BIGINT          = NULL,
    @TemplateCode  VARCHAR (60),
    @Recipient     NVARCHAR (256),
    @Subject       NVARCHAR (200)  = NULL,
    @Body          NVARCHAR (1000) = NULL,
    @DltTemplateId VARCHAR (30)    = NULL,
    @DedupKey      VARCHAR (100)   = NULL,
    @Status        TINYINT         = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Channel NOT IN (1, 2)
        THROW 63400, N'Notifications.InvalidChannel|Delivery logs are kept for SMS and email only.', 1;
    IF @Status NOT IN (0, 3)
        THROW 63400, N'Notifications.InvalidStatus|A delivery log starts as Sending or Skipped.', 1;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Id BIGINT, @Existing TINYINT;

    BEGIN TRAN;

    IF @Channel = 1
    BEGIN
        IF @DedupKey IS NOT NULL
            SELECT @Id = [Id], @Existing = [Status] FROM [notifications].[SmsLogs] WITH (UPDLOCK, HOLDLOCK) WHERE [DedupKey] = @DedupKey;

        IF @Id IS NULL
        BEGIN
            INSERT INTO [notifications].[SmsLogs] ([UserId], [TemplateCode], [DltTemplateId], [MobileMasked], [Body], [Status], [DedupKey],
                                                   [CreatedAt], [CompletedAt])
            VALUES (@UserId, @TemplateCode, @DltTemplateId, LEFT(@Recipient, 20), ISNULL(LEFT(@Body, 1000), N''), @Status, @DedupKey,
                    @Now, CASE WHEN @Status = 3 THEN @Now END);
            SET @Id = SCOPE_IDENTITY();
        END
        ELSE IF @Existing IN (0, 2) AND @Status = 0
            UPDATE [notifications].[SmsLogs] SET [Status] = 0, [Error] = NULL, [Body] = ISNULL(LEFT(@Body, 1000), N'') WHERE [Id] = @Id;
    END
    ELSE
    BEGIN
        IF @DedupKey IS NOT NULL
            SELECT @Id = [Id], @Existing = [Status] FROM [notifications].[EmailLogs] WITH (UPDLOCK, HOLDLOCK) WHERE [DedupKey] = @DedupKey;

        IF @Id IS NULL
        BEGIN
            INSERT INTO [notifications].[EmailLogs] ([UserId], [TemplateCode], [EmailMasked], [Subject], [Status], [DedupKey],
                                                     [CreatedAt], [CompletedAt])
            VALUES (@UserId, @TemplateCode, @Recipient, ISNULL(LEFT(@Subject, 200), N''), @Status, @DedupKey,
                    @Now, CASE WHEN @Status = 3 THEN @Now END);
            SET @Id = SCOPE_IDENTITY();
        END
        ELSE IF @Existing IN (0, 2) AND @Status = 0
            UPDATE [notifications].[EmailLogs] SET [Status] = 0, [Error] = NULL WHERE [Id] = @Id;
    END

    COMMIT;

    SELECT @Id AS [LogId],
           CAST(CASE WHEN @Status = 0 AND (@Existing IS NULL OR @Existing IN (0, 2)) THEN 1 ELSE 0 END AS BIT) AS [Proceed];
END
GO

-- Stored Procedures/notifications/usp_DeliveryLog_Complete.sql
-- Finishes a delivery log row: @Status 1 = Sent, 2 = Failed (with @Error).
CREATE OR ALTER PROCEDURE [notifications].[usp_DeliveryLog_Complete]
    @Channel TINYINT,
    @LogId   BIGINT,
    @Status  TINYINT,
    @Error   NVARCHAR (500) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @Status NOT IN (1, 2)
        THROW 63400, N'Notifications.InvalidStatus|A delivery can only finish as Sent or Failed.', 1;

    IF @Channel = 1
        UPDATE [notifications].[SmsLogs]
        SET [Status] = @Status, [Error] = LEFT(@Error, 500), [CompletedAt] = SYSUTCDATETIME()
        WHERE [Id] = @LogId;
    ELSE
        UPDATE [notifications].[EmailLogs]
        SET [Status] = @Status, [Error] = LEFT(@Error, 500), [CompletedAt] = SYSUTCDATETIME()
        WHERE [Id] = @LogId;
END
GO

-- Stored Procedures/notifications/usp_DeliveryLog_List.sql
-- Admin: SMS (@Channel 1) or email (@Channel 2) delivery log, newest first. Filters: @Status, @TemplateCode,
-- @UserId, @Search (masked recipient, text or subject), @From/@To (UTC).
CREATE OR ALTER PROCEDURE [notifications].[usp_DeliveryLog_List]
    @Channel      TINYINT,
    @Status       TINYINT        = NULL,
    @TemplateCode VARCHAR (60)   = NULL,
    @UserId       BIGINT         = NULL,
    @Search       NVARCHAR (100) = NULL,
    @From         DATETIME2 (3)  = NULL,
    @To           DATETIME2 (3)  = NULL,
    @PageNumber   INT            = 1,
    @PageSize     INT            = 20,
    @SortBy       VARCHAR (20)   = NULL,
    @SortDir      VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;

    IF @Channel = 1
    BEGIN
        SELECT l.[Id], CAST(1 AS TINYINT) AS [Channel], l.[UserId], l.[TemplateCode], l.[MobileMasked] AS [Recipient],
               CAST(NULL AS NVARCHAR (200)) AS [Subject], l.[Body], l.[DltTemplateId], l.[Status], l.[Error], l.[CreatedAt], l.[CompletedAt]
        FROM [notifications].[SmsLogs] l
        WHERE (@Status IS NULL OR l.[Status] = @Status)
          AND (@TemplateCode IS NULL OR l.[TemplateCode] = @TemplateCode)
          AND (@UserId IS NULL OR l.[UserId] = @UserId)
          AND (@From IS NULL OR l.[CreatedAt] >= @From)
          AND (@To IS NULL OR l.[CreatedAt] < @To)
          AND (@Pattern IS NULL OR l.[MobileMasked] LIKE @Pattern OR l.[Body] LIKE @Pattern)
        ORDER BY l.[Id] DESC
        OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

        SELECT COUNT(*) AS [TotalCount]
        FROM [notifications].[SmsLogs] l
        WHERE (@Status IS NULL OR l.[Status] = @Status)
          AND (@TemplateCode IS NULL OR l.[TemplateCode] = @TemplateCode)
          AND (@UserId IS NULL OR l.[UserId] = @UserId)
          AND (@From IS NULL OR l.[CreatedAt] >= @From)
          AND (@To IS NULL OR l.[CreatedAt] < @To)
          AND (@Pattern IS NULL OR l.[MobileMasked] LIKE @Pattern OR l.[Body] LIKE @Pattern);
    END
    ELSE
    BEGIN
        SELECT l.[Id], CAST(2 AS TINYINT) AS [Channel], l.[UserId], l.[TemplateCode], l.[EmailMasked] AS [Recipient],
               l.[Subject], CAST(NULL AS NVARCHAR (1000)) AS [Body], CAST(NULL AS VARCHAR (30)) AS [DltTemplateId], l.[Status], l.[Error],
               l.[CreatedAt], l.[CompletedAt]
        FROM [notifications].[EmailLogs] l
        WHERE (@Status IS NULL OR l.[Status] = @Status)
          AND (@TemplateCode IS NULL OR l.[TemplateCode] = @TemplateCode)
          AND (@UserId IS NULL OR l.[UserId] = @UserId)
          AND (@From IS NULL OR l.[CreatedAt] >= @From)
          AND (@To IS NULL OR l.[CreatedAt] < @To)
          AND (@Pattern IS NULL OR l.[EmailMasked] LIKE @Pattern OR l.[Subject] LIKE @Pattern)
        ORDER BY l.[Id] DESC
        OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

        SELECT COUNT(*) AS [TotalCount]
        FROM [notifications].[EmailLogs] l
        WHERE (@Status IS NULL OR l.[Status] = @Status)
          AND (@TemplateCode IS NULL OR l.[TemplateCode] = @TemplateCode)
          AND (@UserId IS NULL OR l.[UserId] = @UserId)
          AND (@From IS NULL OR l.[CreatedAt] >= @From)
          AND (@To IS NULL OR l.[CreatedAt] < @To)
          AND (@Pattern IS NULL OR l.[EmailMasked] LIKE @Pattern OR l.[Subject] LIKE @Pattern);
    END
END
GO

-- Stored Procedures/notifications/usp_Notification_Create.sql
-- Adds an in-app notification. A row with the same @DedupKey already existing is not an error (a re-delivered outbox
-- message): nothing is added. Returns Id (NULL when it was a duplicate).
CREATE OR ALTER PROCEDURE [notifications].[usp_Notification_Create]
    @UserId       BIGINT,
    @TemplateCode VARCHAR (60),
    @Category     VARCHAR (20),
    @Title        NVARCHAR (200),
    @Body         NVARCHAR (1000),
    @Link         NVARCHAR (400) = NULL,
    @DedupKey     VARCHAR (100)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @DedupKey IS NOT NULL AND EXISTS (SELECT 1 FROM [notifications].[Notifications] WHERE [DedupKey] = @DedupKey)
    BEGIN
        SELECT CAST(NULL AS BIGINT) AS [Id];
        RETURN;
    END

    BEGIN TRY
        INSERT INTO [notifications].[Notifications] ([UserId], [TemplateCode], [Category], [Title], [Body], [Link], [DedupKey])
        VALUES (@UserId, @TemplateCode, @Category, LEFT(@Title, 200), LEFT(@Body, 1000), @Link, @DedupKey);
        SELECT CAST(SCOPE_IDENTITY() AS BIGINT) AS [Id];
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() IN (2601, 2627) -- a concurrent insert with the same DedupKey won
            SELECT CAST(NULL AS BIGINT) AS [Id];
        ELSE
            THROW;
    END CATCH
END
GO

-- Stored Procedures/notifications/usp_Notification_List.sql
-- A user's in-app notifications, newest first. @UnreadOnly = 1 for the unread tab.
-- Results: 1 rows, 2 TotalCount, 3 UnreadCount (all unread, whatever the filter).
CREATE OR ALTER PROCEDURE [notifications].[usp_Notification_List]
    @UserId     BIGINT,
    @UnreadOnly BIT          = 0,
    @Category   VARCHAR (20) = NULL,
    @PageNumber INT          = 1,
    @PageSize   INT          = 20,
    @SortBy     VARCHAR (20) = NULL,
    @SortDir    VARCHAR (4)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Id], [TemplateCode], [Category], [Title], [Body], [Link], [ReadAt], [CreatedAt]
    FROM [notifications].[Notifications]
    WHERE [UserId] = @UserId
      AND (@UnreadOnly = 0 OR [ReadAt] IS NULL)
      AND (@Category IS NULL OR [Category] = @Category)
    ORDER BY [Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [notifications].[Notifications]
    WHERE [UserId] = @UserId
      AND (@UnreadOnly = 0 OR [ReadAt] IS NULL)
      AND (@Category IS NULL OR [Category] = @Category);

    SELECT COUNT(*) AS [UnreadCount]
    FROM [notifications].[Notifications]
    WHERE [UserId] = @UserId AND [ReadAt] IS NULL;
END
GO

-- Stored Procedures/notifications/usp_Notification_MarkRead.sql
-- Marks one notification (@Id) or all of the user's notifications (@Id NULL) as read. Another user's id changes
-- nothing. Returns the remaining UnreadCount.
CREATE OR ALTER PROCEDURE [notifications].[usp_Notification_MarkRead]
    @UserId BIGINT,
    @Id     BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [notifications].[Notifications]
    SET [ReadAt] = SYSUTCDATETIME()
    WHERE [UserId] = @UserId
      AND [ReadAt] IS NULL
      AND (@Id IS NULL OR [Id] = @Id);

    SELECT COUNT(*) AS [UnreadCount]
    FROM [notifications].[Notifications]
    WHERE [UserId] = @UserId AND [ReadAt] IS NULL;
END
GO

-- Stored Procedures/notifications/usp_Notification_UnreadCount.sql
-- Number of unread in-app notifications for the bell badge, plus the newest id (lets the UI tell when to refresh).
CREATE OR ALTER PROCEDURE [notifications].[usp_Notification_UnreadCount]
    @UserId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        (SELECT COUNT(*) FROM [notifications].[Notifications] WHERE [UserId] = @UserId AND [ReadAt] IS NULL) AS [UnreadCount],
        (SELECT MAX([Id]) FROM [notifications].[Notifications] WHERE [UserId] = @UserId) AS [LatestId];
END
GO

-- Stored Procedures/notifications/usp_Preference_List.sql
-- A user's saved notification switches. Categories without a row are on (the API fills in the defaults).
CREATE OR ALTER PROCEDURE [notifications].[usp_Preference_List]
    @UserId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Category], [SmsEnabled], [EmailEnabled], [UpdatedAt]
    FROM [notifications].[UserNotificationPreferences]
    WHERE [UserId] = @UserId;
END
GO

-- Stored Procedures/notifications/usp_Preference_Save.sql
-- Saves one category's SMS / email switches for a user (insert or update).
CREATE OR ALTER PROCEDURE [notifications].[usp_Preference_Save]
    @UserId       BIGINT,
    @Category     VARCHAR (20),
    @SmsEnabled   BIT,
    @EmailEnabled BIT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Category NOT IN ('orders', 'returns', 'reviews', 'support', 'account', 'offers')
        THROW 63400, N'Notifications.InvalidCategory|Unknown notification category.', 1;

    BEGIN TRAN;

    UPDATE [notifications].[UserNotificationPreferences] WITH (UPDLOCK, HOLDLOCK)
    SET [SmsEnabled] = @SmsEnabled, [EmailEnabled] = @EmailEnabled, [UpdatedAt] = SYSUTCDATETIME()
    WHERE [UserId] = @UserId AND [Category] = @Category;

    IF @@ROWCOUNT = 0
        INSERT INTO [notifications].[UserNotificationPreferences] ([UserId], [Category], [SmsEnabled], [EmailEnabled])
        VALUES (@UserId, @Category, @SmsEnabled, @EmailEnabled);

    COMMIT;
END
GO

-- Stored Procedures/notifications/usp_Template_List.sql
-- Templates for the admin screen (about 100 rows, not paged). Filters: @Channel, @Audience, @Category,
-- @Search (code, name or text).
CREATE OR ALTER PROCEDURE [notifications].[usp_Template_List]
    @Channel  TINYINT        = NULL,
    @Audience TINYINT        = NULL,
    @Category VARCHAR (20)   = NULL,
    @Search   NVARCHAR (100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;

    SELECT [Id], [Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId],
           [IsActive], [CreatedAt], [UpdatedAt], [RowVer]
    FROM [notifications].[NotificationTemplates]
    WHERE (@Channel IS NULL OR [Channel] = @Channel)
      AND (@Audience IS NULL OR [Audience] = @Audience)
      AND (@Category IS NULL OR [Category] = @Category)
      AND (@Pattern IS NULL OR [Code] LIKE @Pattern OR [Name] LIKE @Pattern OR [Body] LIKE @Pattern OR [Subject] LIKE @Pattern)
    ORDER BY [Code], [Channel];
END
GO

-- Stored Procedures/notifications/usp_Template_ListActive.sql
-- Every active template, for the API's template cache (refreshed every few minutes and after an admin edit).
CREATE OR ALTER PROCEDURE [notifications].[usp_Template_ListActive]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Id], [Code], [Channel], [Audience], [Category], [IsTransactional], [Subject], [Body], [DltTemplateId]
    FROM [notifications].[NotificationTemplates]
    WHERE [IsActive] = 1;
END
GO

-- Stored Procedures/notifications/usp_Template_Update.sql
-- Admin edit of one template's text, DLT id and on/off switch. Code, channel, audience and category are fixed by the
-- seed (the API sends events by code). Checks @RowVer. Returns the updated row.
CREATE OR ALTER PROCEDURE [notifications].[usp_Template_Update]
    @Id            INT,
    @Subject       NVARCHAR (200)  = NULL,
    @Body          NVARCHAR (4000),
    @DltTemplateId VARCHAR (30)    = NULL,
    @IsActive      BIT,
    @RowVer        BINARY (8),
    @UserId        BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NULLIF(LTRIM(RTRIM(@Body)), N'') IS NULL
        THROW 63400, N'Notifications.BodyRequired|The message text is required.', 1;

    BEGIN TRAN;

    DECLARE @Channel TINYINT, @CurrentRowVer BINARY (8);
    SELECT @Channel = [Channel], @CurrentRowVer = [RowVer]
    FROM [notifications].[NotificationTemplates] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @Id;

    IF @Channel IS NULL
        THROW 63404, N'Notifications.TemplateNotFound|Template not found.', 1;
    IF @CurrentRowVer <> @RowVer
        THROW 63409, N'Notifications.Concurrency|Someone else changed this template. Reload and try again.', 1;
    IF @Channel <> 1 AND NULLIF(LTRIM(RTRIM(@Subject)), N'') IS NULL
        THROW 63400, N'Notifications.SubjectRequired|Email and in-app messages need a subject / title.', 1;
    IF @Channel = 1 AND LEN(@Body) > 1000
        THROW 63400, N'Notifications.SmsTooLong|An SMS template can be at most 1000 characters.', 1;

    UPDATE [notifications].[NotificationTemplates]
    SET [Subject] = NULLIF(LTRIM(RTRIM(@Subject)), N''),
        [Body] = @Body,
        [DltTemplateId] = NULLIF(LTRIM(RTRIM(@DltTemplateId)), ''),
        [IsActive] = @IsActive,
        [UpdatedAt] = SYSUTCDATETIME(),
        [UpdatedBy] = @UserId
    WHERE [Id] = @Id;

    COMMIT;

    SELECT [Id], [Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId],
           [IsActive], [CreatedAt], [UpdatedAt], [RowVer]
    FROM [notifications].[NotificationTemplates]
    WHERE [Id] = @Id;
END
GO

-- Stored Procedures/reviews/usp_Answer_Create.sql
-- Answers a published question. Seller: @SellerId must be the product's seller (AuthorType 1). Admin: @SellerId NULL
-- (AuthorType 2, shown as "VIENTO"). Returns what the API needs to notify the asker.
CREATE OR ALTER PROCEDURE [reviews].[usp_Answer_Create]
    @QuestionId BIGINT,
    @UserId     BIGINT,
    @SellerId   BIGINT         = NULL,
    @AuthorName NVARCHAR (150),
    @Answer     NVARCHAR (1000)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @Answer = NULLIF(LTRIM(RTRIM(@Answer)), N'');
    IF @Answer IS NULL OR LEN(@Answer) < 2
        THROW 61400, N'Reviews.AnswerRequired|Write an answer.', 1;

    DECLARE @QuestionSellerId BIGINT, @QuestionStatus TINYINT, @Now DATETIME2 (3) = SYSUTCDATETIME(), @AnswerId BIGINT;

    BEGIN TRAN;

    SELECT @QuestionSellerId = [SellerId], @QuestionStatus = [Status]
    FROM [reviews].[ProductQuestions] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @QuestionId;

    IF @QuestionSellerId IS NULL OR (@SellerId IS NOT NULL AND @SellerId <> @QuestionSellerId)
        THROW 61404, N'Reviews.QuestionNotFound|Question not found.', 1;
    IF @QuestionStatus <> 1
        THROW 61409, N'Reviews.QuestionHidden|This question has been hidden and cannot be answered.', 1;

    INSERT INTO [reviews].[ProductAnswers] ([QuestionId], [UserId], [SellerId], [AuthorType], [AuthorName], [Answer], [CreatedAt])
    VALUES (@QuestionId, @UserId, @SellerId, CASE WHEN @SellerId IS NULL THEN 2 ELSE 1 END, @AuthorName, @Answer, @Now);
    SET @AnswerId = SCOPE_IDENTITY();

    UPDATE [reviews].[ProductQuestions]
    SET [AnswerCount] = [AnswerCount] + 1, [LastAnsweredAt] = @Now
    WHERE [Id] = @QuestionId;

    COMMIT;

    SELECT @AnswerId AS [AnswerId], q.[Id] AS [QuestionId], q.[UserId] AS [AskerUserId], q.[AskerName], q.[ProductId], q.[ProductName],
           q.[ProductSlug], q.[Question]
    FROM [reviews].[ProductQuestions] q
    WHERE q.[Id] = @QuestionId;
END
GO

-- Stored Procedures/reviews/usp_Answer_SetStatus.sql
-- Admin: hides (2) or re-publishes (1) an answer, and recounts the question's published answers.
CREATE OR ALTER PROCEDURE [reviews].[usp_Answer_SetStatus]
    @AnswerId BIGINT,
    @Status   TINYINT,
    @ByUserId BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Status NOT IN (1, 2)
        THROW 61400, N'Reviews.InvalidStatus|Publish or hide the answer.', 1;

    DECLARE @QuestionId BIGINT;

    BEGIN TRAN;

    SELECT @QuestionId = [QuestionId] FROM [reviews].[ProductAnswers] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @AnswerId;
    IF @QuestionId IS NULL
        THROW 61404, N'Reviews.AnswerNotFound|Answer not found.', 1;

    UPDATE [reviews].[ProductAnswers] SET [Status] = @Status, [UpdatedAt] = SYSUTCDATETIME() WHERE [Id] = @AnswerId;

    UPDATE q
    SET [AnswerCount] = (SELECT COUNT(*) FROM [reviews].[ProductAnswers] a WHERE a.[QuestionId] = q.[Id] AND a.[Status] = 1)
    FROM [reviews].[ProductQuestions] q
    WHERE q.[Id] = @QuestionId;

    COMMIT;
END
GO

-- Stored Procedures/reviews/usp_Question_Create.sql
-- A signed-in customer asks a question about a live product (the API checks the product and passes the snapshots).
-- Published at once. Limit: 10 questions per user in 24 hours.
CREATE OR ALTER PROCEDURE [reviews].[usp_Question_Create]
    @ProductId   BIGINT,
    @SellerId    BIGINT,
    @UserId      BIGINT,
    @AskerName   NVARCHAR (60),
    @ProductName NVARCHAR (200),
    @ProductSlug VARCHAR (160) = NULL,
    @Question    NVARCHAR (500)
AS
BEGIN
    SET NOCOUNT ON;

    SET @Question = NULLIF(LTRIM(RTRIM(@Question)), N'');
    IF @Question IS NULL OR LEN(@Question) < 10
        THROW 61400, N'Reviews.QuestionTooShort|Write your question in at least 10 characters.', 1;

    IF (SELECT COUNT(*) FROM [reviews].[ProductQuestions]
        WHERE [UserId] = @UserId AND [CreatedAt] > DATEADD(HOUR, -24, SYSUTCDATETIME())) >= 10
        THROW 61429, N'Reviews.TooManyQuestions|You have asked many questions today. Please try again tomorrow.', 1;

    INSERT INTO [reviews].[ProductQuestions] ([ProductId], [SellerId], [UserId], [AskerName], [ProductName], [ProductSlug], [Question])
    VALUES (@ProductId, @SellerId, @UserId, @AskerName, @ProductName, @ProductSlug, @Question);

    SELECT CAST(SCOPE_IDENTITY() AS BIGINT) AS [QuestionId];
END
GO

-- Stored Procedures/reviews/usp_Question_List.sql
-- Questions for the seller panel (@SellerId: questions on that seller's products) or the admin (all), newest first.
-- @Unanswered = 1: only questions without a published answer. @Status: 1 published, 2 hidden (NULL = both).
-- @Search matches the product name, the question or the asker. Every answer (hidden too) is returned.
-- Results: 1 questions of the page, 2 TotalCount, 3 answers of those questions.
CREATE OR ALTER PROCEDURE [reviews].[usp_Question_List]
    @SellerId   BIGINT         = NULL,
    @ProductId  BIGINT         = NULL,
    @Unanswered BIT            = 0,
    @Status     TINYINT        = NULL,
    @Search     NVARCHAR (100) = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 20,
    @SortBy     VARCHAR (20)   = NULL,
    @SortDir    VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;
    DECLARE @Page TABLE ([Id] BIGINT PRIMARY KEY, [Ordinal] INT);

    INSERT INTO @Page ([Id], [Ordinal])
    SELECT q.[Id], ROW_NUMBER() OVER (ORDER BY
               CASE WHEN @Desc = 0 THEN q.[CreatedAt] END ASC,
               CASE WHEN @Desc = 1 THEN q.[CreatedAt] END DESC, q.[Id] DESC)
    FROM [reviews].[ProductQuestions] q
    WHERE (@SellerId IS NULL OR q.[SellerId] = @SellerId)
      AND (@ProductId IS NULL OR q.[ProductId] = @ProductId)
      AND (ISNULL(@Unanswered, 0) = 0 OR q.[AnswerCount] = 0)
      AND (@Status IS NULL OR q.[Status] = @Status)
      AND (@Pattern IS NULL OR q.[ProductName] LIKE @Pattern OR q.[Question] LIKE @Pattern OR q.[AskerName] LIKE @Pattern)
    ORDER BY
        CASE WHEN @Desc = 0 THEN q.[CreatedAt] END ASC,
        CASE WHEN @Desc = 1 THEN q.[CreatedAt] END DESC, q.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT q.[Id], q.[ProductId], q.[ProductName], q.[ProductSlug], q.[SellerId], q.[UserId], q.[AskerName], q.[Question], q.[Status],
           q.[AnswerCount], q.[LastAnsweredAt], q.[CreatedAt]
    FROM @Page p
    JOIN [reviews].[ProductQuestions] q ON q.[Id] = p.[Id]
    ORDER BY p.[Ordinal];

    SELECT COUNT(*) AS [TotalCount]
    FROM [reviews].[ProductQuestions] q
    WHERE (@SellerId IS NULL OR q.[SellerId] = @SellerId)
      AND (@ProductId IS NULL OR q.[ProductId] = @ProductId)
      AND (ISNULL(@Unanswered, 0) = 0 OR q.[AnswerCount] = 0)
      AND (@Status IS NULL OR q.[Status] = @Status)
      AND (@Pattern IS NULL OR q.[ProductName] LIKE @Pattern OR q.[Question] LIKE @Pattern OR q.[AskerName] LIKE @Pattern);

    SELECT a.[Id], a.[QuestionId], a.[AuthorType], a.[AuthorName], a.[Answer], a.[Status], a.[CreatedAt]
    FROM @Page p
    JOIN [reviews].[ProductAnswers] a ON a.[QuestionId] = p.[Id]
    ORDER BY a.[QuestionId], a.[CreatedAt];
END
GO

-- Stored Procedures/reviews/usp_Question_ListPublic.sql
-- Published questions of a product, answered ones first, then newest. Only published answers are returned.
-- Results: 1 questions of the page, 2 TotalCount, 3 answers of those questions (oldest first).
CREATE OR ALTER PROCEDURE [reviews].[usp_Question_ListPublic]
    @ProductId  BIGINT,
    @PageNumber INT          = 1,
    @PageSize   INT          = 10,
    @SortBy     VARCHAR (20) = NULL,
    @SortDir    VARCHAR (4)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Page TABLE ([Id] BIGINT PRIMARY KEY, [Ordinal] INT);

    INSERT INTO @Page ([Id], [Ordinal])
    SELECT q.[Id], ROW_NUMBER() OVER (ORDER BY CASE WHEN q.[AnswerCount] > 0 THEN 0 ELSE 1 END, q.[CreatedAt] DESC, q.[Id] DESC)
    FROM [reviews].[ProductQuestions] q
    WHERE q.[ProductId] = @ProductId AND q.[Status] = 1
    ORDER BY CASE WHEN q.[AnswerCount] > 0 THEN 0 ELSE 1 END, q.[CreatedAt] DESC, q.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT q.[Id], q.[ProductId], q.[ProductName], q.[ProductSlug], q.[SellerId], q.[UserId], q.[AskerName], q.[Question], q.[Status],
           q.[AnswerCount], q.[LastAnsweredAt], q.[CreatedAt]
    FROM @Page p
    JOIN [reviews].[ProductQuestions] q ON q.[Id] = p.[Id]
    ORDER BY p.[Ordinal];

    SELECT COUNT(*) AS [TotalCount]
    FROM [reviews].[ProductQuestions] q
    WHERE q.[ProductId] = @ProductId AND q.[Status] = 1;

    SELECT a.[Id], a.[QuestionId], a.[AuthorType], a.[AuthorName], a.[Answer], a.[Status], a.[CreatedAt]
    FROM @Page p
    JOIN [reviews].[ProductAnswers] a ON a.[QuestionId] = p.[Id]
    WHERE a.[Status] = 1
    ORDER BY a.[QuestionId], a.[CreatedAt];
END
GO

-- Stored Procedures/reviews/usp_Question_SetStatus.sql
-- Admin: hides (2) or re-publishes (1) a question.
CREATE OR ALTER PROCEDURE [reviews].[usp_Question_SetStatus]
    @QuestionId BIGINT,
    @Status     TINYINT,
    @ByUserId   BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    IF @Status NOT IN (1, 2)
        THROW 61400, N'Reviews.InvalidStatus|Publish or hide the question.', 1;

    UPDATE [reviews].[ProductQuestions]
    SET [Status] = @Status, [ModeratedBy] = @ByUserId, [ModeratedAt] = SYSUTCDATETIME()
    WHERE [Id] = @QuestionId;

    IF @@ROWCOUNT = 0
        THROW 61404, N'Reviews.QuestionNotFound|Question not found.', 1;
END
GO

-- Stored Procedures/reviews/usp_Review_Delete.sql
-- Deletes (soft) the buyer's own review and its photos. The order line can then be reviewed again.
-- Results: 1 ProductId, PreviousStatus (the API refreshes the product rating when it was published),
--          2 storage keys of the photos (the API deletes the files after commit).
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_Delete]
    @ReviewId BIGINT,
    @UserId   BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ProductId BIGINT, @PreviousStatus TINYINT;
    DECLARE @Removed TABLE ([FileKey] NVARCHAR (400));

    BEGIN TRAN;

    SELECT @ProductId = [ProductId], @PreviousStatus = [Status]
    FROM [reviews].[Reviews] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ReviewId AND [UserId] = @UserId AND [IsDeleted] = 0;

    IF @ProductId IS NULL
        THROW 61404, N'Reviews.NotFound|Review not found.', 1;

    UPDATE [reviews].[Reviews]
    SET [IsDeleted] = 1, [DeletedAt] = SYSUTCDATETIME(), [ImageCount] = 0, [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId
    WHERE [Id] = @ReviewId;

    DELETE FROM [reviews].[ReviewImages] OUTPUT deleted.[FileKey] INTO @Removed WHERE [ReviewId] = @ReviewId;

    COMMIT;

    SELECT @ProductId AS [ProductId], @PreviousStatus AS [PreviousStatus];
    SELECT [FileKey] FROM @Removed;
END
GO

-- Stored Procedures/reviews/usp_Review_Get.sql
-- One review (not deleted) with its photos. @UserId restricts it to the author.
-- Results: 1 review, 2 photos (with storage keys, used when editing).
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_Get]
    @ReviewId BIGINT,
    @UserId   BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT r.[Id], r.[ProductId], r.[VariantId], r.[OrderItemId], r.[SellerOrderId], r.[SellerId], r.[UserId], r.[Rating], r.[Title],
           r.[Body], r.[ReviewerName], r.[ProductName], r.[ProductSlug], r.[ImageUrl], r.[VariantText], r.[IsVerifiedPurchase],
           r.[Status], r.[RejectReason], r.[HelpfulCount], r.[ImageCount], r.[PublishedAt], r.[ModeratedAt], r.[CreatedAt],
           r.[UpdatedAt], r.[RowVer]
    FROM [reviews].[Reviews] r
    WHERE r.[Id] = @ReviewId AND r.[IsDeleted] = 0 AND (@UserId IS NULL OR r.[UserId] = @UserId);

    SELECT ri.[Id], ri.[ReviewId], ri.[FileKey], ri.[Url], ri.[ContentType], ri.[SortOrder]
    FROM [reviews].[ReviewImages] ri
    JOIN [reviews].[Reviews] r ON r.[Id] = ri.[ReviewId]
    WHERE ri.[ReviewId] = @ReviewId AND r.[IsDeleted] = 0 AND (@UserId IS NULL OR r.[UserId] = @UserId)
    ORDER BY ri.[SortOrder];
END
GO

-- Stored Procedures/reviews/usp_Review_List.sql
-- Reviews for the buyer (@UserId), the seller panel (@SellerId) or the admin moderation queue (neither).
-- @Statuses: comma-separated (e.g. '1' pending). @Rating: exact stars. @Search matches the product name, the
-- reviewer name, the title or the text. @SortBy: 'createdAt' (default), 'rating', 'helpful'.
-- Results: 1 reviews of the page, 2 TotalCount, 3 photos of those reviews.
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_List]
    @UserId     BIGINT         = NULL,
    @SellerId   BIGINT         = NULL,
    @ProductId  BIGINT         = NULL,
    @Statuses   VARCHAR (20)   = NULL,
    @Rating     TINYINT        = NULL,
    @Search     NVARCHAR (100) = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 20,
    @SortBy     VARCHAR (20)   = NULL,
    @SortDir    VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;
    DECLARE @StatusList TABLE ([Status] TINYINT PRIMARY KEY);
    INSERT INTO @StatusList ([Status])
    SELECT DISTINCT TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT)
    FROM STRING_SPLIT(NULLIF(LTRIM(RTRIM(@Statuses)), ''), ',')
    WHERE TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT) IS NOT NULL;
    DECLARE @AnyStatus BIT = CASE WHEN EXISTS (SELECT 1 FROM @StatusList) THEN 0 ELSE 1 END;

    DECLARE @Page TABLE ([Id] BIGINT PRIMARY KEY, [Ordinal] INT);

    INSERT INTO @Page ([Id], [Ordinal])
    SELECT r.[Id], ROW_NUMBER() OVER (ORDER BY
               CASE WHEN @SortBy = 'rating' AND @Desc = 0 THEN r.[Rating] END ASC,
               CASE WHEN @SortBy = 'rating' AND @Desc = 1 THEN r.[Rating] END DESC,
               CASE WHEN @SortBy = 'helpful' THEN r.[HelpfulCount] END DESC,
               CASE WHEN @Desc = 0 THEN r.[CreatedAt] END ASC,
               CASE WHEN @Desc = 1 THEN r.[CreatedAt] END DESC,
               r.[Id] DESC)
    FROM [reviews].[Reviews] r
    WHERE r.[IsDeleted] = 0
      AND (@UserId IS NULL OR r.[UserId] = @UserId)
      AND (@SellerId IS NULL OR r.[SellerId] = @SellerId)
      AND (@ProductId IS NULL OR r.[ProductId] = @ProductId)
      AND (@AnyStatus = 1 OR r.[Status] IN (SELECT [Status] FROM @StatusList))
      AND (@Rating IS NULL OR r.[Rating] = @Rating)
      AND (@Pattern IS NULL OR r.[ProductName] LIKE @Pattern OR r.[ReviewerName] LIKE @Pattern OR r.[Title] LIKE @Pattern
           OR r.[Body] LIKE @Pattern)
    ORDER BY
        CASE WHEN @SortBy = 'rating' AND @Desc = 0 THEN r.[Rating] END ASC,
        CASE WHEN @SortBy = 'rating' AND @Desc = 1 THEN r.[Rating] END DESC,
        CASE WHEN @SortBy = 'helpful' THEN r.[HelpfulCount] END DESC,
        CASE WHEN @Desc = 0 THEN r.[CreatedAt] END ASC,
        CASE WHEN @Desc = 1 THEN r.[CreatedAt] END DESC,
        r.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT r.[Id], r.[ProductId], r.[VariantId], r.[OrderItemId], r.[SellerOrderId], r.[SellerId], r.[UserId], r.[Rating], r.[Title],
           r.[Body], r.[ReviewerName], r.[ProductName], r.[ProductSlug], r.[ImageUrl], r.[VariantText], r.[IsVerifiedPurchase],
           r.[Status], r.[RejectReason], r.[HelpfulCount], r.[ImageCount], r.[PublishedAt], r.[ModeratedAt], r.[CreatedAt],
           r.[UpdatedAt], r.[RowVer]
    FROM @Page p
    JOIN [reviews].[Reviews] r ON r.[Id] = p.[Id]
    ORDER BY p.[Ordinal];

    SELECT COUNT(*) AS [TotalCount]
    FROM [reviews].[Reviews] r
    WHERE r.[IsDeleted] = 0
      AND (@UserId IS NULL OR r.[UserId] = @UserId)
      AND (@SellerId IS NULL OR r.[SellerId] = @SellerId)
      AND (@ProductId IS NULL OR r.[ProductId] = @ProductId)
      AND (@AnyStatus = 1 OR r.[Status] IN (SELECT [Status] FROM @StatusList))
      AND (@Rating IS NULL OR r.[Rating] = @Rating)
      AND (@Pattern IS NULL OR r.[ProductName] LIKE @Pattern OR r.[ReviewerName] LIKE @Pattern OR r.[Title] LIKE @Pattern
           OR r.[Body] LIKE @Pattern);

    SELECT ri.[Id], ri.[ReviewId], ri.[Url], ri.[SortOrder]
    FROM @Page p
    JOIN [reviews].[ReviewImages] ri ON ri.[ReviewId] = p.[Id]
    ORDER BY ri.[ReviewId], ri.[SortOrder];
END
GO

-- Stored Procedures/reviews/usp_Review_ListByOrderItems.sql
-- The buyer's live reviews for the given order lines (to mark "reviewed" in My Orders and the to-review list).
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_ListByOrderItems]
    @UserId       BIGINT,
    @OrderItemIds [catalog].[IdListTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;

    SELECT r.[OrderItemId], r.[Id] AS [ReviewId], r.[Status], r.[Rating]
    FROM @OrderItemIds i
    JOIN [reviews].[Reviews] r ON r.[OrderItemId] = i.[Id] AND r.[IsDeleted] = 0
    WHERE r.[UserId] = @UserId;
END
GO

-- Stored Procedures/reviews/usp_Review_ListPublic.sql
-- Published reviews of a product for the product page. Filters: @Rating (exact stars), @WithPhotos.
-- @SortBy: 'recent' (default), 'helpful', 'rating_high', 'rating_low'. @ViewerUserId marks the reviews the viewer
-- found helpful (VotedByMe) and their own (IsMine).
-- Results: 1 reviews of the page, 2 TotalCount, 3 photos of those reviews.
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_ListPublic]
    @ProductId    BIGINT,
    @Rating       TINYINT     = NULL,
    @WithPhotos   BIT         = 0,
    @ViewerUserId BIGINT      = NULL,
    @PageNumber   INT         = 1,
    @PageSize     INT         = 10,
    @SortBy       VARCHAR (20) = NULL,
    @SortDir      VARCHAR (4)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Page TABLE ([Id] BIGINT PRIMARY KEY, [Ordinal] INT);

    INSERT INTO @Page ([Id], [Ordinal])
    SELECT r.[Id], ROW_NUMBER() OVER (ORDER BY
               CASE WHEN @SortBy = 'helpful' THEN r.[HelpfulCount] END DESC,
               CASE WHEN @SortBy = 'rating_high' THEN r.[Rating] END DESC,
               CASE WHEN @SortBy = 'rating_low' THEN r.[Rating] END ASC,
               r.[PublishedAt] DESC, r.[Id] DESC)
    FROM [reviews].[Reviews] r
    WHERE r.[ProductId] = @ProductId AND r.[Status] = 2 AND r.[IsDeleted] = 0
      AND (@Rating IS NULL OR r.[Rating] = @Rating)
      AND (ISNULL(@WithPhotos, 0) = 0 OR r.[ImageCount] > 0)
    ORDER BY
        CASE WHEN @SortBy = 'helpful' THEN r.[HelpfulCount] END DESC,
        CASE WHEN @SortBy = 'rating_high' THEN r.[Rating] END DESC,
        CASE WHEN @SortBy = 'rating_low' THEN r.[Rating] END ASC,
        r.[PublishedAt] DESC, r.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT r.[Id], r.[ProductId], r.[Rating], r.[Title], r.[Body], r.[ReviewerName], r.[VariantText], r.[IsVerifiedPurchase],
           r.[HelpfulCount], r.[PublishedAt], r.[CreatedAt], r.[UpdatedAt],
           CAST(CASE WHEN @ViewerUserId IS NOT NULL AND EXISTS (SELECT 1 FROM [reviews].[ReviewVotes] v
                                                                WHERE v.[ReviewId] = r.[Id] AND v.[UserId] = @ViewerUserId)
                     THEN 1 ELSE 0 END AS BIT) AS [VotedByMe],
           CAST(CASE WHEN r.[UserId] = @ViewerUserId THEN 1 ELSE 0 END AS BIT) AS [IsMine]
    FROM @Page p
    JOIN [reviews].[Reviews] r ON r.[Id] = p.[Id]
    ORDER BY p.[Ordinal];

    SELECT COUNT(*) AS [TotalCount]
    FROM [reviews].[Reviews] r
    WHERE r.[ProductId] = @ProductId AND r.[Status] = 2 AND r.[IsDeleted] = 0
      AND (@Rating IS NULL OR r.[Rating] = @Rating)
      AND (ISNULL(@WithPhotos, 0) = 0 OR r.[ImageCount] > 0);

    SELECT ri.[Id], ri.[ReviewId], ri.[Url], ri.[SortOrder]
    FROM @Page p
    JOIN [reviews].[ReviewImages] ri ON ri.[ReviewId] = p.[Id]
    ORDER BY ri.[ReviewId], ri.[SortOrder];
END
GO

-- Stored Procedures/reviews/usp_Review_Moderate.sql
-- Admin moderation. @ToStatus: 2 = Publish (from Pending, Rejected or Hidden), 3 = Reject (from Pending; @Reason
-- required), 4 = Hide (from Published). Moving to the status the review already has does nothing (Changed = 0).
-- Returns what the API needs to refresh the product rating and notify the reviewer and the seller.
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_Moderate]
    @ReviewId BIGINT,
    @ToStatus TINYINT,
    @Reason   NVARCHAR (300) = NULL,
    @ByUserId BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @ToStatus NOT IN (2, 3, 4)
        THROW 61400, N'Reviews.InvalidStatus|Publish, reject or hide the review.', 1;
    SET @Reason = NULLIF(LTRIM(RTRIM(@Reason)), N'');
    IF @ToStatus = 3 AND @Reason IS NULL
        THROW 61400, N'Reviews.ReasonRequired|Give the reason for rejecting the review.', 1;

    DECLARE @FromStatus TINYINT;
    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    SELECT @FromStatus = [Status]
    FROM [reviews].[Reviews] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ReviewId AND [IsDeleted] = 0;

    IF @FromStatus IS NULL
        THROW 61404, N'Reviews.NotFound|Review not found.', 1;

    DECLARE @Changed BIT = CASE WHEN @FromStatus = @ToStatus THEN 0 ELSE 1 END;

    IF @Changed = 1
    BEGIN
        IF (@ToStatus = 2 AND @FromStatus NOT IN (1, 3, 4))
           OR (@ToStatus = 3 AND @FromStatus <> 1)
           OR (@ToStatus = 4 AND @FromStatus <> 2)
            THROW 61409, N'Reviews.InvalidStatus|The review cannot be moved to that status now.', 1;

        UPDATE [reviews].[Reviews]
        SET [Status] = @ToStatus,
            [RejectReason] = CASE WHEN @ToStatus IN (3, 4) THEN @Reason END,
            [PublishedAt] = CASE WHEN @ToStatus = 2 THEN @Now ELSE [PublishedAt] END,
            [ModeratedBy] = @ByUserId, [ModeratedAt] = @Now
        WHERE [Id] = @ReviewId;
    END

    COMMIT;

    SELECT r.[Id] AS [ReviewId], r.[ProductId], r.[SellerId], r.[UserId], r.[Rating], r.[ProductName], r.[ProductSlug],
           @FromStatus AS [FromStatus], r.[Status] AS [ToStatus], @Changed AS [Changed]
    FROM [reviews].[Reviews] r
    WHERE r.[Id] = @ReviewId;
END
GO

-- Stored Procedures/reviews/usp_Review_ProductStats.sql
-- Average rating and number of published reviews of a product. The API writes them to the catalogue
-- (catalog.usp_Product_SetRating) in the same unit of work as the review change.
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_ProductStats]
    @ProductId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT CAST(ISNULL(ROUND(AVG(CAST([Rating] AS DECIMAL (5, 2))), 2), 0) AS DECIMAL (3, 2)) AS [AvgRating],
           COUNT(*) AS [RatingCount]
    FROM [reviews].[Reviews]
    WHERE [ProductId] = @ProductId AND [Status] = 2 AND [IsDeleted] = 0;
END
GO

-- Stored Procedures/reviews/usp_Review_Save.sql
-- Creates (@ReviewId NULL) or edits the buyer's review of one order line, and replaces its photos.
-- The API has already checked the verified-purchase rule (ordering.usp_OrderItem_GetForReview) and passes the
-- display snapshots. A new or edited review is Pending, or Published at once when @Publish = 1 (Reviews:AutoPublish).
-- Edit: only the author (@UserId), and only while @RowVer matches (when given).
-- Results: 1 the saved review (ReviewId, Status, PreviousStatus: NULL for a new review, ProductId),
--          2 storage keys of photos no longer used (the API deletes the files after commit).
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_Save]
    @ReviewId      BIGINT          = NULL,
    @UserId        BIGINT,
    @OrderItemId   BIGINT,
    @ProductId     BIGINT,
    @VariantId     BIGINT          = NULL,
    @SellerOrderId BIGINT,
    @SellerId      BIGINT,
    @Rating        TINYINT,
    @Title         NVARCHAR (150)  = NULL,
    @Body          NVARCHAR (2000) = NULL,
    @ReviewerName  NVARCHAR (60),
    @ProductName   NVARCHAR (200),
    @ProductSlug   VARCHAR (160)   = NULL,
    @ImageUrl      NVARCHAR (500)  = NULL,
    @VariantText   NVARCHAR (120)  = NULL,
    @Images        [reviews].[ReviewImageTvp] READONLY,
    @Publish       BIT             = 0,
    @RowVer        BINARY (8)      = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Rating NOT BETWEEN 1 AND 5
        THROW 61400, N'Reviews.InvalidRating|Choose a rating from 1 to 5 stars.', 1;
    IF (SELECT COUNT(*) FROM @Images) > 5
        THROW 61400, N'Reviews.TooManyPhotos|Attach up to 5 photos.', 1;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Status TINYINT = CASE WHEN @Publish = 1 THEN 2 ELSE 1 END;
    DECLARE @PreviousStatus TINYINT = NULL;
    DECLARE @Removed TABLE ([FileKey] NVARCHAR (400));

    SET @Title = NULLIF(LTRIM(RTRIM(@Title)), N'');
    SET @Body = NULLIF(LTRIM(RTRIM(@Body)), N'');

    BEGIN TRAN;

    IF @ReviewId IS NULL
    BEGIN
        IF EXISTS (SELECT 1 FROM [reviews].[Reviews] WITH (UPDLOCK, HOLDLOCK) WHERE [OrderItemId] = @OrderItemId AND [IsDeleted] = 0)
            THROW 61409, N'Reviews.AlreadyReviewed|You have already reviewed this item. Edit your review instead.', 1;

        INSERT INTO [reviews].[Reviews]
            ([ProductId], [VariantId], [OrderItemId], [SellerOrderId], [SellerId], [UserId], [Rating], [Title], [Body], [ReviewerName],
             [ProductName], [ProductSlug], [ImageUrl], [VariantText], [Status], [PublishedAt], [ImageCount], [CreatedAt], [CreatedBy])
        VALUES
            (@ProductId, @VariantId, @OrderItemId, @SellerOrderId, @SellerId, @UserId, @Rating, @Title, @Body, @ReviewerName,
             @ProductName, @ProductSlug, @ImageUrl, @VariantText, @Status, CASE WHEN @Status = 2 THEN @Now END,
             (SELECT COUNT(*) FROM @Images), @Now, @UserId);
        SET @ReviewId = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        DECLARE @CurrentRowVer BINARY (8);
        SELECT @PreviousStatus = [Status], @CurrentRowVer = [RowVer]
        FROM [reviews].[Reviews] WITH (UPDLOCK, HOLDLOCK)
        WHERE [Id] = @ReviewId AND [UserId] = @UserId AND [IsDeleted] = 0;

        IF @PreviousStatus IS NULL
            THROW 61404, N'Reviews.NotFound|Review not found.', 1;
        IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
            THROW 61409, N'Reviews.Changed|This review was changed elsewhere. Reload it and try again.', 1;

        UPDATE [reviews].[Reviews]
        SET [Rating] = @Rating, [Title] = @Title, [Body] = @Body, [ReviewerName] = @ReviewerName,
            [Status] = @Status, [RejectReason] = NULL, [PublishedAt] = CASE WHEN @Status = 2 THEN @Now END,
            [ModeratedBy] = NULL, [ModeratedAt] = NULL, [ImageCount] = (SELECT COUNT(*) FROM @Images),
            [UpdatedAt] = @Now, [UpdatedBy] = @UserId
        WHERE [Id] = @ReviewId;

        INSERT INTO @Removed ([FileKey])
        SELECT ri.[FileKey] FROM [reviews].[ReviewImages] ri
        WHERE ri.[ReviewId] = @ReviewId AND NOT EXISTS (SELECT 1 FROM @Images i WHERE i.[FileKey] = ri.[FileKey]);

        DELETE FROM [reviews].[ReviewImages] WHERE [ReviewId] = @ReviewId;
    END

    INSERT INTO [reviews].[ReviewImages] ([ReviewId], [FileKey], [Url], [ContentType], [SortOrder], [CreatedAt])
    SELECT @ReviewId, i.[FileKey], i.[Url], i.[ContentType], i.[SortOrder], @Now FROM @Images i;

    COMMIT;

    SELECT @ReviewId AS [ReviewId], @Status AS [Status], @PreviousStatus AS [PreviousStatus], @ProductId AS [ProductId];
    SELECT [FileKey] FROM @Removed;
END
GO

-- Stored Procedures/reviews/usp_Review_Summary.sql
-- Rating summary for the product page: average, count, how many reviews gave each star (1-5) and how many have photos.
-- Published reviews only.
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_Summary]
    @ProductId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT CAST(ISNULL(ROUND(AVG(CAST([Rating] AS DECIMAL (5, 2))), 2), 0) AS DECIMAL (3, 2)) AS [AvgRating],
           COUNT(*) AS [RatingCount],
           ISNULL(SUM(CASE WHEN [Rating] = 1 THEN 1 ELSE 0 END), 0) AS [Stars1],
           ISNULL(SUM(CASE WHEN [Rating] = 2 THEN 1 ELSE 0 END), 0) AS [Stars2],
           ISNULL(SUM(CASE WHEN [Rating] = 3 THEN 1 ELSE 0 END), 0) AS [Stars3],
           ISNULL(SUM(CASE WHEN [Rating] = 4 THEN 1 ELSE 0 END), 0) AS [Stars4],
           ISNULL(SUM(CASE WHEN [Rating] = 5 THEN 1 ELSE 0 END), 0) AS [Stars5],
           ISNULL(SUM(CASE WHEN [ImageCount] > 0 THEN 1 ELSE 0 END), 0) AS [WithPhotosCount],
           ISNULL(SUM(CASE WHEN [Body] IS NOT NULL OR [Title] IS NOT NULL THEN 1 ELSE 0 END), 0) AS [WithTextCount]
    FROM [reviews].[Reviews]
    WHERE [ProductId] = @ProductId AND [Status] = 2 AND [IsDeleted] = 0;
END
GO

-- Stored Procedures/reviews/usp_ReviewVote_Set.sql
-- Marks (@Helpful = 1) or unmarks a published review as helpful for the signed-in user, and keeps HelpfulCount in step.
-- Not allowed on the user's own review. Repeating the same vote does nothing.
CREATE OR ALTER PROCEDURE [reviews].[usp_ReviewVote_Set]
    @ReviewId BIGINT,
    @UserId   BIGINT,
    @Helpful  BIT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @AuthorId BIGINT;

    BEGIN TRAN;

    SELECT @AuthorId = [UserId]
    FROM [reviews].[Reviews] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ReviewId AND [Status] = 2 AND [IsDeleted] = 0;

    IF @AuthorId IS NULL
        THROW 61404, N'Reviews.NotFound|Review not found.', 1;
    IF @AuthorId = @UserId
        THROW 61400, N'Reviews.OwnReview|You cannot vote on your own review.', 1;

    IF @Helpful = 1 AND NOT EXISTS (SELECT 1 FROM [reviews].[ReviewVotes] WHERE [ReviewId] = @ReviewId AND [UserId] = @UserId)
    BEGIN
        INSERT INTO [reviews].[ReviewVotes] ([ReviewId], [UserId]) VALUES (@ReviewId, @UserId);
        UPDATE [reviews].[Reviews] SET [HelpfulCount] = [HelpfulCount] + 1 WHERE [Id] = @ReviewId;
    END
    ELSE IF @Helpful = 0
    BEGIN
        DELETE FROM [reviews].[ReviewVotes] WHERE [ReviewId] = @ReviewId AND [UserId] = @UserId;
        IF @@ROWCOUNT > 0
            UPDATE [reviews].[Reviews] SET [HelpfulCount] = [HelpfulCount] - 1 WHERE [Id] = @ReviewId AND [HelpfulCount] > 0;
    END

    COMMIT;

    SELECT r.[HelpfulCount],
           CAST(CASE WHEN EXISTS (SELECT 1 FROM [reviews].[ReviewVotes] v WHERE v.[ReviewId] = r.[Id] AND v.[UserId] = @UserId)
                     THEN 1 ELSE 0 END AS BIT) AS [VotedByMe]
    FROM [reviews].[Reviews] r
    WHERE r.[Id] = @ReviewId;
END
GO

-- Stored Procedures/reviews/usp_SellerRating_ListBySellerOrders.sql
-- The buyer's seller ratings for the given seller orders (to show them in the to-review list).
CREATE OR ALTER PROCEDURE [reviews].[usp_SellerRating_ListBySellerOrders]
    @UserId         BIGINT,
    @SellerOrderIds [catalog].[IdListTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;

    SELECT sr.[SellerOrderId], sr.[Rating], sr.[Comment], ISNULL(sr.[UpdatedAt], sr.[CreatedAt]) AS [RatedAt]
    FROM @SellerOrderIds i
    JOIN [reviews].[SellerRatings] sr ON sr.[SellerOrderId] = i.[Id]
    WHERE sr.[UserId] = @UserId;
END
GO

-- Stored Procedures/reviews/usp_SellerRating_Save.sql
-- Saves (or changes) the buyer's rating of the seller for one delivered seller order. The API has checked that the
-- seller order is the buyer's and delivered (ordering.usp_SellerOrder_GetForRating).
-- Returns the seller's new average and count; the API writes the average to sellers.Sellers (sellers.usp_Seller_SetRating).
CREATE OR ALTER PROCEDURE [reviews].[usp_SellerRating_Save]
    @SellerOrderId BIGINT,
    @SellerId      BIGINT,
    @UserId        BIGINT,
    @Rating        TINYINT,
    @Comment       NVARCHAR (500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Rating NOT BETWEEN 1 AND 5
        THROW 61400, N'Reviews.InvalidRating|Choose a rating from 1 to 5 stars.', 1;
    SET @Comment = NULLIF(LTRIM(RTRIM(@Comment)), N'');

    BEGIN TRAN;

    DECLARE @OwnerId BIGINT;
    SELECT @OwnerId = [UserId] FROM [reviews].[SellerRatings] WITH (UPDLOCK, HOLDLOCK) WHERE [SellerOrderId] = @SellerOrderId;

    IF @OwnerId IS NULL
        INSERT INTO [reviews].[SellerRatings] ([SellerOrderId], [SellerId], [UserId], [Rating], [Comment])
        VALUES (@SellerOrderId, @SellerId, @UserId, @Rating, @Comment);
    ELSE IF @OwnerId <> @UserId
        THROW 61404, N'Reviews.NotFound|Order not found.', 1;
    ELSE
        UPDATE [reviews].[SellerRatings]
        SET [Rating] = @Rating, [Comment] = @Comment, [UpdatedAt] = SYSUTCDATETIME()
        WHERE [SellerOrderId] = @SellerOrderId;

    COMMIT;

    SELECT @SellerId AS [SellerId],
           CAST(ROUND(AVG(CAST([Rating] AS DECIMAL (5, 2))), 2) AS DECIMAL (3, 2)) AS [AvgRating],
           COUNT(*) AS [RatingCount]
    FROM [reviews].[SellerRatings]
    WHERE [SellerId] = @SellerId;
END
GO

-- Stored Procedures/ordering/usp_OrderItem_GetForReview.sql
-- One order line of the buyer, with what a product review needs: the product, variant, seller and whether the parcel
-- was delivered. Returns nothing when the line is not the buyer's (@UserId).
-- CanReview = 1 when the seller order has been delivered and the line was not cancelled (verified purchase rule).
CREATE OR ALTER PROCEDURE [ordering].[usp_OrderItem_GetForReview]
    @OrderItemId BIGINT,
    @UserId      BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT oi.[Id] AS [OrderItemId], o.[Id] AS [OrderId], o.[OrderNumber], so.[Id] AS [SellerOrderId], so.[SubOrderNumber],
           so.[SellerId], oi.[ProductId], oi.[VariantId], oi.[ProductName], oi.[ProductSlug], oi.[VariantText], oi.[ImageUrl],
           oi.[Status], so.[DeliveredAt],
           CAST(CASE WHEN so.[DeliveredAt] IS NOT NULL AND oi.[Status] <> 8 THEN 1 ELSE 0 END AS BIT) AS [CanReview]
    FROM [ordering].[OrderItems] oi
    JOIN [ordering].[Orders] o ON o.[Id] = oi.[OrderId]
    JOIN [ordering].[SellerOrders] so ON so.[Id] = oi.[SellerOrderId]
    WHERE oi.[Id] = @OrderItemId AND o.[UserId] = @UserId;
END
GO

-- Stored Procedures/ordering/usp_OrderItem_ListReviewable.sql
-- The buyer's delivered order lines that can be reviewed (seller order delivered, line not cancelled), newest delivery
-- first. The API removes the lines already reviewed (reviews schema). @Top caps the list.
CREATE OR ALTER PROCEDURE [ordering].[usp_OrderItem_ListReviewable]
    @UserId BIGINT,
    @Top    INT = 100
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@Top)
           oi.[Id] AS [OrderItemId], o.[Id] AS [OrderId], o.[OrderNumber], so.[Id] AS [SellerOrderId], so.[SubOrderNumber],
           so.[SellerId], oi.[ProductId], oi.[VariantId], oi.[ProductName], oi.[ProductSlug], oi.[VariantText], oi.[ImageUrl],
           oi.[Status], so.[DeliveredAt], CAST(1 AS BIT) AS [CanReview]
    FROM [ordering].[Orders] o
    JOIN [ordering].[SellerOrders] so ON so.[OrderId] = o.[Id]
    JOIN [ordering].[OrderItems] oi ON oi.[SellerOrderId] = so.[Id]
    WHERE o.[UserId] = @UserId AND so.[DeliveredAt] IS NOT NULL AND oi.[Status] <> 8
    ORDER BY so.[DeliveredAt] DESC, oi.[Id];
END
GO

-- Stored Procedures/ordering/usp_SellerOrder_GetForRating.sql
-- A seller order of the buyer (@UserId), for rating the seller. Returns nothing when it is not the buyer's.
-- Reads sellers.Sellers for the store name (display).
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_GetForRating]
    @SubOrderNumber VARCHAR (20),
    @UserId         BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT so.[Id] AS [SellerOrderId], so.[SubOrderNumber], so.[SellerId], s.[StoreName], so.[DeliveredAt], so.[Status]
    FROM [ordering].[SellerOrders] so
    JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
    JOIN [sellers].[Sellers] s ON s.[Id] = so.[SellerId]
    WHERE so.[SubOrderNumber] = @SubOrderNumber AND o.[UserId] = @UserId;
END
GO

-- Stored Procedures/catalog/usp_Product_SetRating.sql
-- Stores a product's rating summary (average and count of published reviews, calculated by
-- reviews.usp_Review_ProductStats). Called by the API in the same unit of work as the review change. Does not touch
-- UpdatedAt or the moderation status: a rating is not a product edit.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_SetRating]
    @ProductId   BIGINT,
    @AvgRating   DECIMAL (3, 2),
    @RatingCount INT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [catalog].[Products]
    SET [AvgRating] = CASE WHEN @RatingCount > 0 THEN @AvgRating ELSE 0 END,
        [RatingCount] = CASE WHEN @RatingCount > 0 THEN @RatingCount ELSE 0 END
    WHERE [Id] = @ProductId;

    IF @@ROWCOUNT = 0
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
END
GO

-- Stored Procedures/sellers/usp_Seller_SetRating.sql
-- Stores a seller's average rating from buyers (reviews.SellerRatings, averaged by reviews.usp_SellerRating_Save).
-- NULL clears it (no ratings yet). Called by the API in the same unit of work as the rating.
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_SetRating]
    @SellerId BIGINT,
    @Rating   DECIMAL (3, 2) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [sellers].[Sellers] SET [Rating] = @Rating WHERE [Id] = @SellerId;

    IF @@ROWCOUNT = 0
        THROW 54404, N'Sellers.NotFound|Seller not found.', 1;
END
GO

-- Stored Procedures/content/usp_Banner_Delete.sql
-- Deletes a banner. Uploaded pictures stay in storage (the same picture may be used by another banner or section).
CREATE OR ALTER PROCEDURE [content].[usp_Banner_Delete]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM [content].[Banners] WHERE [Id] = @Id;

    IF @@ROWCOUNT = 0
        THROW 64404, N'Content.BannerNotFound|Banner not found.', 1;
END
GO

-- Stored Procedures/content/usp_Banner_Get.sql
-- One banner by id (admin). No row when it does not exist.
CREATE OR ALTER PROCEDURE [content].[usp_Banner_Get]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT b.[Id], b.[Placement], b.[Name], b.[Eyebrow], b.[Title], b.[AltTitle], b.[Subtitle], b.[ImageUrl], b.[MobileImageUrl],
           b.[ImageAlt], b.[LinkUrl], b.[CtaText], b.[SecondaryLinkUrl], b.[SecondaryCtaText], b.[Theme], b.[AccentColour],
           b.[PriceSource], b.[SortOrder], b.[StartsAt], b.[EndsAt], b.[IsActive], b.[CreatedAt], b.[UpdatedAt], b.[RowVer]
    FROM [content].[Banners] b
    WHERE b.[Id] = @Id;
END
GO

-- Stored Procedures/content/usp_Banner_List.sql
-- Banners in display order. Storefront: @ActiveAt = now (UTC) returns only active banners inside their schedule.
-- Admin: @ActiveAt NULL returns every banner. @Placement filters one placement ('home.hero' ...).
CREATE OR ALTER PROCEDURE [content].[usp_Banner_List]
    @Placement VARCHAR (40)  = NULL,
    @ActiveAt  DATETIME2 (3) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT b.[Id], b.[Placement], b.[Name], b.[Eyebrow], b.[Title], b.[AltTitle], b.[Subtitle], b.[ImageUrl], b.[MobileImageUrl],
           b.[ImageAlt], b.[LinkUrl], b.[CtaText], b.[SecondaryLinkUrl], b.[SecondaryCtaText], b.[Theme], b.[AccentColour],
           b.[PriceSource], b.[SortOrder], b.[StartsAt], b.[EndsAt], b.[IsActive], b.[CreatedAt], b.[UpdatedAt], b.[RowVer]
    FROM [content].[Banners] b
    WHERE (@Placement IS NULL OR b.[Placement] = @Placement)
      AND (@ActiveAt IS NULL OR (b.[IsActive] = 1
                                 AND (b.[StartsAt] IS NULL OR b.[StartsAt] <= @ActiveAt)
                                 AND (b.[EndsAt] IS NULL OR b.[EndsAt] > @ActiveAt)))
    ORDER BY b.[Placement], b.[SortOrder], b.[Id];
END
GO

-- Stored Procedures/content/usp_Banner_Save.sql
-- Creates (@Id NULL) or updates a banner. Returns the banner id. Updates check @RowVer when it is given.
CREATE OR ALTER PROCEDURE [content].[usp_Banner_Save]
    @Id               INT            = NULL,
    @Placement        VARCHAR (40),
    @Name             NVARCHAR (100),
    @Eyebrow          NVARCHAR (80)  = NULL,
    @Title            NVARCHAR (150),
    @AltTitle         NVARCHAR (150) = NULL,
    @Subtitle         NVARCHAR (400) = NULL,
    @ImageUrl         NVARCHAR (500) = NULL,
    @MobileImageUrl   NVARCHAR (500) = NULL,
    @ImageAlt         NVARCHAR (200) = NULL,
    @LinkUrl          NVARCHAR (500) = NULL,
    @CtaText          NVARCHAR (60)  = NULL,
    @SecondaryLinkUrl NVARCHAR (500) = NULL,
    @SecondaryCtaText NVARCHAR (60)  = NULL,
    @Theme            VARCHAR (20)   = 'dark',
    @AccentColour     CHAR (7)       = NULL,
    @PriceSource      VARCHAR (160)  = NULL,
    @SortOrder        INT            = 0,
    @StartsAt         DATETIME2 (3)  = NULL,
    @EndsAt           DATETIME2 (3)  = NULL,
    @IsActive         BIT            = 1,
    @RowVer           BINARY (8)     = NULL,
    @UserId           BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @EndsAt IS NOT NULL AND @StartsAt IS NOT NULL AND @EndsAt <= @StartsAt
        THROW 64400, N'Content.InvalidSchedule|The end date must be after the start date.', 1;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [content].[Banners]
            ([Placement], [Name], [Eyebrow], [Title], [AltTitle], [Subtitle], [ImageUrl], [MobileImageUrl], [ImageAlt], [LinkUrl],
             [CtaText], [SecondaryLinkUrl], [SecondaryCtaText], [Theme], [AccentColour], [PriceSource], [SortOrder], [StartsAt],
             [EndsAt], [IsActive], [CreatedAt], [CreatedBy])
        VALUES
            (@Placement, @Name, @Eyebrow, @Title, @AltTitle, @Subtitle, @ImageUrl, @MobileImageUrl, @ImageAlt, @LinkUrl,
             @CtaText, @SecondaryLinkUrl, @SecondaryCtaText, @Theme, @AccentColour, @PriceSource, @SortOrder, @StartsAt,
             @EndsAt, @IsActive, @Now, @UserId);
        SELECT CAST(SCOPE_IDENTITY() AS INT) AS [Id];
        RETURN;
    END

    BEGIN TRAN;

    DECLARE @CurrentRowVer BINARY (8);
    SELECT @CurrentRowVer = [RowVer] FROM [content].[Banners] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id;

    IF @CurrentRowVer IS NULL
        THROW 64404, N'Content.BannerNotFound|Banner not found.', 1;
    IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
        THROW 64409, N'Content.Concurrency|This banner was changed by someone else. Reload and try again.', 1;

    UPDATE [content].[Banners]
    SET [Placement] = @Placement, [Name] = @Name, [Eyebrow] = @Eyebrow, [Title] = @Title, [AltTitle] = @AltTitle,
        [Subtitle] = @Subtitle, [ImageUrl] = @ImageUrl, [MobileImageUrl] = @MobileImageUrl, [ImageAlt] = @ImageAlt,
        [LinkUrl] = @LinkUrl, [CtaText] = @CtaText, [SecondaryLinkUrl] = @SecondaryLinkUrl, [SecondaryCtaText] = @SecondaryCtaText,
        [Theme] = @Theme, [AccentColour] = @AccentColour, [PriceSource] = @PriceSource, [SortOrder] = @SortOrder,
        [StartsAt] = @StartsAt, [EndsAt] = @EndsAt, [IsActive] = @IsActive, [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    WHERE [Id] = @Id;

    COMMIT;

    SELECT @Id AS [Id];
END
GO

-- Stored Procedures/content/usp_HomeSection_Delete.sql
-- Deletes a home section and its items.
CREATE OR ALTER PROCEDURE [content].[usp_HomeSection_Delete]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM [content].[HomeSections] WHERE [Id] = @Id;

    IF @@ROWCOUNT = 0
        THROW 64404, N'Content.SectionNotFound|Home section not found.', 1;
END
GO

-- Stored Procedures/content/usp_HomeSection_Get.sql
-- One home section with all its items (admin). Results: 1 section (no row when not found), 2 items.
CREATE OR ALTER PROCEDURE [content].[usp_HomeSection_Get]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT s.[Id], s.[Page], s.[Type], s.[Name], s.[Eyebrow], s.[Title], s.[Subtitle], s.[Body], s.[LinkUrl], s.[LinkText],
           s.[Placement], s.[SourceRule], s.[SortOrder], s.[IsActive], s.[StartsAt], s.[EndsAt], s.[CreatedAt], s.[UpdatedAt],
           s.[RowVer],
           (SELECT COUNT(*) FROM [content].[HomeSectionItems] i WHERE i.[SectionId] = s.[Id]) AS [ItemCount]
    FROM [content].[HomeSections] s
    WHERE s.[Id] = @Id;

    SELECT i.[Id], i.[SectionId], i.[ItemType], i.[Title], i.[Subtitle], i.[Body], i.[ImageUrl], i.[ImageAlt], i.[LinkUrl],
           i.[CtaText], i.[IconKey], i.[Colour], i.[Variant], i.[SortOrder], i.[IsActive]
    FROM [content].[HomeSectionItems] i
    WHERE i.[SectionId] = @Id
    ORDER BY i.[SortOrder], i.[Id];
END
GO

-- Stored Procedures/content/usp_HomeSection_List.sql
-- The sections of a page in display order, then their items.
-- Storefront: @ActiveAt = now (UTC): only active sections inside their schedule, and only their active items.
-- Admin: @ActiveAt NULL: every section and item.
-- Results: 1 sections, 2 items (SectionId, SortOrder).
CREATE OR ALTER PROCEDURE [content].[usp_HomeSection_List]
    @Page     VARCHAR (30)  = 'home',
    @ActiveAt DATETIME2 (3) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Sections TABLE ([Id] INT PRIMARY KEY);

    INSERT INTO @Sections ([Id])
    SELECT s.[Id]
    FROM [content].[HomeSections] s
    WHERE s.[Page] = @Page
      AND (@ActiveAt IS NULL OR (s.[IsActive] = 1
                                 AND (s.[StartsAt] IS NULL OR s.[StartsAt] <= @ActiveAt)
                                 AND (s.[EndsAt] IS NULL OR s.[EndsAt] > @ActiveAt)));

    SELECT s.[Id], s.[Page], s.[Type], s.[Name], s.[Eyebrow], s.[Title], s.[Subtitle], s.[Body], s.[LinkUrl], s.[LinkText],
           s.[Placement], s.[SourceRule], s.[SortOrder], s.[IsActive], s.[StartsAt], s.[EndsAt], s.[CreatedAt], s.[UpdatedAt],
           s.[RowVer],
           (SELECT COUNT(*) FROM [content].[HomeSectionItems] i WHERE i.[SectionId] = s.[Id]) AS [ItemCount]
    FROM [content].[HomeSections] s
    JOIN @Sections f ON f.[Id] = s.[Id]
    ORDER BY s.[SortOrder], s.[Id];

    SELECT i.[Id], i.[SectionId], i.[ItemType], i.[Title], i.[Subtitle], i.[Body], i.[ImageUrl], i.[ImageAlt], i.[LinkUrl],
           i.[CtaText], i.[IconKey], i.[Colour], i.[Variant], i.[SortOrder], i.[IsActive]
    FROM [content].[HomeSectionItems] i
    JOIN @Sections f ON f.[Id] = i.[SectionId]
    WHERE (@ActiveAt IS NULL OR i.[IsActive] = 1)
    ORDER BY i.[SectionId], i.[SortOrder], i.[Id];
END
GO

-- Stored Procedures/content/usp_HomeSection_Reorder.sql
-- Puts the sections of a page in the order of @SectionIds (Ordinal): SortOrder becomes 10, 20, 30 ...
-- Every section of the page must be listed exactly once.
CREATE OR ALTER PROCEDURE [content].[usp_HomeSection_Reorder]
    @Page       VARCHAR (30) = 'home',
    @SectionIds [catalog].[IdListTvp] READONLY,
    @UserId     BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @PageCount INT = (SELECT COUNT(*) FROM [content].[HomeSections] WITH (UPDLOCK, HOLDLOCK) WHERE [Page] = @Page);
    DECLARE @Matched INT = (SELECT COUNT(*) FROM @SectionIds l JOIN [content].[HomeSections] s ON s.[Id] = l.[Id] AND s.[Page] = @Page);

    IF @Matched <> @PageCount OR (SELECT COUNT(*) FROM @SectionIds) <> @PageCount
        THROW 64409, N'Content.ReorderMismatch|The list of sections has changed. Reload and try again.', 1;

    UPDATE s
    SET [SortOrder] = o.[Position] * 10, [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId
    FROM [content].[HomeSections] s
    JOIN (SELECT [Id], ROW_NUMBER() OVER (ORDER BY [Ordinal], [Id]) AS [Position] FROM @SectionIds) o ON o.[Id] = s.[Id];

    COMMIT;
END
GO

-- Stored Procedures/content/usp_HomeSection_Save.sql
-- Creates (@Id NULL) or updates a home section and replaces its items with @Items. Returns the section id.
-- A new section without @SortOrder goes to the end of the page. Updates check @RowVer when it is given.
CREATE OR ALTER PROCEDURE [content].[usp_HomeSection_Save]
    @Id         INT             = NULL,
    @Page       VARCHAR (30)    = 'home',
    @Type       VARCHAR (30),
    @Name       NVARCHAR (100),
    @Eyebrow    NVARCHAR (80)   = NULL,
    @Title      NVARCHAR (200)  = NULL,
    @Subtitle   NVARCHAR (400)  = NULL,
    @Body       NVARCHAR (MAX)  = NULL,
    @LinkUrl    NVARCHAR (500)  = NULL,
    @LinkText   NVARCHAR (60)   = NULL,
    @Placement  VARCHAR (40)    = NULL,
    @SourceRule NVARCHAR (1000) = NULL,
    @SortOrder  INT             = NULL,
    @IsActive   BIT             = 1,
    @StartsAt   DATETIME2 (3)   = NULL,
    @EndsAt     DATETIME2 (3)   = NULL,
    @Items      [content].[HomeSectionItemTvp] READONLY,
    @RowVer     BINARY (8)      = NULL,
    @UserId     BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @EndsAt IS NOT NULL AND @StartsAt IS NOT NULL AND @EndsAt <= @StartsAt
        THROW 64400, N'Content.InvalidSchedule|The end date must be after the start date.', 1;
    IF @SourceRule IS NOT NULL AND ISJSON(@SourceRule) <> 1
        THROW 64400, N'Content.InvalidSourceRule|The product rule must be valid JSON.', 1;

    BEGIN TRAN;

    IF @Id IS NULL
    BEGIN
        IF @SortOrder IS NULL
            SELECT @SortOrder = ISNULL(MAX([SortOrder]), 0) + 10 FROM [content].[HomeSections] WITH (UPDLOCK, HOLDLOCK) WHERE [Page] = @Page;

        INSERT INTO [content].[HomeSections]
            ([Page], [Type], [Name], [Eyebrow], [Title], [Subtitle], [Body], [LinkUrl], [LinkText], [Placement], [SourceRule],
             [SortOrder], [IsActive], [StartsAt], [EndsAt], [CreatedAt], [CreatedBy])
        VALUES
            (@Page, @Type, @Name, @Eyebrow, @Title, @Subtitle, @Body, @LinkUrl, @LinkText, @Placement, @SourceRule,
             @SortOrder, @IsActive, @StartsAt, @EndsAt, @Now, @UserId);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        DECLARE @CurrentRowVer BINARY (8), @CurrentSort INT;
        SELECT @CurrentRowVer = [RowVer], @CurrentSort = [SortOrder]
        FROM [content].[HomeSections] WITH (UPDLOCK, HOLDLOCK)
        WHERE [Id] = @Id;

        IF @CurrentRowVer IS NULL
            THROW 64404, N'Content.SectionNotFound|Home section not found.', 1;
        IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
            THROW 64409, N'Content.Concurrency|This section was changed by someone else. Reload and try again.', 1;

        UPDATE [content].[HomeSections]
        SET [Type] = @Type, [Name] = @Name, [Eyebrow] = @Eyebrow, [Title] = @Title, [Subtitle] = @Subtitle, [Body] = @Body,
            [LinkUrl] = @LinkUrl, [LinkText] = @LinkText, [Placement] = @Placement, [SourceRule] = @SourceRule,
            [SortOrder] = ISNULL(@SortOrder, @CurrentSort), [IsActive] = @IsActive, [StartsAt] = @StartsAt, [EndsAt] = @EndsAt,
            [UpdatedAt] = @Now, [UpdatedBy] = @UserId
        WHERE [Id] = @Id;

        DELETE FROM [content].[HomeSectionItems] WHERE [SectionId] = @Id;
    END

    INSERT INTO [content].[HomeSectionItems]
        ([SectionId], [ItemType], [Title], [Subtitle], [Body], [ImageUrl], [ImageAlt], [LinkUrl], [CtaText], [IconKey], [Colour],
         [Variant], [SortOrder], [IsActive], [CreatedAt])
    SELECT @Id, i.[ItemType], i.[Title], i.[Subtitle], i.[Body], i.[ImageUrl], i.[ImageAlt], i.[LinkUrl], i.[CtaText], i.[IconKey],
           i.[Colour], i.[Variant], i.[SortOrder], i.[IsActive], @Now
    FROM @Items i;

    COMMIT;

    SELECT @Id AS [Id];
END
GO

-- Stored Procedures/content/usp_Page_Delete.sql
-- Deletes a CMS page. System pages (linked from the footer) cannot be deleted; unpublish them instead.
CREATE OR ALTER PROCEDURE [content].[usp_Page_Delete]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @IsSystem BIT = (SELECT [IsSystem] FROM [content].[CmsPages] WHERE [Id] = @Id);

    IF @IsSystem IS NULL
        THROW 64404, N'Content.PageNotFound|Page not found.', 1;
    IF @IsSystem = 1
        THROW 64409, N'Content.SystemPage|This page is linked from the site and cannot be deleted. Unpublish it instead.', 1;

    DELETE FROM [content].[CmsPages] WHERE [Id] = @Id;
END
GO

-- Stored Procedures/content/usp_Page_Get.sql
-- One CMS page with its body, by id or slug. @PublishedOnly = 1 (storefront) hides unpublished pages.
CREATE OR ALTER PROCEDURE [content].[usp_Page_Get]
    @Id            INT          = NULL,
    @Slug          VARCHAR (80) = NULL,
    @PublishedOnly BIT          = 1
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.[Id], p.[Slug], p.[Title], p.[MetaDescription], p.[Body], p.[PageGroup], p.[SortOrder], p.[IsPublished], p.[IsSystem],
           p.[PublishedAt], p.[CreatedAt], p.[UpdatedAt], p.[RowVer]
    FROM [content].[CmsPages] p
    WHERE ((@Id IS NOT NULL AND p.[Id] = @Id) OR (@Id IS NULL AND p.[Slug] = @Slug))
      AND (@PublishedOnly = 0 OR p.[IsPublished] = 1);
END
GO

-- Stored Procedures/content/usp_Page_List.sql
-- CMS pages without their body, ordered by group and SortOrder. Storefront: @PublishedOnly = 1. @PageGroup filters
-- one group ('info', 'policy', 'help').
CREATE OR ALTER PROCEDURE [content].[usp_Page_List]
    @PublishedOnly BIT         = 1,
    @PageGroup     VARCHAR (20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.[Id], p.[Slug], p.[Title], p.[MetaDescription], p.[PageGroup], p.[SortOrder], p.[IsPublished], p.[IsSystem],
           p.[PublishedAt], p.[CreatedAt], p.[UpdatedAt], p.[RowVer]
    FROM [content].[CmsPages] p
    WHERE (@PublishedOnly = 0 OR p.[IsPublished] = 1)
      AND (@PageGroup IS NULL OR p.[PageGroup] = @PageGroup)
    ORDER BY p.[PageGroup], p.[SortOrder], p.[Title];
END
GO

-- Stored Procedures/content/usp_Page_Save.sql
-- Creates (@Id NULL) or updates a CMS page. Returns the page id. The slug of a system page cannot change.
-- PublishedAt is set the first time a page is published. Updates check @RowVer when it is given.
CREATE OR ALTER PROCEDURE [content].[usp_Page_Save]
    @Id              INT            = NULL,
    @Slug            VARCHAR (80),
    @Title           NVARCHAR (150),
    @MetaDescription NVARCHAR (300) = NULL,
    @Body            NVARCHAR (MAX),
    @PageGroup       VARCHAR (20)   = 'info',
    @SortOrder       INT            = 0,
    @IsPublished     BIT            = 0,
    @RowVer          BINARY (8)     = NULL,
    @UserId          BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    IF EXISTS (SELECT 1 FROM [content].[CmsPages] WITH (UPDLOCK, HOLDLOCK) WHERE [Slug] = @Slug AND (@Id IS NULL OR [Id] <> @Id))
        THROW 64409, N'Content.DuplicateSlug|Another page already uses this address.', 1;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [content].[CmsPages]
            ([Slug], [Title], [MetaDescription], [Body], [PageGroup], [SortOrder], [IsPublished], [PublishedAt], [CreatedAt], [CreatedBy])
        VALUES
            (@Slug, @Title, @MetaDescription, @Body, @PageGroup, @SortOrder, @IsPublished,
             CASE WHEN @IsPublished = 1 THEN @Now END, @Now, @UserId);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        DECLARE @CurrentRowVer BINARY (8), @CurrentSlug VARCHAR (80), @IsSystem BIT;
        SELECT @CurrentRowVer = [RowVer], @CurrentSlug = [Slug], @IsSystem = [IsSystem]
        FROM [content].[CmsPages] WITH (UPDLOCK, HOLDLOCK)
        WHERE [Id] = @Id;

        IF @CurrentRowVer IS NULL
            THROW 64404, N'Content.PageNotFound|Page not found.', 1;
        IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
            THROW 64409, N'Content.Concurrency|This page was changed by someone else. Reload and try again.', 1;
        IF @IsSystem = 1 AND @Slug <> @CurrentSlug
            THROW 64409, N'Content.SystemPageSlug|The address of this page is linked from the site and cannot change.', 1;

        UPDATE [content].[CmsPages]
        SET [Slug] = @Slug, [Title] = @Title, [MetaDescription] = @MetaDescription, [Body] = @Body, [PageGroup] = @PageGroup,
            [SortOrder] = @SortOrder, [IsPublished] = @IsPublished,
            [PublishedAt] = CASE WHEN @IsPublished = 1 THEN ISNULL([PublishedAt], @Now) ELSE [PublishedAt] END,
            [UpdatedAt] = @Now, [UpdatedBy] = @UserId
        WHERE [Id] = @Id;
    END

    COMMIT;

    SELECT @Id AS [Id];
END
GO

-- Stored Procedures/content/usp_Setting_List.sql
-- Platform settings. Storefront: @PublicOnly = 1. Admin: all, grouped for the settings screen.
CREATE OR ALTER PROCEDURE [content].[usp_Setting_List]
    @PublicOnly BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    SELECT s.[Key], s.[Value], s.[ValueType], s.[GroupName], s.[Label], s.[Description], s.[IsPublic], s.[SortOrder],
           s.[UpdatedAt], s.[UpdatedBy], s.[RowVer]
    FROM [content].[PlatformSettings] s
    WHERE (@PublicOnly = 0 OR s.[IsPublic] = 1)
    ORDER BY s.[GroupName], s.[SortOrder], s.[Key];
END
GO

-- Stored Procedures/content/usp_Setting_Update.sql
-- Changes the value of an existing setting (keys are seeded, not created by admins). Checks @RowVer when it is given.
-- Returns the updated row.
CREATE OR ALTER PROCEDURE [content].[usp_Setting_Update]
    @Key    VARCHAR (80),
    @Value  NVARCHAR (2000),
    @RowVer BINARY (8) = NULL,
    @UserId BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @CurrentRowVer BINARY (8);
    SELECT @CurrentRowVer = [RowVer] FROM [content].[PlatformSettings] WITH (UPDLOCK, HOLDLOCK) WHERE [Key] = @Key;

    IF @CurrentRowVer IS NULL
        THROW 64404, N'Content.SettingNotFound|Setting not found.', 1;
    IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
        THROW 64409, N'Content.Concurrency|This setting was changed by someone else. Reload and try again.', 1;

    UPDATE [content].[PlatformSettings]
    SET [Value] = @Value, [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId
    WHERE [Key] = @Key;

    COMMIT;

    SELECT s.[Key], s.[Value], s.[ValueType], s.[GroupName], s.[Label], s.[Description], s.[IsPublic], s.[SortOrder],
           s.[UpdatedAt], s.[UpdatedBy], s.[RowVer]
    FROM [content].[PlatformSettings] s
    WHERE s.[Key] = @Key;
END
GO

-- Stored Procedures/support/usp_Ticket_AddMessage.sql
-- Adds a message (and its attachments) to a ticket and moves the ticket on:
--   Requester (@AuthorRole 1): a reply on a ticket waiting for them or resolved re-opens it (Open); otherwise the status
--     stays. @UserId + @RequesterType restrict the call to the requester's own ticket.
--   Agent (@AuthorRole 2), public reply: the status becomes @NewStatus (2 InProgress, 3 AwaitingRequester, 4 Resolved or
--     5 Closed), AwaitingRequester by default. The first agent reply sets FirstResponseAt.
--   Agent internal note (@IsInternal 1): never shown to the requester; the status changes only when @NewStatus is set.
-- A closed ticket takes no more messages. Results: TicketId, MessageId, FromStatus, ToStatus.
CREATE OR ALTER PROCEDURE [support].[usp_Ticket_AddMessage]
    @TicketId      BIGINT,
    @AuthorUserId  BIGINT,
    @AuthorRole    TINYINT,
    @AuthorName    NVARCHAR (150)  = NULL,
    @Body          NVARCHAR (4000),
    @IsInternal    BIT             = 0,
    @NewStatus     TINYINT         = NULL,
    @UserId        BIGINT          = NULL,
    @RequesterType TINYINT         = NULL,
    @Attachments   [support].[TicketAttachmentTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT, @To TINYINT, @MessageId BIGINT;

    IF NULLIF(LTRIM(RTRIM(@Body)), N'') IS NULL
        THROW 65400, N'Support.MessageRequired|Write a message.', 1;
    IF @AuthorRole NOT IN (1, 2)
        THROW 65400, N'Support.InvalidAuthor|Unsupported message author.', 1;
    IF @AuthorRole = 1 AND (@IsInternal = 1 OR @NewStatus IS NOT NULL)
        THROW 65400, N'Support.InvalidMessage|Requesters cannot add internal notes or change the status.', 1;
    IF @NewStatus IS NOT NULL AND @NewStatus NOT BETWEEN 2 AND 5
        THROW 65400, N'Support.InvalidStatus|Choose In progress, Waiting for reply, Resolved or Closed.', 1;

    BEGIN TRAN;

    SELECT @From = [Status]
    FROM [support].[Tickets] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @TicketId
      AND (@UserId IS NULL OR [UserId] = @UserId)
      AND (@RequesterType IS NULL OR [RequesterType] = @RequesterType);

    IF @From IS NULL
        THROW 65404, N'Support.TicketNotFound|Ticket not found.', 1;
    IF @From = 5
        THROW 65409, N'Support.TicketClosed|This ticket is closed. Please raise a new ticket if you still need help.', 1;

    SET @To = CASE
                  WHEN @AuthorRole = 1 THEN CASE WHEN @From IN (3, 4) THEN 1 ELSE @From END
                  WHEN @IsInternal = 1 THEN ISNULL(@NewStatus, @From)
                  ELSE ISNULL(@NewStatus, 3)
              END;

    INSERT INTO [support].[TicketMessages] ([TicketId], [AuthorUserId], [AuthorRole], [AuthorName], [Body], [IsInternal], [CreatedAt])
    VALUES (@TicketId, @AuthorUserId, @AuthorRole, @AuthorName, @Body, @IsInternal, @Now);
    SET @MessageId = SCOPE_IDENTITY();

    INSERT INTO [support].[TicketAttachments] ([TicketId], [MessageId], [FileKey], [FileName], [ContentType], [SizeBytes], [CreatedAt])
    SELECT @TicketId, @MessageId, a.[FileKey], a.[FileName], a.[ContentType], a.[SizeBytes], @Now
    FROM @Attachments a
    ORDER BY a.[SortOrder];

    UPDATE [support].[Tickets]
    SET [Status] = @To,
        [MessageCount] = [MessageCount] + CASE WHEN @IsInternal = 0 THEN 1 ELSE 0 END,
        [LastMessageAt] = CASE WHEN @IsInternal = 0 THEN @Now ELSE [LastMessageAt] END,
        [LastReplyBy] = CASE WHEN @IsInternal = 0 THEN @AuthorRole ELSE [LastReplyBy] END,
        [FirstResponseAt] = CASE WHEN @AuthorRole = 2 AND @IsInternal = 0 AND [FirstResponseAt] IS NULL THEN @Now ELSE [FirstResponseAt] END,
        [ResolvedAt] = CASE WHEN @To = 4 AND @From <> 4 THEN @Now WHEN @To < 4 THEN NULL ELSE [ResolvedAt] END,
        [ClosedAt] = CASE WHEN @To = 5 THEN @Now ELSE [ClosedAt] END,
        [UpdatedAt] = @Now,
        [UpdatedBy] = @AuthorUserId
    WHERE [Id] = @TicketId;

    COMMIT;

    SELECT @TicketId AS [TicketId], @MessageId AS [MessageId], @From AS [FromStatus], @To AS [ToStatus];
END
GO

-- Stored Procedures/support/usp_Ticket_CloseResolved.sql
-- Closes up to @Top tickets that have been Resolved since before @ResolvedBefore (UTC) without a reply from the
-- requester. Used by the support background job (Support:AutoCloseDays). Returns the closed tickets.
CREATE OR ALTER PROCEDURE [support].[usp_Ticket_CloseResolved]
    @ResolvedBefore DATETIME2 (3),
    @Top            INT = 100
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Closed TABLE ([Id] BIGINT PRIMARY KEY, [TicketNumber] VARCHAR (16) NOT NULL);

    BEGIN TRAN;

    UPDATE TOP (@Top) t
    SET [Status] = 5, [ClosedAt] = @Now, [UpdatedAt] = @Now, [UpdatedBy] = NULL
    OUTPUT inserted.[Id], inserted.[TicketNumber] INTO @Closed ([Id], [TicketNumber])
    FROM [support].[Tickets] t WITH (UPDLOCK, READPAST)
    WHERE t.[Status] = 4 AND t.[ResolvedAt] < @ResolvedBefore;

    INSERT INTO [support].[TicketMessages] ([TicketId], [AuthorUserId], [AuthorRole], [AuthorName], [Body], [IsInternal], [CreatedAt])
    SELECT c.[Id], NULL, 3, N'VIENTO Support', N'Ticket closed automatically because there was no further reply after it was resolved.', 0, @Now
    FROM @Closed c;

    COMMIT;

    SELECT c.[Id], c.[TicketNumber] FROM @Closed c ORDER BY c.[Id];
END
GO

-- Stored Procedures/support/usp_Ticket_Create.sql
-- Raises a ticket with its first message (and attachments) in one transaction.
-- The API has already checked the order belongs to the requester and saved the files to private storage.
-- A requester may have at most @MaxOpen tickets that are not resolved or closed (per requester type).
-- Returns the new ticket's Id, TicketNumber and first MessageId.
CREATE OR ALTER PROCEDURE [support].[usp_Ticket_Create]
    @UserId          BIGINT,
    @RequesterType   TINYINT,
    @RequesterName   NVARCHAR (150),
    @RequesterMobile VARCHAR (16)    = NULL,
    @RequesterEmail  NVARCHAR (254)  = NULL,
    @SellerId        BIGINT          = NULL,
    @SellerName      NVARCHAR (150)  = NULL,
    @OrderId         BIGINT          = NULL,
    @OrderNumber     VARCHAR (16)    = NULL,
    @SubOrderNumber  VARCHAR (24)    = NULL,
    @Category        VARCHAR (20),
    @Subject         NVARCHAR (200),
    @Priority        TINYINT         = 2,
    @Body            NVARCHAR (4000),
    @Attachments     [support].[TicketAttachmentTvp] READONLY,
    @MaxOpen         INT             = 10
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @TicketId BIGINT, @MessageId BIGINT, @Number VARCHAR (16);

    IF NULLIF(LTRIM(RTRIM(@Subject)), N'') IS NULL OR NULLIF(LTRIM(RTRIM(@Body)), N'') IS NULL
        THROW 65400, N'Support.MessageRequired|Enter a subject and describe the problem.', 1;

    BEGIN TRAN;

    IF (SELECT COUNT(*) FROM [support].[Tickets] WITH (UPDLOCK, HOLDLOCK)
        WHERE [UserId] = @UserId AND [RequesterType] = @RequesterType AND [Status] < 4) >= @MaxOpen
        THROW 65409, N'Support.TooManyOpenTickets|You already have several open tickets. Please continue in one of them, or wait until they are resolved.', 1;

    INSERT INTO [support].[Tickets]
        ([TicketNumber], [UserId], [RequesterType], [RequesterName], [RequesterMobile], [RequesterEmail], [SellerId], [SellerName],
         [OrderId], [OrderNumber], [SubOrderNumber], [Category], [Subject], [Status], [Priority], [MessageCount], [LastMessageAt],
         [LastReplyBy], [CreatedAt], [CreatedBy])
    VALUES
        (CONCAT('~', LEFT(REPLACE(CONVERT(VARCHAR (36), NEWID()), '-', ''), 15)), @UserId, @RequesterType, @RequesterName,
         @RequesterMobile, @RequesterEmail, @SellerId, @SellerName, @OrderId, @OrderNumber, @SubOrderNumber, @Category,
         LTRIM(RTRIM(@Subject)), 1, @Priority, 1, @Now, 1, @Now, @UserId);
    SET @TicketId = SCOPE_IDENTITY();

    -- TK + yyMM (India time) + 6-digit number from the id.
    SET @Number = CONCAT('TK', FORMAT(DATEADD(MINUTE, 330, @Now), 'yyMM'), RIGHT(CONCAT('000000', @TicketId), 6));
    UPDATE [support].[Tickets] SET [TicketNumber] = @Number WHERE [Id] = @TicketId;

    INSERT INTO [support].[TicketMessages] ([TicketId], [AuthorUserId], [AuthorRole], [AuthorName], [Body], [IsInternal], [CreatedAt])
    VALUES (@TicketId, @UserId, 1, @RequesterName, @Body, 0, @Now);
    SET @MessageId = SCOPE_IDENTITY();

    INSERT INTO [support].[TicketAttachments] ([TicketId], [MessageId], [FileKey], [FileName], [ContentType], [SizeBytes], [CreatedAt])
    SELECT @TicketId, @MessageId, a.[FileKey], a.[FileName], a.[ContentType], a.[SizeBytes], @Now
    FROM @Attachments a
    ORDER BY a.[SortOrder];

    COMMIT;

    SELECT @TicketId AS [TicketId], @Number AS [TicketNumber], @MessageId AS [MessageId];
END
GO

-- Stored Procedures/support/usp_Ticket_Get.sql
-- One ticket by number (or id). Requester view: @UserId + @RequesterType (another user's ticket is not returned) and
-- @IncludeInternal = 0. Admin view: @UserId NULL and @IncludeInternal = 1.
-- Results: 1 ticket, 2 messages (oldest first), 3 attachments.
CREATE OR ALTER PROCEDURE [support].[usp_Ticket_Get]
    @TicketNumber    VARCHAR (16) = NULL,
    @TicketId        BIGINT       = NULL,
    @UserId          BIGINT       = NULL,
    @RequesterType   TINYINT      = NULL,
    @IncludeInternal BIT          = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id BIGINT;
    SELECT @Id = t.[Id]
    FROM [support].[Tickets] t
    WHERE (t.[TicketNumber] = @TicketNumber OR t.[Id] = @TicketId)
      AND (@UserId IS NULL OR t.[UserId] = @UserId)
      AND (@RequesterType IS NULL OR t.[RequesterType] = @RequesterType);

    SELECT t.[Id], t.[TicketNumber], t.[UserId], t.[RequesterType], t.[RequesterName], t.[RequesterMobile], t.[RequesterEmail],
           t.[SellerId], t.[SellerName], t.[OrderId], t.[OrderNumber], t.[SubOrderNumber], t.[Category], t.[Subject], t.[Status],
           t.[Priority], t.[AssignedToUserId], t.[AssignedToName], t.[MessageCount], t.[LastMessageAt], t.[LastReplyBy],
           t.[FirstResponseAt], t.[ResolvedAt], t.[ClosedAt], t.[CreatedAt], t.[UpdatedAt], t.[RowVer]
    FROM [support].[Tickets] t
    WHERE t.[Id] = @Id;

    SELECT m.[Id], m.[AuthorUserId], m.[AuthorRole], m.[AuthorName], m.[Body], m.[IsInternal], m.[CreatedAt]
    FROM [support].[TicketMessages] m
    WHERE m.[TicketId] = @Id AND (@IncludeInternal = 1 OR m.[IsInternal] = 0)
    ORDER BY m.[Id];

    SELECT a.[Id], a.[MessageId], a.[FileKey], a.[FileName], a.[ContentType], a.[SizeBytes]
    FROM [support].[TicketAttachments] a
    JOIN [support].[TicketMessages] m ON m.[Id] = a.[MessageId]
    WHERE a.[TicketId] = @Id AND (@IncludeInternal = 1 OR m.[IsInternal] = 0)
    ORDER BY a.[Id];
END
GO

-- Stored Procedures/support/usp_Ticket_List.sql
-- Paged tickets. Requester: @UserId + @RequesterType. Admin queue: @UserId NULL plus filters.
-- @Statuses: comma-separated (e.g. '1,2'). @RequesterType also filters the admin queue (customers or sellers).
-- @AssignedToUserId: tickets assigned to that admin; @Unassigned = 1: tickets nobody has picked up.
-- @Search matches the ticket, order or sub-order number and the subject, and for admins also the requester's name,
-- mobile and store name. Sort: lastMessageAt (default), createdAt, priority.
CREATE OR ALTER PROCEDURE [support].[usp_Ticket_List]
    @UserId           BIGINT         = NULL,
    @RequesterType    TINYINT        = NULL,
    @Statuses         VARCHAR (20)   = NULL,
    @Category         VARCHAR (20)   = NULL,
    @Priority         TINYINT        = NULL,
    @AssignedToUserId BIGINT         = NULL,
    @Unassigned       BIT            = 0,
    @Search           NVARCHAR (100) = NULL,
    @PageNumber       INT            = 1,
    @PageSize         INT            = 20,
    @SortBy           VARCHAR (20)   = NULL,
    @SortDir          VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;
    DECLARE @StatusList TABLE ([Status] TINYINT PRIMARY KEY);
    INSERT INTO @StatusList ([Status])
    SELECT DISTINCT TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT)
    FROM STRING_SPLIT(NULLIF(LTRIM(RTRIM(@Statuses)), ''), ',')
    WHERE TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT) IS NOT NULL;
    DECLARE @AnyStatus BIT = CASE WHEN EXISTS (SELECT 1 FROM @StatusList) THEN 0 ELSE 1 END;

    SELECT t.[Id], t.[TicketNumber], t.[RequesterType], t.[RequesterName], t.[RequesterMobile], t.[SellerName], t.[OrderNumber],
           t.[SubOrderNumber], t.[Category], t.[Subject], t.[Status], t.[Priority], t.[AssignedToUserId], t.[AssignedToName],
           t.[MessageCount], t.[LastMessageAt], t.[LastReplyBy], t.[CreatedAt], t.[ResolvedAt], t.[ClosedAt]
    FROM [support].[Tickets] t
    WHERE (@UserId IS NULL OR t.[UserId] = @UserId)
      AND (@RequesterType IS NULL OR t.[RequesterType] = @RequesterType)
      AND (@AnyStatus = 1 OR t.[Status] IN (SELECT [Status] FROM @StatusList))
      AND (@Category IS NULL OR t.[Category] = @Category)
      AND (@Priority IS NULL OR t.[Priority] = @Priority)
      AND (@AssignedToUserId IS NULL OR t.[AssignedToUserId] = @AssignedToUserId)
      AND (@Unassigned = 0 OR t.[AssignedToUserId] IS NULL)
      AND (@Pattern IS NULL OR t.[TicketNumber] LIKE @Pattern OR t.[OrderNumber] LIKE @Pattern OR t.[SubOrderNumber] LIKE @Pattern
           OR t.[Subject] LIKE @Pattern
           OR (@UserId IS NULL AND (t.[RequesterName] LIKE @Pattern OR t.[RequesterMobile] LIKE @Pattern OR t.[SellerName] LIKE @Pattern)))
    ORDER BY
        CASE WHEN @SortBy = 'priority' AND @Desc = 0 THEN t.[Priority] END ASC,
        CASE WHEN @SortBy = 'priority' AND @Desc = 1 THEN t.[Priority] END DESC,
        CASE WHEN @SortBy = 'createdAt' AND @Desc = 0 THEN t.[CreatedAt] END ASC,
        CASE WHEN @SortBy = 'createdAt' AND @Desc = 1 THEN t.[CreatedAt] END DESC,
        CASE WHEN ISNULL(@SortBy, '') NOT IN ('priority', 'createdAt') AND @Desc = 0 THEN t.[LastMessageAt] END ASC,
        CASE WHEN ISNULL(@SortBy, '') NOT IN ('priority', 'createdAt') AND @Desc = 1 THEN t.[LastMessageAt] END DESC,
        t.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [support].[Tickets] t
    WHERE (@UserId IS NULL OR t.[UserId] = @UserId)
      AND (@RequesterType IS NULL OR t.[RequesterType] = @RequesterType)
      AND (@AnyStatus = 1 OR t.[Status] IN (SELECT [Status] FROM @StatusList))
      AND (@Category IS NULL OR t.[Category] = @Category)
      AND (@Priority IS NULL OR t.[Priority] = @Priority)
      AND (@AssignedToUserId IS NULL OR t.[AssignedToUserId] = @AssignedToUserId)
      AND (@Unassigned = 0 OR t.[AssignedToUserId] IS NULL)
      AND (@Pattern IS NULL OR t.[TicketNumber] LIKE @Pattern OR t.[OrderNumber] LIKE @Pattern OR t.[SubOrderNumber] LIKE @Pattern
           OR t.[Subject] LIKE @Pattern
           OR (@UserId IS NULL AND (t.[RequesterName] LIKE @Pattern OR t.[RequesterMobile] LIKE @Pattern OR t.[SellerName] LIKE @Pattern)));
END
GO

-- Stored Procedures/support/usp_Ticket_StatusCounts.sql
-- Ticket counts for the admin queue tabs. Results: 1 one row per status (Status, Count); 2 open tickets (not resolved
-- or closed) nobody has picked up, and those assigned to @AssignedToUserId (the signed-in admin).
CREATE OR ALTER PROCEDURE [support].[usp_Ticket_StatusCounts]
    @AssignedToUserId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT t.[Status], COUNT(*) AS [Count]
    FROM [support].[Tickets] t
    GROUP BY t.[Status];

    SELECT ISNULL(SUM(CASE WHEN t.[AssignedToUserId] IS NULL THEN 1 ELSE 0 END), 0) AS [Unassigned],
           ISNULL(SUM(CASE WHEN t.[AssignedToUserId] = @AssignedToUserId THEN 1 ELSE 0 END), 0) AS [AssignedToMe]
    FROM [support].[Tickets] t
    WHERE t.[Status] < 4;
END
GO

-- Stored Procedures/support/usp_Ticket_Update.sql
-- Changes a ticket's status, priority and/or assignment and records each change as a System message.
-- Status changes are shown to the requester; priority and assignment changes are internal.
-- @AssignToUserId assigns the ticket (with @AssignToName as the display name); @Unassign = 1 clears it.
-- @UserId + @RequesterType restrict the call to the requester's own ticket (the API only lets requesters close).
-- @RowVer (optional) must match the ticket's current row version. A closed ticket cannot change.
-- Result: TicketId, FromStatus, ToStatus, Changed (0 when nothing was different).
CREATE OR ALTER PROCEDURE [support].[usp_Ticket_Update]
    @TicketId       BIGINT,
    @ByUserId       BIGINT,
    @ByName         NVARCHAR (150) = NULL,
    @Status         TINYINT        = NULL,
    @Priority       TINYINT        = NULL,
    @AssignToUserId BIGINT         = NULL,
    @AssignToName   NVARCHAR (150) = NULL,
    @Unassign       BIT            = 0,
    @Note           NVARCHAR (500) = NULL,
    @UserId         BIGINT         = NULL,
    @RequesterType  TINYINT        = NULL,
    @RowVer         BINARY (8)     = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT, @OldPriority TINYINT, @OldAssignee BIGINT, @CurrentRowVer BINARY (8);
    DECLARE @To TINYINT, @NewPriority TINYINT, @NewAssignee BIGINT, @NewAssigneeName NVARCHAR (150);
    DECLARE @Who NVARCHAR (150) = ISNULL(NULLIF(LTRIM(RTRIM(@ByName)), N''), N'VIENTO Support');

    IF @Status IS NOT NULL AND @Status NOT BETWEEN 1 AND 5
        THROW 65400, N'Support.InvalidStatus|Unsupported ticket status.', 1;
    IF @Priority IS NOT NULL AND @Priority NOT BETWEEN 1 AND 4
        THROW 65400, N'Support.InvalidPriority|Choose Low, Normal, High or Urgent.', 1;

    BEGIN TRAN;

    SELECT @From = [Status], @OldPriority = [Priority], @OldAssignee = [AssignedToUserId], @CurrentRowVer = CAST([RowVer] AS BINARY (8)),
           @NewAssigneeName = [AssignedToName]
    FROM [support].[Tickets] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @TicketId
      AND (@UserId IS NULL OR [UserId] = @UserId)
      AND (@RequesterType IS NULL OR [RequesterType] = @RequesterType);

    IF @From IS NULL
        THROW 65404, N'Support.TicketNotFound|Ticket not found.', 1;
    IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
        THROW 65409, N'Support.Concurrency|Someone else has just updated this ticket. Reload it and try again.', 1;

    SET @To = ISNULL(@Status, @From);
    SET @NewPriority = ISNULL(@Priority, @OldPriority);
    SET @NewAssignee = CASE WHEN @Unassign = 1 THEN NULL ELSE ISNULL(@AssignToUserId, @OldAssignee) END;
    IF @Unassign = 1 SET @NewAssigneeName = NULL;
    ELSE IF @AssignToUserId IS NOT NULL SET @NewAssigneeName = @AssignToName;

    IF @To = @From AND @NewPriority = @OldPriority AND ISNULL(@NewAssignee, -1) = ISNULL(@OldAssignee, -1)
    BEGIN
        COMMIT;
        SELECT @TicketId AS [TicketId], @From AS [FromStatus], @To AS [ToStatus], CAST(0 AS BIT) AS [Changed];
        RETURN;
    END

    IF @From = 5
        THROW 65409, N'Support.TicketClosed|This ticket is closed and cannot be changed.', 1;

    UPDATE [support].[Tickets]
    SET [Status] = @To,
        [Priority] = @NewPriority,
        [AssignedToUserId] = @NewAssignee,
        [AssignedToName] = @NewAssigneeName,
        [ResolvedAt] = CASE WHEN @To = 4 AND @From <> 4 THEN @Now WHEN @To < 4 THEN NULL ELSE [ResolvedAt] END,
        [ClosedAt] = CASE WHEN @To = 5 THEN @Now ELSE [ClosedAt] END,
        [UpdatedAt] = @Now,
        [UpdatedBy] = @ByUserId
    WHERE [Id] = @TicketId;

    IF @To <> @From
        INSERT INTO [support].[TicketMessages] ([TicketId], [AuthorUserId], [AuthorRole], [AuthorName], [Body], [IsInternal], [CreatedAt])
        VALUES (@TicketId, @ByUserId, 3, @Who,
                CONCAT(N'Status changed to ', CHOOSE(@To, N'Open', N'In progress', N'Waiting for your reply', N'Resolved', N'Closed'), N'.',
                       CASE WHEN NULLIF(LTRIM(RTRIM(@Note)), N'') IS NOT NULL THEN CONCAT(N' ', LTRIM(RTRIM(@Note))) ELSE N'' END),
                0, @Now);

    IF @NewPriority <> @OldPriority
        INSERT INTO [support].[TicketMessages] ([TicketId], [AuthorUserId], [AuthorRole], [AuthorName], [Body], [IsInternal], [CreatedAt])
        VALUES (@TicketId, @ByUserId, 3, @Who,
                CONCAT(N'Priority changed to ', CHOOSE(@NewPriority, N'Low', N'Normal', N'High', N'Urgent'), N' by ', @Who, N'.'), 1, @Now);

    IF ISNULL(@NewAssignee, -1) <> ISNULL(@OldAssignee, -1)
        INSERT INTO [support].[TicketMessages] ([TicketId], [AuthorUserId], [AuthorRole], [AuthorName], [Body], [IsInternal], [CreatedAt])
        VALUES (@TicketId, @ByUserId, 3, @Who,
                CASE WHEN @NewAssignee IS NULL THEN CONCAT(N'Unassigned by ', @Who, N'.')
                     ELSE CONCAT(N'Assigned to ', ISNULL(@NewAssigneeName, N'an agent'), N' by ', @Who, N'.') END, 1, @Now);

    COMMIT;

    SELECT @TicketId AS [TicketId], @From AS [FromStatus], @To AS [ToStatus], CAST(1 AS BIT) AS [Changed];
END
GO

-- Stored Procedures/support/usp_TicketAttachment_Get.sql
-- One attachment of a ticket, if the viewer may see it. Requester: @UserId + @RequesterType and @IncludeInternal = 0
-- (files on internal notes are not returned). Admin: @UserId NULL and @IncludeInternal = 1.
CREATE OR ALTER PROCEDURE [support].[usp_TicketAttachment_Get]
    @TicketNumber    VARCHAR (16),
    @AttachmentId    BIGINT,
    @UserId          BIGINT  = NULL,
    @RequesterType   TINYINT = NULL,
    @IncludeInternal BIT     = 0
AS
BEGIN
    SET NOCOUNT ON;

    SELECT a.[Id], a.[MessageId], a.[FileKey], a.[FileName], a.[ContentType], a.[SizeBytes]
    FROM [support].[TicketAttachments] a
    JOIN [support].[Tickets] t ON t.[Id] = a.[TicketId]
    JOIN [support].[TicketMessages] m ON m.[Id] = a.[MessageId]
    WHERE a.[Id] = @AttachmentId
      AND t.[TicketNumber] = @TicketNumber
      AND (@UserId IS NULL OR t.[UserId] = @UserId)
      AND (@RequesterType IS NULL OR t.[RequesterType] = @RequesterType)
      AND (@IncludeInternal = 1 OR m.[IsInternal] = 0);
END
GO

PRINT N'--- Seed data ---';
GO

-- Seed/identity.Permissions_Reviews.sql
-- Seed (Phase 6): the reviews.manage admin permission (moderate reviews and product questions), granted to Admin (3)
-- and SuperAdmin (4). Insert-only: safe to re-run. Admins must sign in again to get it in their token.
MERGE [identity].[Permissions] AS t
USING (VALUES ('reviews.manage', N'Moderate product reviews and questions')) AS s ([Code], [Description])
ON t.[Code] = s.[Code]
WHEN NOT MATCHED THEN INSERT ([Code], [Description]) VALUES (s.[Code], s.[Description]);
GO

INSERT INTO [identity].[RolePermissions] ([RoleId], [PermissionId])
SELECT r.[RoleId], p.[Id]
FROM [identity].[Permissions] p
CROSS JOIN (VALUES (3), (4)) AS r ([RoleId])
WHERE p.[Code] = 'reviews.manage'
  AND NOT EXISTS (SELECT 1 FROM [identity].[RolePermissions] rp WHERE rp.[RoleId] = r.[RoleId] AND rp.[PermissionId] = p.[Id]);
GO

-- Seed/notifications.Templates_Core.sql
-- Seed (Phase 6): notification templates for the order, delivery, return, refund, seller account and product events
-- built in Phases 2-5. One row per (Code, Channel): 1 = SMS, 2 = Email, 3 = In-app. Audience: 1 = Buyer, 2 = Seller.
-- Insert-only: a template an admin has already edited is never overwritten when the script runs again.
-- SMS text must match the DLT-registered template before go-live; fill DltTemplateId from the admin screen.
-- {{name}} is the recipient's first name (or "there"); {{link}} is the page on the website.
MERGE [notifications].[NotificationTemplates] AS t
USING (VALUES
    -- ---------------------------------------------------------------- Orders (buyer)
    ('order.placed', 1, 1, 'orders', 1, N'Order placed (SMS)', NULL,
        N'VIENTO: Your order {{orderNumber}} ({{itemsText}}) is placed. {{paymentText}} Track it in My Orders.'),
    ('order.placed', 2, 1, 'orders', 1, N'Order placed (email)', N'Order {{orderNumber}} placed',
        N'Hello {{name}},

Thank you for shopping with VIENTO. Your order {{orderNumber}} has been placed.

{{itemsList}}

Total: {{total}}. {{paymentText}}
Delivering to: {{shipTo}}'),
    ('order.placed', 3, 1, 'orders', 1, N'Order placed (in-app)', N'Order {{orderNumber}} placed',
        N'{{itemsText}}, {{total}}. {{paymentText}}'),

    ('order.cancelled', 1, 1, 'orders', 1, N'Order cancelled (SMS)', NULL,
        N'VIENTO: {{itemsText}} in your order {{orderNumber}} {{verb}} been cancelled {{cancelledBy}}. {{refundText}}'),
    ('order.cancelled', 2, 1, 'orders', 1, N'Order cancelled (email)', N'Order {{orderNumber}} cancelled',
        N'Hello {{name}},

{{itemsText}} in your order {{orderNumber}} {{verb}} been cancelled {{cancelledBy}}. {{refundText}}'),
    ('order.cancelled', 3, 1, 'orders', 1, N'Order cancelled (in-app)', N'Order {{orderNumber}} cancelled',
        N'{{itemsText}} {{verb}} been cancelled {{cancelledBy}}. {{refundText}}'),

    ('order.shipped', 1, 1, 'orders', 0, N'Order shipped (SMS)', NULL,
        N'VIENTO: Your order {{subOrderNumber}} has been shipped with {{courier}}, AWB {{awb}}. {{trackText}}'),
    ('order.shipped', 2, 1, 'orders', 0, N'Order shipped (email)', N'Order {{subOrderNumber}} shipped',
        N'Hello {{name}},

Your order {{subOrderNumber}} has been shipped with {{courier}}, AWB {{awb}}. {{trackText}}'),
    ('order.shipped', 3, 1, 'orders', 0, N'Order shipped (in-app)', N'Order {{subOrderNumber}} shipped',
        N'On its way with {{courier}} (AWB {{awb}}).'),

    ('order.out_for_delivery', 1, 1, 'orders', 0, N'Out for delivery (SMS)', NULL,
        N'VIENTO: Your order {{subOrderNumber}} is out for delivery today. {{codText}}'),
    ('order.out_for_delivery', 2, 1, 'orders', 0, N'Out for delivery (email)', N'Order {{subOrderNumber}} out for delivery',
        N'Hello {{name}},

Your order {{subOrderNumber}} is out for delivery today. {{codText}}'),
    ('order.out_for_delivery', 3, 1, 'orders', 0, N'Out for delivery (in-app)', N'Out for delivery today',
        N'Order {{subOrderNumber}} arrives today. {{codText}}'),

    ('order.delivered', 1, 1, 'orders', 0, N'Delivered (SMS)', NULL,
        N'VIENTO: Your order {{subOrderNumber}} has been delivered. Thank you for shopping with VIENTO. {{returnText}}'),
    ('order.delivered', 2, 1, 'orders', 0, N'Delivered (email)', N'Order {{subOrderNumber}} delivered',
        N'Hello {{name}},

Your order {{subOrderNumber}} has been delivered. Thank you for shopping with VIENTO. {{returnText}}

Loved it? Rate and review your purchase from My Orders to help other shoppers.'),
    ('order.delivered', 3, 1, 'orders', 0, N'Delivered (in-app)', N'Order {{subOrderNumber}} delivered',
        N'Enjoy your purchase! Rate and review it from My Orders.'),

    ('order.delivery_failed', 1, 1, 'orders', 0, N'Delivery attempt failed (SMS)', NULL,
        N'VIENTO: The courier could not deliver your order {{subOrderNumber}} today. They will try again; please keep your phone reachable.'),
    ('order.delivery_failed', 2, 1, 'orders', 0, N'Delivery attempt failed (email)', N'Delivery attempt for {{subOrderNumber}}',
        N'Hello {{name}},

The courier could not deliver your order {{subOrderNumber}} today. They will try again; please keep your phone reachable.'),
    ('order.delivery_failed', 3, 1, 'orders', 0, N'Delivery attempt failed (in-app)', N'Delivery attempt failed',
        N'The courier could not deliver {{subOrderNumber}} today and will try again.'),

    ('order.rto', 1, 1, 'orders', 1, N'Not delivered, returned to seller (SMS)', NULL,
        N'VIENTO: We could not deliver your order {{subOrderNumber}}, so it is going back to the seller. {{refundText}}'),
    ('order.rto', 2, 1, 'orders', 1, N'Not delivered, returned to seller (email)', N'Order {{subOrderNumber}} could not be delivered',
        N'Hello {{name}},

We could not deliver your order {{subOrderNumber}}, so it is going back to the seller. {{refundText}}'),
    ('order.rto', 3, 1, 'orders', 1, N'Not delivered, returned to seller (in-app)', N'Order {{subOrderNumber}} not delivered',
        N'It is going back to the seller. {{refundText}}'),

    -- ---------------------------------------------------------------- Returns, exchanges and refunds (buyer)
    ('return.requested', 1, 1, 'returns', 0, N'Return requested (SMS)', NULL,
        N'VIENTO: We have received your {{requestType}} request {{returnNumber}}. The seller will review it within 48 hours.'),
    ('return.requested', 2, 1, 'returns', 0, N'Return requested (email)', N'Return {{returnNumber}} requested',
        N'Hello {{name}},

We have received your {{requestType}} request {{returnNumber}} for order {{orderNumber}}. The seller will review it within 48 hours.'),
    ('return.requested', 3, 1, 'returns', 0, N'Return requested (in-app)', N'Return {{returnNumber}} requested',
        N'The seller will review your {{requestType}} request within 48 hours.'),

    ('return.approved', 1, 1, 'returns', 0, N'Return approved (SMS)', NULL,
        N'VIENTO: Your {{requestType}} request {{returnNumber}} has been approved. {{pickupText}}'),
    ('return.approved', 2, 1, 'returns', 0, N'Return approved (email)', N'Return {{returnNumber}} approved',
        N'Hello {{name}},

Your {{requestType}} request {{returnNumber}} has been approved. {{pickupText}}'),
    ('return.approved', 3, 1, 'returns', 0, N'Return approved (in-app)', N'Return {{returnNumber}} approved',
        N'{{pickupText}}'),

    ('return.rejected', 1, 1, 'returns', 0, N'Return not approved (SMS)', NULL,
        N'VIENTO: Your return request {{returnNumber}} was not approved: {{reason}}. Contact VIENTO support if you need help.'),
    ('return.rejected', 2, 1, 'returns', 0, N'Return not approved (email)', N'Return {{returnNumber}} not approved',
        N'Hello {{name}},

Your return request {{returnNumber}} was not approved: {{reason}}.

If you need help, raise a ticket from the Help centre and our team will look into it.'),
    ('return.rejected', 3, 1, 'returns', 0, N'Return not approved (in-app)', N'Return {{returnNumber}} not approved',
        N'Reason: {{reason}}.'),

    ('return.picked_up', 1, 1, 'returns', 0, N'Return picked up (SMS)', NULL,
        N'VIENTO: The items of your return {{returnNumber}} have been picked up. We will update you once the seller receives them.'),
    ('return.picked_up', 2, 1, 'returns', 0, N'Return picked up (email)', N'Return {{returnNumber}} picked up',
        N'Hello {{name}},

The items of your return {{returnNumber}} have been picked up. We will update you once the seller receives them.'),
    ('return.picked_up', 3, 1, 'returns', 0, N'Return picked up (in-app)', N'Return {{returnNumber}} picked up',
        N'We will update you once the seller receives the items.'),

    ('return.update', 1, 1, 'returns', 0, N'Return update (SMS)', NULL,
        N'VIENTO: Update on your return {{returnNumber}}: {{update}}'),
    ('return.update', 3, 1, 'returns', 0, N'Return update (in-app)', N'Return {{returnNumber}} update',
        N'{{update}}'),

    ('return.refund_started', 1, 1, 'returns', 1, N'Return received, refund started (SMS)', NULL,
        N'VIENTO: The seller has received your return {{returnNumber}}. A refund of {{amount}} has been started {{refundHow}}.'),
    ('return.refund_started', 2, 1, 'returns', 1, N'Return received, refund started (email)', N'Return {{returnNumber}}: refund started',
        N'Hello {{name}},

The seller has received your return {{returnNumber}}. A refund of {{amount}} has been started {{refundHow}}.'),
    ('return.refund_started', 3, 1, 'returns', 1, N'Return received, refund started (in-app)', N'Refund of {{amount}} started',
        N'Return {{returnNumber}} received; the refund is on its way {{refundHow}}.'),

    ('exchange.received', 1, 1, 'returns', 0, N'Exchange items received (SMS)', NULL,
        N'VIENTO: The seller has received the items of your exchange {{returnNumber}}. Your replacement will be shipped soon.'),
    ('exchange.received', 3, 1, 'returns', 0, N'Exchange items received (in-app)', N'Exchange {{returnNumber}} received',
        N'Your replacement will be shipped soon.'),

    ('exchange.replacement_shipped', 1, 1, 'returns', 0, N'Replacement shipped (SMS)', NULL,
        N'VIENTO: Your replacement for {{returnNumber}} has been shipped with {{courier}}, AWB {{awb}}. {{trackText}}'),
    ('exchange.replacement_shipped', 2, 1, 'returns', 0, N'Replacement shipped (email)', N'Replacement for {{returnNumber}} shipped',
        N'Hello {{name}},

Your replacement for {{returnNumber}} has been shipped with {{courier}}, AWB {{awb}}. {{trackText}}'),
    ('exchange.replacement_shipped', 3, 1, 'returns', 0, N'Replacement shipped (in-app)', N'Replacement shipped',
        N'Your replacement for {{returnNumber}} is on its way with {{courier}} (AWB {{awb}}).'),

    ('exchange.completed', 1, 1, 'returns', 0, N'Exchange completed (SMS)', NULL,
        N'VIENTO: Your replacement for {{returnNumber}} has been delivered. Thank you for shopping with VIENTO.'),
    ('exchange.completed', 3, 1, 'returns', 0, N'Exchange completed (in-app)', N'Exchange {{returnNumber}} completed',
        N'Your replacement has been delivered.'),

    ('refund.processed', 1, 1, 'returns', 1, N'Refund processed (SMS)', NULL,
        N'VIENTO: Your refund {{refundNumber}} of {{amount}}{{forOrder}} has been processed. {{whereText}}'),
    ('refund.processed', 2, 1, 'returns', 1, N'Refund processed (email)', N'Refund {{refundNumber}} processed',
        N'Hello {{name}},

Your refund {{refundNumber}} of {{amount}}{{forOrder}} has been processed. {{whereText}}'),
    ('refund.processed', 3, 1, 'returns', 1, N'Refund processed (in-app)', N'Refund of {{amount}} processed',
        N'Refund {{refundNumber}}{{forOrder}}. {{whereText}}'),

    -- ---------------------------------------------------------------- Orders and returns (seller)
    ('seller.order.new', 1, 2, 'orders', 1, N'New order for seller (SMS)', NULL,
        N'VIENTO Seller: New order {{subOrderNumber}} - {{itemsText}}, {{total}} {{codText}}. Please accept it in your seller panel.'),
    ('seller.order.new', 2, 2, 'orders', 1, N'New order for seller (email)', N'New order {{subOrderNumber}}',
        N'You have a new order for {{storeName}}.

{{itemsList}}

Order value: {{total}} {{codText}}.

Please accept and pack it from your seller panel.'),
    ('seller.order.new', 3, 2, 'orders', 1, N'New order for seller (in-app)', N'New order {{subOrderNumber}}',
        N'{{itemsText}}, {{total}} {{codText}}. Accept it to start packing.'),

    ('seller.order.cancelled', 1, 2, 'orders', 1, N'Order lines cancelled, seller (SMS)', NULL,
        N'VIENTO Seller: {{subOrderNumber}} - cancelled ({{items}}). Do not ship these items.'),
    ('seller.order.cancelled', 2, 2, 'orders', 1, N'Order lines cancelled, seller (email)', N'Order {{subOrderNumber}} cancelled',
        N'These items of order {{subOrderNumber}} were cancelled and must not be shipped: {{items}}.'),
    ('seller.order.cancelled', 3, 2, 'orders', 1, N'Order lines cancelled, seller (in-app)', N'Order {{subOrderNumber}} cancelled',
        N'Do not ship: {{items}}.'),

    ('seller.return.requested', 1, 2, 'returns', 1, N'Return request, seller (SMS)', NULL,
        N'VIENTO Seller: {{requestType}} request {{returnNumber}} for {{subOrderNumber}}. Please approve or reject it in your seller panel.'),
    ('seller.return.requested', 2, 2, 'returns', 1, N'Return request, seller (email)', N'Return request {{returnNumber}}',
        N'The buyer has asked to {{requestType}} items of order {{subOrderNumber}} (reason: {{reason}}). Please review it in your seller panel.'),
    ('seller.return.requested', 3, 2, 'returns', 1, N'Return request, seller (in-app)', N'Return request {{returnNumber}}',
        N'Order {{subOrderNumber}}, reason: {{reason}}. Approve or reject it.'),

    -- ---------------------------------------------------------------- Seller account and products
    ('seller.account.submitted', 1, 2, 'account', 1, N'Seller application received (SMS)', NULL,
        N'VIENTO: We received the seller application for {{storeName}}. Our team usually reviews it within 2 working days.'),
    ('seller.account.submitted', 2, 2, 'account', 1, N'Seller application received (email)', N'We received your seller application',
        N'Hello {{name}},

We received the seller application for {{storeName}}. Our team usually reviews it within 2 working days.

Seller ID: {{sellerCode}}'),
    ('seller.account.submitted', 3, 2, 'account', 1, N'Seller application received (in-app)', N'Application received',
        N'We usually review applications within 2 working days.'),

    ('seller.account.under_review', 1, 2, 'account', 1, N'Seller application under review (SMS)', NULL,
        N'VIENTO: Your seller application for {{storeName}} is now being reviewed.'),
    ('seller.account.under_review', 2, 2, 'account', 1, N'Seller application under review (email)', N'Your seller application is under review',
        N'Hello {{name}},

Your seller application for {{storeName}} is now being reviewed.

Seller ID: {{sellerCode}}'),
    ('seller.account.under_review', 3, 2, 'account', 1, N'Seller application under review (in-app)', N'Application under review',
        N'Our team is reviewing your application for {{storeName}}.'),

    ('seller.account.action_required', 1, 2, 'account', 1, N'Seller application needs changes (SMS)', NULL,
        N'VIENTO: Your seller application for {{storeName}} needs changes: {{reason}}. Please sign in to update it.'),
    ('seller.account.action_required', 2, 2, 'account', 1, N'Seller application needs changes (email)', N'Action needed on your seller application',
        N'Hello {{name}},

Your seller application for {{storeName}} needs changes: {{reason}}. Please sign in to update it.

Seller ID: {{sellerCode}}'),
    ('seller.account.action_required', 3, 2, 'account', 1, N'Seller application needs changes (in-app)', N'Action needed on your application',
        N'{{reason}}.'),

    ('seller.account.approved', 1, 2, 'account', 1, N'Seller approved (SMS)', NULL,
        N'VIENTO: Congratulations! {{storeName}} is approved. You can now start listing products on VIENTO.'),
    ('seller.account.approved', 2, 2, 'account', 1, N'Seller approved (email)', N'Your seller account is approved',
        N'Hello {{name}},

Congratulations! {{storeName}} is approved. You can now start listing products on VIENTO.

Seller ID: {{sellerCode}}'),
    ('seller.account.approved', 3, 2, 'account', 1, N'Seller approved (in-app)', N'Your store is approved',
        N'You can now start listing products on VIENTO.'),

    ('seller.account.reinstated', 1, 2, 'account', 1, N'Seller reinstated (SMS)', NULL,
        N'VIENTO: {{storeName}} has been reinstated. You can sell on VIENTO again.'),
    ('seller.account.reinstated', 2, 2, 'account', 1, N'Seller reinstated (email)', N'Your seller account is active again',
        N'Hello {{name}},

{{storeName}} has been reinstated. You can sell on VIENTO again.

Seller ID: {{sellerCode}}'),
    ('seller.account.reinstated', 3, 2, 'account', 1, N'Seller reinstated (in-app)', N'Your store is active again',
        N'You can sell on VIENTO again.'),

    ('seller.account.rejected', 1, 2, 'account', 1, N'Seller rejected (SMS)', NULL,
        N'VIENTO: We could not approve the seller application for {{storeName}}. Reason: {{reason}}.'),
    ('seller.account.rejected', 2, 2, 'account', 1, N'Seller rejected (email)', N'Update on your seller application',
        N'Hello {{name}},

We could not approve the seller application for {{storeName}}. Reason: {{reason}}.

Seller ID: {{sellerCode}}'),
    ('seller.account.rejected', 3, 2, 'account', 1, N'Seller rejected (in-app)', N'Application not approved',
        N'Reason: {{reason}}.'),

    ('seller.account.suspended', 1, 2, 'account', 1, N'Seller suspended (SMS)', NULL,
        N'VIENTO: {{storeName}} has been suspended. Reason: {{reason}}. Contact seller support for help.'),
    ('seller.account.suspended', 2, 2, 'account', 1, N'Seller suspended (email)', N'Your seller account is suspended',
        N'Hello {{name}},

{{storeName}} has been suspended. Reason: {{reason}}. Contact seller support for help.

Seller ID: {{sellerCode}}'),
    ('seller.account.suspended', 3, 2, 'account', 1, N'Seller suspended (in-app)', N'Your store is suspended',
        N'Reason: {{reason}}. Raise a ticket from Help if you need support.'),

    ('seller.product.approved', 1, 2, 'account', 0, N'Product approved (SMS)', NULL,
        N'VIENTO: Your product "{{productName}}" ({{productCode}}) {{statusText}}.'),
    ('seller.product.approved', 3, 2, 'account', 0, N'Product approved (in-app)', N'Product {{productCode}} is live',
        N'"{{productName}}" {{statusText}}.'),

    ('seller.product.rejected', 1, 2, 'account', 0, N'Product not approved (SMS)', NULL,
        N'VIENTO: Your product "{{productName}}" ({{productCode}}) was not approved. Reason: {{reason}}. Edit it and send it again.'),
    ('seller.product.rejected', 3, 2, 'account', 0, N'Product not approved (in-app)', N'Product {{productCode}} not approved',
        N'Reason: {{reason}}. Edit it and send it again.'),

    ('seller.product.disabled', 1, 2, 'account', 0, N'Product taken off (SMS)', NULL,
        N'VIENTO: Your product "{{productName}}" ({{productCode}}) was taken off VIENTO. Reason: {{reason}}.'),
    ('seller.product.disabled', 3, 2, 'account', 0, N'Product taken off (in-app)', N'Product {{productCode}} taken off',
        N'Reason: {{reason}}.')
) AS s ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body])
ON t.[Code] = s.[Code] AND t.[Channel] = s.[Channel]
WHEN NOT MATCHED THEN
    INSERT ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body])
    VALUES (s.[Code], s.[Channel], s.[Audience], s.[Category], s.[IsTransactional], s.[Name], s.[Subject], s.[Body]);
GO

-- Seed/notifications.Templates_Reviews.sql
-- Seed (Phase 6): notification templates for reviews and product questions. Insert-only, so texts edited by admins
-- are kept when the script runs again. Channel: 1 SMS, 2 Email, 3 In-app. Audience: 1 Buyer, 2 Seller.
-- Placeholders: {{name}}, {{link}} (always), {{productName}}, {{rating}}, {{reason}}, {{question}}, {{answer}}.
MERGE [notifications].[NotificationTemplates] AS t
USING (VALUES
    ('review.published', 2, 1, 'reviews', 0, N'Review published (email)', N'Your review of {{productName}} is live',
     N'Hello {{name}},

Thank you for reviewing {{productName}}. Your {{rating}}-star review is now published and helps other shoppers decide.

See it here: {{link}}', NULL),
    ('review.published', 3, 1, 'reviews', 0, N'Review published (in-app)', N'Your review is live',
     N'Your {{rating}}-star review of {{productName}} has been published. Thank you!', NULL),

    ('review.rejected', 2, 1, 'reviews', 0, N'Review not published (email)', N'We could not publish your review of {{productName}}',
     N'Hello {{name}},

We could not publish your review of {{productName}}.
Reason: {{reason}}

You can edit the review and submit it again from My Reviews: {{link}}', NULL),
    ('review.rejected', 3, 1, 'reviews', 0, N'Review not published (in-app)', N'Review not published',
     N'Your review of {{productName}} was not published: {{reason}} Edit it and submit again.', NULL),

    ('question.answered', 1, 1, 'reviews', 0, N'Question answered (SMS)', NULL,
     N'VIENTO: Your question about {{productName}} has been answered. See the answer: {{link}}', NULL),
    ('question.answered', 2, 1, 'reviews', 0, N'Question answered (email)', N'Your question about {{productName}} has an answer',
     N'Hello {{name}},

You asked: "{{question}}"
Answer: {{answer}}

See all questions and answers: {{link}}', NULL),
    ('question.answered', 3, 1, 'reviews', 0, N'Question answered (in-app)', N'Your question was answered',
     N'{{productName}}: "{{answer}}"', NULL),

    ('seller.question.new', 1, 2, 'reviews', 0, N'New product question (seller SMS)', NULL,
     N'VIENTO Seller: A customer asked a question about {{productName}}. Please answer it in your seller panel.', NULL),
    ('seller.question.new', 2, 2, 'reviews', 0, N'New product question (seller email)', N'New question about {{productName}}',
     N'Hello {{name}},

A customer asked about {{productName}}:
"{{question}}"

Answers help customers buy with confidence. Reply from your seller panel: {{link}}', NULL),
    ('seller.question.new', 3, 2, 'reviews', 0, N'New product question (seller in-app)', N'New customer question',
     N'{{productName}}: "{{question}}"', NULL),

    ('seller.review.new', 2, 2, 'reviews', 0, N'New review (seller email)', N'New {{rating}}-star review for {{productName}}',
     N'Hello {{name}},

A customer gave {{productName}} {{rating}} stars. Read the review in your seller panel: {{link}}', NULL),
    ('seller.review.new', 3, 2, 'reviews', 0, N'New review (seller in-app)', N'New {{rating}}-star review',
     N'A customer reviewed {{productName}} ({{rating}} stars).', NULL)
) AS s ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
ON t.[Code] = s.[Code] AND t.[Channel] = s.[Channel]
WHEN NOT MATCHED THEN
    INSERT ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
    VALUES (s.[Code], s.[Channel], s.[Audience], s.[Category], s.[IsTransactional], s.[Name], s.[Subject], s.[Body], s.[DltTemplateId]);
GO

-- Seed/notifications.Templates_Support.sql
-- Seed (Phase 6): notification templates for support tickets. Insert-only: rows an admin has already edited are kept.
-- Channel: 1 = SMS, 2 = Email, 3 = In-app. Audience 1 = Buyer is also used for sellers' tickets (the requester).
-- Placeholders: {{name}}, {{link}}, {{ticketNumber}}, {{subject}}, {{message}} (the start of the support reply).
-- DltTemplateId is NULL until the SMS texts are registered on the DLT portal; the SMS text must then match exactly.
MERGE [notifications].[NotificationTemplates] AS t
USING (VALUES
    ('ticket.created', 1, 1, 'support', 1, N'Ticket raised (SMS)', NULL,
     N'VIENTO: We have received your support request {{ticketNumber}}. Our team will reply within 24 hours.', NULL),
    ('ticket.created', 2, 1, 'support', 1, N'Ticket raised (email)', N'We received your request {{ticketNumber}}',
     N'Hello {{name}},

Thank you for contacting VIENTO Support. Your request {{ticketNumber}} ("{{subject}}") has been received and our team will reply within 24 hours.

You can follow the conversation and add details here: {{link}}', NULL),
    ('ticket.created', 3, 1, 'support', 1, N'Ticket raised (in-app)', N'Request {{ticketNumber}} received',
     N'We have received your request "{{subject}}". Our team will reply within 24 hours.', NULL),

    ('ticket.replied', 1, 1, 'support', 0, N'Support replied (SMS)', NULL,
     N'VIENTO: Our support team has replied to your request {{ticketNumber}}. Open My tickets to read the reply.', NULL),
    ('ticket.replied', 2, 1, 'support', 0, N'Support replied (email)', N'Reply to your request {{ticketNumber}}',
     N'Hello {{name}},

Our support team has replied to your request {{ticketNumber}} ("{{subject}}"):

{{message}}

Read the full reply and respond here: {{link}}', NULL),
    ('ticket.replied', 3, 1, 'support', 0, N'Support replied (in-app)', N'New reply on {{ticketNumber}}',
     N'{{message}}', NULL),

    ('ticket.resolved', 1, 1, 'support', 0, N'Ticket resolved (SMS)', NULL,
     N'VIENTO: Your support request {{ticketNumber}} is resolved. Reply in My tickets if you still need help.', NULL),
    ('ticket.resolved', 2, 1, 'support', 0, N'Ticket resolved (email)', N'Your request {{ticketNumber}} is resolved',
     N'Hello {{name}},

We have marked your request {{ticketNumber}} ("{{subject}}") as resolved.

{{message}}

If you still need help, just reply here within 7 days and the ticket will open again: {{link}}', NULL),
    ('ticket.resolved', 3, 1, 'support', 0, N'Ticket resolved (in-app)', N'{{ticketNumber}} resolved',
     N'Your request "{{subject}}" is resolved. Reply if you still need help.', NULL)
) AS s ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
ON t.[Code] = s.[Code] AND t.[Channel] = s.[Channel]
WHEN NOT MATCHED THEN
    INSERT ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
    VALUES (s.[Code], s.[Channel], s.[Audience], s.[Category], s.[IsTransactional], s.[Name], s.[Subject], s.[Body], s.[DltTemplateId]);
GO

-- Seed/content.PlatformSettings.sql
-- Seed (Phase 6): platform settings the storefront used to hard-code. Safe to re-run: a missing key is added with its
-- default value; existing keys keep the value an admin saved (only the label, description, type and group are refreshed).
MERGE [content].[PlatformSettings] AS t
USING (VALUES
    -- Key                     Value                                                                                                   Type         Group      Label                          Description                                                                                         Public Sort
    ('store.announcements',   N'Free shipping on orders above ₹2,000
Cash on delivery available
7-day easy returns
Now open for sellers: list your products on VIENTo
Shop 10+ categories from trusted sellers',                                                                                          'multiline', 'store',   N'Announcement bar',           N'Messages scrolling in the bar at the top of every page. One message per line; leave empty to hide the bar.', 1, 10),
    ('store.demoNotice',      N'Test environment: payments are simulated',                                                           'text',      'store',   N'Test-environment notice',    N'Shown first in the announcement bar with a "Client demo" label. Leave empty in production.',       1, 20),
    ('store.footerAbout',     N'A growing marketplace for home, kitchen, fashion, tools and more, from VIENTo and trusted sellers across India.', 'text', 'store', N'Footer description', N'Short text under the logo in the site footer.',                                                       1, 30),
    ('store.footerNote',      N'Client demonstration website. No real transactions are processed.',                                  'text',      'store',   N'Footer note',                N'Text after the copyright line at the bottom of every page.',                                       1, 40),
    ('support.email',         N'support@vientodemo.com',                                                                             'email',     'support', N'Support email',              N'Shown on the contact page, the home page and the footer.',                                         1, 10),
    ('support.phone',         N'+91 90000 00000 (demo)',                                                                             'phone',     'support', N'Support phone',              N'Shown on the contact page, the home page and the footer.',                                         1, 20),
    ('support.hours',         N'Mon–Sat, 10 AM – 7 PM IST',                                                                          'text',      'support', N'Support hours',              N'When the support team answers calls and messages.',                                                 1, 30),
    ('company.address',       N'VIENTo Packaging Solutions, Industrial Area Phase II, India',                                        'text',      'company', N'Company address',            N'Registered or office address shown in the footer and on the contact page.',                        1, 10),
    ('company.legalName',     N'VIENTo',                                                                                             'text',      'company', N'Company name',               N'Name used in the copyright line.',                                                                  1, 20),
    ('whatsapp.chatEnabled',  N'false',                                                                                              'bool',      'whatsapp', N'WhatsApp "Chat with us" button', N'Shows a WhatsApp chat button on product and contact pages (needs the number below).',          1, 10),
    ('whatsapp.number',       N'',                                                                                                   'phone',     'whatsapp', N'WhatsApp number',           N'Number with country code, digits only, e.g. 919000000000.',                                         1, 20),
    ('social.instagram',      N'',                                                                                                   'url',       'social',  N'Instagram',                  N'Full https:// link. Leave empty to hide the icon.',                                                1, 10),
    ('social.facebook',       N'',                                                                                                   'url',       'social',  N'Facebook',                   N'Full https:// link. Leave empty to hide the icon.',                                                1, 20),
    ('social.youtube',        N'',                                                                                                   'url',       'social',  N'YouTube',                    N'Full https:// link. Leave empty to hide the icon.',                                                1, 30),
    ('social.x',              N'',                                                                                                   'url',       'social',  N'X (Twitter)',                N'Full https:// link. Leave empty to hide the icon.',                                                1, 40),
    ('social.linkedin',       N'',                                                                                                   'url',       'social',  N'LinkedIn',                   N'Full https:// link. Leave empty to hide the icon.',                                                1, 50),
    ('ops.alertEmail',        N'ops@vientodemo.com',                                                                                 'email',     'operations', N'Operations alert email',  N'Internal address for operational alerts. Not shown on the storefront.',                            0, 10)
) AS s ([Key], [Value], [ValueType], [GroupName], [Label], [Description], [IsPublic], [SortOrder])
ON t.[Key] = s.[Key]
WHEN MATCHED THEN UPDATE SET
    [ValueType] = s.[ValueType], [GroupName] = s.[GroupName], [Label] = s.[Label], [Description] = s.[Description],
    [IsPublic] = s.[IsPublic], [SortOrder] = s.[SortOrder]
WHEN NOT MATCHED THEN INSERT ([Key], [Value], [ValueType], [GroupName], [Label], [Description], [IsPublic], [SortOrder])
    VALUES (s.[Key], s.[Value], s.[ValueType], s.[GroupName], s.[Label], s.[Description], s.[IsPublic], s.[SortOrder]);
GO

-- Seed/content.CmsPages.sql
-- Seed (Phase 6): the static pages that were hard-coded in the storefront (About, Shipping, Returns, Privacy, Terms)
-- plus a new FAQ page. Body is Markdown. Safe to re-run: a page is added only when its slug does not exist yet, so the
-- admin's edits are kept. These are system pages (linked from the footer): they cannot be deleted.
-- The text is sample wording prepared for the demo; the business must supply and approve the final legal text.
DECLARE @Pages TABLE ([Slug] VARCHAR (80), [Title] NVARCHAR (150), [MetaDescription] NVARCHAR (300), [PageGroup] VARCHAR (20),
                      [SortOrder] INT, [Body] NVARCHAR (MAX));

INSERT INTO @Pages VALUES
('about', N'About Us', N'VIENTo: packaging tools, handcrafted décor and a growing marketplace of trusted Indian sellers.', 'info', 10,
N'> Sample company text prepared for the demo. Final wording will be supplied by VIENTo.

## Packaging tools and handcrafted décor, made to last.

VIENTo started with one goal: give small businesses packaging equipment that is simple, reliable and fairly priced. Today our poly sealers, impulse sealers and band sealers are used by sweet shops, bakeries, spice packers and wholesalers across India.

We have since added a Home Décor & Gifts range of hand-beaded pieces for homes, festivals and corporate gifting, chosen with the same care for quality.

![VIENTo orange poly sealing machine](/images/products/sealer-orange-studio.jpeg)

## What we stand for

### Built for daily use
Our sealers are made for shop counters and packing lines that run all day, with genuine spare parts always in stock.

### Handcrafted décor
Our Home Décor & Gifts range brings hand-beaded cushions, placemats and runners made by skilled artisans.

### 1-year guarantee
Every VIENTo machine is backed by a one-year manufacturer guarantee and responsive after-sales support.

### Pan-India delivery
We ship across India, with free delivery on orders above ₹2,000 and tracking on every order.

[Shop products](/products) · [Contact us](/contact)'),

('shipping', N'Shipping Policy', N'Dispatch times, delivery timelines and shipping charges on VIENTo.', 'policy', 10,
N'> Sample policy text prepared for the demo. Final wording will be supplied by VIENTo.

## Dispatch time
Orders placed before 4 PM on a business day are packed and dispatched within 24 hours. Orders placed on Sundays and public holidays are dispatched the next business day.

## Delivery timelines
Metro cities usually receive orders in 2–4 business days and other locations in 4–7 business days. A tracking number is shared once the order is handed to the courier.

## Shipping charges
Shipping is free for orders of ₹2,000 and above. A flat charge of ₹99 applies to smaller orders.

## Damaged in transit
If the outer carton is visibly damaged, please record an unboxing video and contact support within 48 hours so we can arrange a replacement.'),

('returns', N'Returns & Warranty', N'Return window, warranty cover and how to raise a return on VIENTo.', 'policy', 20,
N'> Sample policy text prepared for the demo. Final wording will be supplied by VIENTo.

## 1-year guarantee
VIENTo sealing machines carry a one-year manufacturer guarantee against manufacturing defects from the date of delivery.

## What is covered
Electrical faults, defective timer circuits and body defects are covered. Heating elements and Teflon cloth are consumables and are not covered under warranty.

## Returns
Unused products in original packaging can be returned within 7 days of delivery. Spare parts that have been installed cannot be returned.

## How to raise a request
Open **My Orders**, choose the delivered order and select **Return or exchange**. You can also contact support with your order number, a short description and a photo or video of the issue. Our team responds within one business day.'),

('privacy', N'Privacy Policy', N'What personal information VIENTo collects and how it is used.', 'policy', 30,
N'> Sample policy text prepared for the demo. Final wording will be supplied by VIENTo.

## Information we collect
We collect the name, contact details and shipping address you provide at checkout so that we can deliver your order and keep you updated.

## How we use it
Your details are used only to process orders, provide support and send service updates. We do not sell personal information.

## Payments
Payments are handled by a certified payment gateway. VIENTo does not store card details on its servers.

## Messages
We send order, delivery, return and refund updates by SMS, email and in your account. You can choose which optional updates you receive in your account settings.'),

('terms', N'Terms of Use', N'The terms that apply when you use the VIENTo marketplace.', 'policy', 40,
N'> Sample policy text prepared for the demo. Final wording will be supplied by VIENTo.

## Demo website
This website is a client demonstration. Products, prices, stock levels, orders and testimonials are sample data and do not represent real offers.

## Orders
Orders placed in the test environment are simulated. No goods will be shipped and no payment will be collected.

## Product information
Specifications are provided for illustration and will be confirmed by VIENTo before the production launch.'),

('faq', N'Frequently asked questions', N'Answers to common questions about orders, payment, delivery, returns, refunds and selling on VIENTo.', 'help', 10,
N'## Orders

### How do I place an order?
Add products to your cart, sign in with your mobile number, choose a delivery address and pay online or choose cash on delivery. You will get an SMS with your order number.

### Can I change or cancel my order?
You can cancel items from **My Orders** until the seller packs them. Once an item is shipped it cannot be cancelled, but you can return it after delivery.

### Why was my order split into parts?
Products from different sellers are packed and shipped separately, so one order can arrive in more than one parcel. Each parcel has its own tracking.

## Payment

### Which payment methods are accepted?
UPI, debit and credit cards, net banking and wallets, plus cash on delivery for eligible PIN codes.

### Is cash on delivery available?
Cash on delivery is available on most PIN codes for orders up to ₹50,000. A small cash-handling fee of ₹49 applies and is shown before you place the order.

### My money was deducted but no order was placed. What now?
Payments that do not create an order are refunded automatically to the original payment method, usually within 5–7 working days.

## Delivery

### How long does delivery take?
Metro cities usually receive orders in 2–4 business days and other locations in 4–7 business days.

### How much does delivery cost?
Delivery is free for parcels of ₹2,000 and above. Smaller parcels have a delivery charge of ₹99 per seller.

### How do I track my order?
Open **My Orders** and select the order to see the tracking timeline. We also send an SMS when it ships and when it is out for delivery.

## Returns and refunds

### How do I return a product?
Open the delivered order in **My Orders** and choose **Return or exchange** within the return window shown on the product page (usually 7 days). Add photos if the item is damaged.

### When will I get my refund?
Online payments are refunded to the original payment method within 5–7 working days after the return is received. For cash on delivery orders we transfer the refund to the bank account you provide.

### Can I exchange for a different size or colour?
Yes, where the same product is available in the size or colour you want at the same price. Choose **Exchange** when you raise the request.

## Selling on VIENTo

### How do I become a seller?
Go to [Become a Seller](/sell), verify your mobile number and complete the onboarding steps: business details, GST or enrolment ID, pickup address, bank account and documents. Our team reviews applications within 2 working days.

### When do sellers get paid?
Earnings are settled to your bank account after the return window of each delivered order closes, on a regular settlement cycle shown in your seller dashboard.

## Still need help?
Write to us from the [Contact us](/contact) page and our team will get back to you.');

INSERT INTO [content].[CmsPages] ([Slug], [Title], [MetaDescription], [Body], [PageGroup], [SortOrder], [IsPublished], [IsSystem], [PublishedAt])
SELECT p.[Slug], p.[Title], p.[MetaDescription], p.[Body], p.[PageGroup], p.[SortOrder], 1, 1, SYSUTCDATETIME()
FROM @Pages p
WHERE NOT EXISTS (SELECT 1 FROM [content].[CmsPages] c WHERE c.[Slug] = p.[Slug]);

IF @@ROWCOUNT > 0 PRINT N'Seeded CMS pages';
GO

-- Seed/content.HomePage.sql
-- Seed (Phase 6): the home page as it was hard-coded before Phase 6 (same order, text, links and pictures), now
-- managed by admins at /admin/home. Runs only while the home page has no sections and no home banners yet, so the
-- admin's changes are never overwritten. Pictures under /images/... are files of the storefront site.
IF NOT EXISTS (SELECT 1 FROM [content].[Banners] WHERE [Placement] LIKE 'home.%')
BEGIN
    INSERT INTO [content].[Banners]
        ([Placement], [Name], [Eyebrow], [Title], [AltTitle], [Subtitle], [ImageUrl], [ImageAlt], [LinkUrl], [CtaText],
         [SecondaryLinkUrl], [SecondaryCtaText], [Theme], [AccentColour], [PriceSource], [SortOrder])
    VALUES
        ('home.hero', N'Festive sale', N'FESTIVE SALE', N'UP TO|{maxDiscount}% OFF', N'FESTIVE|OFFERS',
         N'On **Home Decoration**, **Power Tools** and **Home & Kitchen**. Celebrate with handcrafted pieces and tools that last.',
         NULL, NULL, N'/products', N'Shop now', NULL, NULL, 'dark', NULL, NULL, 10),
        ('home.promo', N'Home Decoration promo', N'Home Decoration', N'Handcrafted for every room', NULL,
         N'Hand-beaded cushions, placemats & table runners.',
         N'/images/products/decor-placemat-fern-ivory.jpeg', NULL, N'/collections/home-decor-gifts', N'Shop Décor', NULL, NULL,
         'photo', NULL, 'category:home-decor-gifts', 10),
        ('home.promo', N'Home & Kitchen promo', N'Home & Kitchen', N'Festive dining, golden thali sets', NULL,
         N'Mirror-polished dinnerware with engraved detail.',
         N'/images/banner/thali.webp', NULL, N'/collections/home-kitchen', N'Shop Kitchen', NULL, NULL,
         'cutout', NULL, 'category:home-kitchen', 20),
        ('home.feature', N'Air blower feature', N'New in Power Tools', N'Blow strong.|Clean fast.', NULL,
         N'VIENTo Electric Air Blower 700W. One blower, multiple uses.',
         N'/images/banner/blower.webp', N'VIENTo Electric Air Blower 700W', N'/collections/power-tools', N'Buy now',
         N'/collections/power-tools', N'Shop all Power Tools', 'dark', '#dc2626', 'product:viento-electric-air-blower-700w', 10);
    PRINT N'Seeded the home page banners';
END
GO

IF NOT EXISTS (SELECT 1 FROM [content].[HomeSections] WHERE [Page] = 'home')
BEGIN
    DECLARE @Id INT;

    -- 1 Hero
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Placement], [SourceRule], [SortOrder])
    VALUES ('hero', N'Hero banner', 'home.hero', N'{"showMaxDiscount":true}', 10);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [Title], [ImageUrl], [ImageAlt], [LinkUrl], [SortOrder])
    VALUES (@Id, 'scene', N'Home Decoration', N'/images/banner/cushion.webp', N'Hand-beaded coral cushion cover', N'/collections/home-decor-gifts', 1),
           (@Id, 'scene', N'Home & Kitchen', N'/images/banner/thali.webp', N'Golden bronze thali dinner set', N'/collections/home-kitchen', 2),
           (@Id, 'scene', N'Power Tools', N'/images/banner/blower.webp', N'VIENTo red electric air blower', N'/collections/power-tools', 3);

    -- 2 Category strip
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Title], [SortOrder])
    VALUES ('category_strip', N'Category strip', N'Shop from {categoryCount}+ categories', 20);

    -- 3 Category tiles
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Eyebrow], [Title], [LinkUrl], [LinkText], [SortOrder])
    VALUES ('category_tiles', N'Featured collections', N'Featured collections', N'Find what you need', N'/products', N'View all products', 30);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [Title], [CtaText], [LinkUrl], [ImageUrl], [Variant], [SortOrder])
    VALUES (@Id, 'tile', N'Home Decoration', N'Shop Décor', N'/collections/home-decor-gifts', N'/images/products/decor-cushion-coral.jpeg', 'cover', 1),
           (@Id, 'tile', N'Power Tools', N'Shop Tools', N'/collections/power-tools', N'/images/banner/blower.webp', 'contain', 2),
           (@Id, 'tile', N'Home & Kitchen', N'Shop Kitchen', N'/collections/home-kitchen', N'/images/products/kitchen-thali-serving.jpeg', 'cover', 3),
           (@Id, 'tile', N'Shop All', N'Explore Everything', N'/products', N'/images/products/decor-placemat-serpent.jpeg', 'cover', 4);

    -- 4 Trending products
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Eyebrow], [Title], [LinkUrl], [LinkText], [SourceRule], [SortOrder])
    VALUES ('product_row', N'Trending products', N'See it in action', N'Trending right now', N'/products', N'See all collection',
            N'{"featured":true,"sort":"newest","limit":6}', 40);

    -- 5 Promotional banner pair
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Placement], [SortOrder])
    VALUES ('banner_pair', N'Promotional banners', 'home.promo', 50);

    -- 6 Best sellers by category
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Title], [Subtitle], [SourceRule], [SortOrder])
    VALUES ('product_tabs', N'Best sellers tabs', N'Loved by homes & businesses across India', N'Popular picks from every category on VIENTo.',
            N'{"limit":6}', 60);

    -- 7 Power tools feature banner
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Subtitle], [Placement], [SortOrder])
    VALUES ('feature_banner', N'Air blower feature', N'Ideal for', 'home.feature', 70);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [IconKey], [Title], [Subtitle], [SortOrder])
    VALUES (@Id, 'spec', 'zap', N'700 W', N'Power', 1),
           (@Id, 'spec', 'fan', N'16,000', N'RPM', 2),
           (@Id, 'spec', 'wind', N'2.8 m³', N'Air flow / min', 3),
           (@Id, 'spec', 'feather', N'1.3 kg', N'Lightweight', 4),
           (@Id, 'chip', 'house', N'Home', NULL, 5),
           (@Id, 'chip', 'car', N'Car', NULL, 6),
           (@Id, 'chip', 'wrench', N'Workshop', NULL, 7),
           (@Id, 'chip', 'laptop', N'Electronics', NULL, 8),
           (@Id, 'chip', 'leaf', N'Garden', NULL, 9);

    -- 8 Endless product feed
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Title], [Subtitle], [SourceRule], [SortOrder])
    VALUES ('product_feed', N'Products for you', N'Products for you', N'Everything on VIENTo. Keep scrolling to see more.',
            N'{"sort":"newest","pageSize":24}', 80);

    -- 9 Sell on VIENTo
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Eyebrow], [Title], [Subtitle], [LinkUrl], [LinkText], [SortOrder])
    VALUES ('seller_cta', N'Sell on VIENTo', N'For sellers', N'Sell your products on VIENTo',
            N'Manufacturers, wholesalers, artisans and home businesses: list your products and grow with us. {sellerCount}',
            N'/sell', N'Start selling', 90);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [IconKey], [Title], [Subtitle], [SortOrder])
    VALUES (@Id, 'perk', 'users', N'Reach new customers', N'Get discovered by shoppers across India.', 1),
           (@Id, 'perk', 'badge-percent', N'Low commission', N'Simple, transparent per-order commission.', 2),
           (@Id, 'perk', 'package-check', N'Easy listing', N'Our team helps you list your catalogue.', 3),
           (@Id, 'perk', 'indian-rupee', N'Regular payouts', N'Earnings settled straight to your bank.', 4);

    -- 10 Testimonials (demo samples)
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Eyebrow], [Title], [Subtitle], [SourceRule], [SortOrder])
    VALUES ('testimonials', N'Testimonials', N'What customers say', N'Real stories from our customers',
            N'These testimonials are illustrative samples for the client presentation.', N'{"demo":true}', 100);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [Title], [Subtitle], [Body], [SortOrder])
    VALUES (@Id, 'testimonial', N'Meera K.', N'Home bakery, Pune', N'Our cookie pouches finally look shop-ready. The seal is neat and the machine heats up in seconds.', 1),
           (@Id, 'testimonial', N'Imran S.', N'Dry fruit wholesaler, Hyderabad', N'We pack close to 400 bags a day. The heavy duty sealer handles thick laminated film without any wrinkles.', 2),
           (@Id, 'testimonial', N'Lakshmi R.', N'Spice exporter, Kochi', N'The spare elements in the box and the simple replacement guide meant zero downtime in our first year.', 3);

    -- 11 The VIENTo promise
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Eyebrow], [Title], [Subtitle], [SortOrder])
    VALUES ('promise', N'The VIENTo promise', N'The VIENTo promise', N'Made to last. Priced to make sense.',
            N'The same promise on every product, whichever range you shop.', 110);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [IconKey], [Title], [Subtitle], [SortOrder])
    VALUES (@Id, 'perk', 'gem', N'Premium Quality', N'Every product is quality-checked before it leaves our warehouse.', 1),
           (@Id, 'perk', 'hand-heart', N'Handcrafted by Artisans', N'Our décor and dinnerware are finished by skilled Indian craftspeople.', 2),
           (@Id, 'perk', 'wrench', N'Genuine Spare Parts', N'Elements, Teflon cloth and accessories made for VIENTo machines.', 3),
           (@Id, 'perk', 'headphones', N'Real Human Support', N'Help choosing, setting up and caring for every purchase.', 4);

    -- 12 Customer support
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Eyebrow], [Title], [Subtitle], [LinkUrl], [LinkText], [SortOrder])
    VALUES ('support', N'Customer support', N'We are here to help', N'Customer support',
            N'Questions about a product, a bulk order or tracking a delivery? Reach us whichever way suits you.', N'/contact', N'Contact us', 120);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [IconKey], [Title], [Subtitle], [Body], [SortOrder])
    VALUES (@Id, 'contact', 'mail', N'Email Support', N'We reply within 24 hours.', N'{{support.email}}', 1),
           (@Id, 'contact', 'phone', N'Call Us', N'Speak directly with our team.', N'{{support.phone}}', 2),
           (@Id, 'contact', 'clock', N'Support Hours', N'Monday to Saturday.', N'10:00 AM – 7:00 PM IST', 3);

    -- 13 Trust icons
    INSERT INTO [content].[HomeSections] ([Type], [Name], [SortOrder])
    VALUES ('trust_bar', N'Trust icons', 130);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [IconKey], [Title], [Subtitle], [Colour], [SortOrder])
    VALUES (@Id, 'trust', 'badge-check', N'Verified Sellers', N'Every seller is reviewed', '#db2777', 1),
           (@Id, 'trust', 'truck', N'Free Shipping', N'On orders above ₹2,000', '#9333ea', 2),
           (@Id, 'trust', 'banknote', N'Cash on Delivery', N'Pay when it arrives', '#2563eb', 3),
           (@Id, 'trust', 'rotate-ccw', N'7-Day Returns', N'Easy return & exchange', '#0891b2', 4),
           (@Id, 'trust', 'shield-check', N'1-Year Warranty', N'On all VIENTo machines', '#16a34a', 5),
           (@Id, 'trust', 'lock', N'Secure Checkout', N'UPI, cards & net banking', '#ea580c', 6);

    PRINT N'Seeded the home page sections';
END
GO

PRINT N'Phase 6 deployment complete. Admins must sign in again to receive the reviews.manage permission.';
GO
