-- Gateway webhooks received with a valid signature. (Gateway, EventId) is unique, so a replayed webhook is recognised
-- and not processed twice. An event that failed processing (ProcessedAt NULL) is processed again on redelivery.
CREATE TABLE [payments].[WebhookEvents]
(
    [Id]          BIGINT         IDENTITY (1, 1) NOT NULL,
    [Gateway]     VARCHAR (20)   NOT NULL,
    [EventId]     VARCHAR (100)  NOT NULL,
    [EventType]   VARCHAR (60)   NOT NULL,
    [Payload]     NVARCHAR (MAX) NOT NULL,
    [ReceivedAt]  DATETIME2 (3)  NOT NULL CONSTRAINT [DF_WebhookEvents_ReceivedAt] DEFAULT (SYSUTCDATETIME()),
    [Deliveries]  INT            NOT NULL CONSTRAINT [DF_WebhookEvents_Deliveries] DEFAULT (1),
    [ProcessedAt] DATETIME2 (3)  NULL,
    [Result]      NVARCHAR (500) NULL,
    CONSTRAINT [PK_WebhookEvents] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UQ_WebhookEvents_GatewayEvent] UNIQUE NONCLUSTERED ([Gateway] ASC, [EventId] ASC)
);
GO
