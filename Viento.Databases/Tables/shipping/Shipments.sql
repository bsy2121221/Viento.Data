-- A parcel: the forward delivery of a seller order, a return pickup, or an exchange replacement.
-- Direction: 1 = Forward (seller -> buyer), 2 = ReturnPickup (buyer -> seller), 3 = Replacement (exchange, seller -> buyer).
-- Mode: 1 = Aggregator (Shiprocket, or the simulated provider in development: AWB, label, pickup and tracking come from
--           the provider), 2 = SelfShip (the seller books the courier and enters the AWB; status is updated by hand).
-- Provider: 'shiprocket', 'simulated' or 'self'.
-- Status: 1 = Created (AWB assigned / label ready), 2 = PickupScheduled, 3 = InTransit (picked up), 4 = OutForDelivery,
--         5 = Delivered, 6 = DeliveryFailed (attempt failed, will retry), 7 = RtoInitiated, 8 = RtoDelivered (back at
--         the seller), 9 = Cancelled.
-- The From/To addresses are snapshots. CodAmount is the cash the courier collects (0 for prepaid).
CREATE TABLE [shipping].[Shipments]
(
    [Id]                 BIGINT          IDENTITY (1, 1) NOT NULL,
    [OrderId]            BIGINT          NOT NULL,
    [SellerOrderId]      BIGINT          NOT NULL,
    [SellerId]           BIGINT          NOT NULL,
    [ReturnRequestId]    BIGINT          NULL,
    [Direction]          TINYINT         NOT NULL,
    [Mode]               TINYINT         NOT NULL,
    [Provider]           VARCHAR (20)    NOT NULL,
    [ProviderOrderId]    VARCHAR (40)    NULL,
    [ProviderShipmentId] VARCHAR (40)    NULL,
    [CourierId]          INT             NULL,
    [CourierName]        NVARCHAR (100)  NULL,
    [Awb]                VARCHAR (40)    NULL,
    [TrackingUrl]        NVARCHAR (500)  NULL,
    [LabelFileKey]       NVARCHAR (400)  NULL,
    [LabelUrl]           NVARCHAR (500)  NULL,
    [Status]             TINYINT         NOT NULL CONSTRAINT [DF_Shipments_Status] DEFAULT (1),
    [IsCod]              BIT             NOT NULL,
    [CodAmount]          DECIMAL (12, 2) NOT NULL,
    [DeclaredValue]      DECIMAL (12, 2) NOT NULL,
    [WeightGrams]        INT             NOT NULL,
    [LengthCm]           DECIMAL (6, 1)  NOT NULL,
    [BreadthCm]          DECIMAL (6, 1)  NOT NULL,
    [HeightCm]           DECIMAL (6, 1)  NOT NULL,
    [FromName]           NVARCHAR (150)  NOT NULL,
    [FromMobile]         VARCHAR (16)    NOT NULL,
    [FromAddress]        NVARCHAR (500)  NOT NULL,
    [FromCity]           NVARCHAR (100)  NOT NULL,
    [FromState]          NVARCHAR (100)  NOT NULL,
    [FromPincode]        CHAR (6)        NOT NULL,
    [ToName]             NVARCHAR (150)  NOT NULL,
    [ToMobile]           VARCHAR (16)    NOT NULL,
    [ToAddress]          NVARCHAR (500)  NOT NULL,
    [ToCity]             NVARCHAR (100)  NOT NULL,
    [ToState]            NVARCHAR (100)  NOT NULL,
    [ToPincode]          CHAR (6)        NOT NULL,
    [PickupScheduledAt]  DATETIME2 (3)   NULL,
    [PickedUpAt]         DATETIME2 (3)   NULL,
    [DeliveredAt]        DATETIME2 (3)   NULL,
    [CancelledAt]        DATETIME2 (3)   NULL,
    [LastEventAt]        DATETIME2 (3)   NULL,
    [LastPolledAt]       DATETIME2 (3)   NULL,
    [CreatedBy]          BIGINT          NULL,
    [CreatedAt]          DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Shipments_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [UpdatedAt]          DATETIME2 (3)   NULL,
    [RowVer]             ROWVERSION      NOT NULL,
    CONSTRAINT [PK_Shipments] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_Shipments_Couriers] FOREIGN KEY ([CourierId]) REFERENCES [shipping].[CourierPartners] ([Id]),
    CONSTRAINT [CK_Shipments_Direction] CHECK ([Direction] BETWEEN 1 AND 3),
    CONSTRAINT [CK_Shipments_Mode] CHECK ([Mode] IN (1, 2)),
    CONSTRAINT [CK_Shipments_Status] CHECK ([Status] BETWEEN 1 AND 9),
    CONSTRAINT [CK_Shipments_Return] CHECK ([Direction] = 1 OR [ReturnRequestId] IS NOT NULL),
    CONSTRAINT [CK_Shipments_Parcel] CHECK ([WeightGrams] > 0 AND [LengthCm] > 0 AND [BreadthCm] > 0 AND [HeightCm] > 0
                                            AND [CodAmount] >= 0 AND [DeclaredValue] >= 0)
);
GO

CREATE NONCLUSTERED INDEX [IX_Shipments_SellerOrder]
    ON [shipping].[Shipments] ([SellerOrderId] ASC, [Direction] ASC);
GO

CREATE NONCLUSTERED INDEX [IX_Shipments_Order]
    ON [shipping].[Shipments] ([OrderId] ASC);
GO

CREATE NONCLUSTERED INDEX [IX_Shipments_Return]
    ON [shipping].[Shipments] ([ReturnRequestId] ASC)
    WHERE ([ReturnRequestId] IS NOT NULL);
GO

-- An AWB identifies one live parcel per provider.
CREATE UNIQUE NONCLUSTERED INDEX [UX_Shipments_Awb]
    ON [shipping].[Shipments] ([Provider] ASC, [Awb] ASC)
    WHERE ([Awb] IS NOT NULL AND [Status] <> 9);
GO

CREATE NONCLUSTERED INDEX [IX_Shipments_Active]
    ON [shipping].[Shipments] ([Mode] ASC, [Status] ASC, [LastPolledAt] ASC)
    WHERE ([Status] IN (1, 2, 3, 4, 6, 7));
GO
