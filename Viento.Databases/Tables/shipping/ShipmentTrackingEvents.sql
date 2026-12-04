-- Tracking scans of a shipment, newest last. Status is the mapped shipment status (see shipping.Shipments) or NULL for
-- an informational scan; ProviderStatus is the courier's own text.
-- Source: 1 = Webhook, 2 = Poll (status check), 3 = Seller, 4 = Admin, 5 = System.
-- DedupKey (per shipment) makes a replayed webhook or a repeated poll harmless.
CREATE TABLE [shipping].[ShipmentTrackingEvents]
(
    [Id]             BIGINT         IDENTITY (1, 1) NOT NULL,
    [ShipmentId]     BIGINT         NOT NULL,
    [Status]         TINYINT        NULL,
    [ProviderStatus] NVARCHAR (100) NULL,
    [Location]       NVARCHAR (150) NULL,
    [Description]    NVARCHAR (300) NULL,
    [EventAt]        DATETIME2 (3)  NOT NULL,
    [Source]         TINYINT        NOT NULL,
    [DedupKey]       VARCHAR (100)  NULL,
    [ReceivedAt]     DATETIME2 (3)  NOT NULL CONSTRAINT [DF_ShipmentTrackingEvents_ReceivedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_ShipmentTrackingEvents] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_ShipmentTrackingEvents_Shipments] FOREIGN KEY ([ShipmentId]) REFERENCES [shipping].[Shipments] ([Id]),
    CONSTRAINT [CK_ShipmentTrackingEvents_Status] CHECK ([Status] IS NULL OR [Status] BETWEEN 1 AND 9),
    CONSTRAINT [CK_ShipmentTrackingEvents_Source] CHECK ([Source] BETWEEN 1 AND 5)
);
GO

CREATE NONCLUSTERED INDEX [IX_ShipmentTrackingEvents_Shipment]
    ON [shipping].[ShipmentTrackingEvents] ([ShipmentId] ASC, [EventAt] ASC);
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_ShipmentTrackingEvents_Dedup]
    ON [shipping].[ShipmentTrackingEvents] ([ShipmentId] ASC, [DedupKey] ASC)
    WHERE ([DedupKey] IS NOT NULL);
GO
