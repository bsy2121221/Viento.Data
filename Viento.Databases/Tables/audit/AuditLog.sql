-- Who changed what in the admin panel (and important finance actions). Written by the API for every admin request
-- that changes data, plus explicit entries with old/new values for finance actions. Never updated or deleted.
-- Action: e.g. 'POST admin/settlements/{id}/mark-paid' or 'finance.settlement.paid'. EntityType / EntityId: what was
-- touched (e.g. 'settlements', '12'). OldValues / NewValues: JSON (no secrets: bank numbers, OTPs and tokens are never
-- written). StatusCode: the HTTP status the API returned (NULL for explicit entries). IpHash: keyed hash, not the IP.
CREATE TABLE [audit].[AuditLog]
(
    [Id]            BIGINT          IDENTITY (1, 1) NOT NULL,
    [UserId]        BIGINT          NULL,
    [UserName]      NVARCHAR (150)  NULL,
    [Action]        VARCHAR (200)   NOT NULL,
    [EntityType]    VARCHAR (60)    NULL,
    [EntityId]      VARCHAR (60)    NULL,
    [OldValues]     NVARCHAR (MAX)  NULL,
    [NewValues]     NVARCHAR (MAX)  NULL,
    [StatusCode]    SMALLINT        NULL,
    [CorrelationId] VARCHAR (64)    NULL,
    [IpHash]        CHAR (64)       NULL,
    [At]            DATETIME2 (3)   NOT NULL CONSTRAINT [DF_AuditLog_At] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_AuditLog] PRIMARY KEY CLUSTERED ([Id] ASC)
);
GO

CREATE NONCLUSTERED INDEX [IX_AuditLog_At]
    ON [audit].[AuditLog] ([At] DESC);
GO

CREATE NONCLUSTERED INDEX [IX_AuditLog_User]
    ON [audit].[AuditLog] ([UserId] ASC, [At] DESC);
GO

CREATE NONCLUSTERED INDEX [IX_AuditLog_Entity]
    ON [audit].[AuditLog] ([EntityType] ASC, [EntityId] ASC, [At] DESC);
GO
