-- WhatsApp notifications: changes to notification tables created in Phase 6, for an existing database.
-- The table files already contain them. Safe to run more than once.
-- 1) NotificationTemplates.Channel allows 4 = WhatsApp, and WhatsApp (like SMS) needs no subject.
-- 2) UserNotificationPreferences gets WhatsAppEnabled (default on).
-- 3) New table notifications.WhatsAppLogs (created further down from Tables/notifications/WhatsAppLogs.sql).
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_NotificationTemplates_Channel'
               AND parent_object_id = OBJECT_ID(N'[notifications].[NotificationTemplates]') AND definition NOT LIKE N'%4%')
BEGIN
    ALTER TABLE [notifications].[NotificationTemplates] DROP CONSTRAINT [CK_NotificationTemplates_Channel];
    PRINT N'Dropped constraint CK_NotificationTemplates_Channel';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_NotificationTemplates_Channel'
                   AND parent_object_id = OBJECT_ID(N'[notifications].[NotificationTemplates]'))
BEGIN
    ALTER TABLE [notifications].[NotificationTemplates] WITH CHECK
        ADD CONSTRAINT [CK_NotificationTemplates_Channel] CHECK ([Channel] IN (1, 2, 3, 4));
    PRINT N'Created constraint CK_NotificationTemplates_Channel (1-4)';
END
GO

IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_NotificationTemplates_Subject'
               AND parent_object_id = OBJECT_ID(N'[notifications].[NotificationTemplates]') AND definition NOT LIKE N'%4%')
BEGIN
    ALTER TABLE [notifications].[NotificationTemplates] DROP CONSTRAINT [CK_NotificationTemplates_Subject];
    PRINT N'Dropped constraint CK_NotificationTemplates_Subject';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_NotificationTemplates_Subject'
                   AND parent_object_id = OBJECT_ID(N'[notifications].[NotificationTemplates]'))
BEGIN
    ALTER TABLE [notifications].[NotificationTemplates] WITH CHECK
        ADD CONSTRAINT [CK_NotificationTemplates_Subject] CHECK ([Channel] IN (1, 4) OR [Subject] IS NOT NULL);
    PRINT N'Created constraint CK_NotificationTemplates_Subject (SMS and WhatsApp need no subject)';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'[notifications].[UserNotificationPreferences]') AND name = N'WhatsAppEnabled')
BEGIN
    ALTER TABLE [notifications].[UserNotificationPreferences]
        ADD [WhatsAppEnabled] BIT NOT NULL CONSTRAINT [DF_UserNotificationPreferences_WhatsAppEnabled] DEFAULT (1);
    PRINT N'Added column UserNotificationPreferences.WhatsAppEnabled';
END
GO
