-- A user's choice per category ('orders', 'returns', 'reviews', 'support', 'account', 'offers'). No row = everything on.
-- Transactional templates (NotificationTemplates.IsTransactional = 1) ignore these switches. In-app is always on.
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
GO
