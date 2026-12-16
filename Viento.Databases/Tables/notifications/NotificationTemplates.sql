-- Message text for every notification event, one row per (Code, Channel). Edited by admins (content.manage).
-- Channel: 1 = SMS, 2 = Email, 3 = In-app (the bell), 4 = WhatsApp. Audience: 1 = Buyer, 2 = Seller, 3 = Admin.
-- Category (the user's preference group): 'orders', 'returns', 'reviews', 'support', 'account', 'offers'.
-- IsTransactional = 1: sent even when the user has switched the category off (order placed, refunds, account status).
-- Subject is the email subject / in-app title. Body holds {{placeholders}} filled from the event data; {{name}} and
-- {{link}} are always available. SMS bodies must match the DLT-registered text; DltTemplateId is the approved id.
-- WhatsApp (4) bodies are a readable preview for admins and the log only: the message is sent with the approved Meta
-- template and the ordered parameters in appsettings WhatsApp:Meta:NotificationTemplates, never as free text.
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
    CONSTRAINT [CK_NotificationTemplates_Channel] CHECK ([Channel] IN (1, 2, 3, 4)),
    CONSTRAINT [CK_NotificationTemplates_Audience] CHECK ([Audience] IN (1, 2, 3)),
    CONSTRAINT [CK_NotificationTemplates_Category] CHECK ([Category] IN ('orders', 'returns', 'reviews', 'support', 'account', 'offers')),
    CONSTRAINT [CK_NotificationTemplates_Subject] CHECK ([Channel] IN (1, 4) OR [Subject] IS NOT NULL)
);
GO
