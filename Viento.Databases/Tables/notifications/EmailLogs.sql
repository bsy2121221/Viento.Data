-- Every email the notification service tried to send. The address is stored masked (pr***@gmail.com).
-- Status: 0 = Sending, 1 = Sent, 2 = Failed, 3 = Skipped (switched off by the user's preferences).
-- DedupKey (outbox message id + ":email") stops a re-delivered message from sending the email twice.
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
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_EmailLogs_DedupKey]
    ON [notifications].[EmailLogs] ([DedupKey] ASC)
    WHERE ([DedupKey] IS NOT NULL);
GO

CREATE NONCLUSTERED INDEX [IX_EmailLogs_CreatedAt]
    ON [notifications].[EmailLogs] ([CreatedAt] DESC);
GO
