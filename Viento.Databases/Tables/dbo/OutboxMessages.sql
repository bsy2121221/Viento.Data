-- Outbox: events saved in the same transaction as a business change and processed later by the
-- API's OutboxDispatcher (SMS/email after an order, cross-module updates and so on).
-- Status: 0 = Pending, 1 = Processing, 2 = Processed, 3 = Failed (gave up after MaxAttempts).
CREATE TABLE [dbo].[OutboxMessages]
(
    [Id]            BIGINT           IDENTITY (1, 1) NOT NULL,
    [MessageId]     UNIQUEIDENTIFIER NOT NULL,
    [Type]          NVARCHAR (200)   NOT NULL,
    [Payload]       NVARCHAR (MAX)   NOT NULL,
    [Status]        TINYINT          NOT NULL CONSTRAINT [DF_OutboxMessages_Status] DEFAULT (0),
    [Attempts]      INT              NOT NULL CONSTRAINT [DF_OutboxMessages_Attempts] DEFAULT (0),
    [OccurredAt]    DATETIME2 (3)    NOT NULL CONSTRAINT [DF_OutboxMessages_OccurredAt] DEFAULT (SYSUTCDATETIME()),
    [NextAttemptAt] DATETIME2 (3)    NOT NULL CONSTRAINT [DF_OutboxMessages_NextAttemptAt] DEFAULT (SYSUTCDATETIME()),
    [LockedUntil]   DATETIME2 (3)    NULL,
    [ProcessedAt]   DATETIME2 (3)    NULL,
    [LastError]     NVARCHAR (2000)  NULL,
    CONSTRAINT [PK_OutboxMessages] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UQ_OutboxMessages_MessageId] UNIQUE NONCLUSTERED ([MessageId] ASC),
    CONSTRAINT [CK_OutboxMessages_Status] CHECK ([Status] IN (0, 1, 2, 3)),
    CONSTRAINT [CK_OutboxMessages_Payload] CHECK (ISJSON([Payload]) = 1)
);
GO

CREATE NONCLUSTERED INDEX [IX_OutboxMessages_Due]
    ON [dbo].[OutboxMessages] ([Status] ASC, [NextAttemptAt] ASC)
    INCLUDE ([LockedUntil])
    WHERE ([Status] IN (0, 1));
GO
