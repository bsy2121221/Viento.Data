-- Product Q&A: a signed-in customer's question about a product. Published at once; an admin can hide it.
-- Status: 1 = Published, 2 = Hidden. SellerId is the product's seller (who answers it). ProductName / ProductSlug /
-- AskerName are display snapshots. AnswerCount counts published answers.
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
GO

CREATE NONCLUSTERED INDEX [IX_ProductQuestions_Product]
    ON [reviews].[ProductQuestions] ([ProductId] ASC, [CreatedAt] DESC)
    WHERE ([Status] = 1);
GO

CREATE NONCLUSTERED INDEX [IX_ProductQuestions_Seller]
    ON [reviews].[ProductQuestions] ([SellerId] ASC, [AnswerCount] ASC, [CreatedAt] DESC);
GO

CREATE NONCLUSTERED INDEX [IX_ProductQuestions_User]
    ON [reviews].[ProductQuestions] ([UserId] ASC, [CreatedAt] DESC);
GO
