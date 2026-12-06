-- In-app notifications (the bell). One row per user per event. DedupKey (the outbox message id + channel) makes a
-- re-delivered outbox message harmless. Link is a site-relative path such as /orders/VN2612010001.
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
GO

CREATE NONCLUSTERED INDEX [IX_Notifications_User]
    ON [notifications].[Notifications] ([UserId] ASC, [Id] DESC)
    INCLUDE ([ReadAt]);
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_Notifications_DedupKey]
    ON [notifications].[Notifications] ([DedupKey] ASC)
    WHERE ([DedupKey] IS NOT NULL);
GO
