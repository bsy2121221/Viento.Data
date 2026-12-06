-- Answers to product questions, by the product's seller (AuthorType 1, SellerId set) or by VIENTO staff (AuthorType 2,
-- shown as "VIENTO"). Status: 1 = Published, 2 = Hidden (by an admin).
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
GO

CREATE NONCLUSTERED INDEX [IX_ProductAnswers_Question]
    ON [reviews].[ProductAnswers] ([QuestionId] ASC, [CreatedAt] ASC);
GO
