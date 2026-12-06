-- Every SMS the notification service tried to send. The mobile is stored masked (+91******3210); UserId links to the
-- user when known. Status: 0 = Sending, 1 = Sent, 2 = Failed, 3 = Skipped (switched off by the user's preferences).
-- DedupKey (outbox message id + ":sms") stops a re-delivered message from sending the SMS twice.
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
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_SmsLogs_DedupKey]
    ON [notifications].[SmsLogs] ([DedupKey] ASC)
    WHERE ([DedupKey] IS NOT NULL);
GO

CREATE NONCLUSTERED INDEX [IX_SmsLogs_CreatedAt]
    ON [notifications].[SmsLogs] ([CreatedAt] DESC);
GO
