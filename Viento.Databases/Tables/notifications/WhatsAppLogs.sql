-- Every WhatsApp notification the notification service tried to send (not OTPs). The mobile is stored masked
-- (+91******3210); UserId links to the user when known. MetaTemplateName is the approved Meta template used (from
-- appsettings WhatsApp:Meta:NotificationTemplates); Body is the readable preview plus the parameters sent.
-- Status: 0 = Sending, 1 = Sent, 2 = Failed, 3 = Skipped (switched off by the user's preferences).
-- DedupKey (outbox message id + ":whatsapp") stops a re-delivered message from sending the WhatsApp twice.
CREATE TABLE [notifications].[WhatsAppLogs]
(
    [Id]               BIGINT          IDENTITY (1, 1) NOT NULL,
    [UserId]           BIGINT          NULL,
    [TemplateCode]     VARCHAR (60)    NOT NULL,
    [MetaTemplateName] VARCHAR (512)   NULL,
    [MobileMasked]     VARCHAR (20)    NOT NULL,
    [Body]             NVARCHAR (1000) NOT NULL,
    [Status]           TINYINT         NOT NULL,
    [Error]            NVARCHAR (500)  NULL,
    [DedupKey]         VARCHAR (100)   NULL,
    [CreatedAt]        DATETIME2 (3)   NOT NULL CONSTRAINT [DF_WhatsAppLogs_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CompletedAt]      DATETIME2 (3)   NULL,
    CONSTRAINT [PK_WhatsAppLogs] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [CK_WhatsAppLogs_Status] CHECK ([Status] IN (0, 1, 2, 3))
);
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_WhatsAppLogs_DedupKey]
    ON [notifications].[WhatsAppLogs] ([DedupKey] ASC)
    WHERE ([DedupKey] IS NOT NULL);
GO

CREATE NONCLUSTERED INDEX [IX_WhatsAppLogs_CreatedAt]
    ON [notifications].[WhatsAppLogs] ([CreatedAt] DESC);
GO
