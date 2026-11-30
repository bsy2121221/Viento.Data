-- A priced checkout: the cart lines, address, coupon and totals at the moment the buyer reached the summary step.
-- The order is placed from this snapshot, so the price shown is the price charged. Stock for the lines is reserved
-- (inventory.StockReservations) until ExpiresAt.
-- SessionId is the public id used in URLs. Status: 1 = Open, 2 = PaymentPending (online payment started),
-- 3 = Completed (OrderId set), 4 = Expired, 5 = Cancelled (replaced by a newer session).
-- PricingSnapshot is the JSON of the priced lines and seller groups; ShippingAddress is the JSON address snapshot.
-- GrandTotal excludes the COD fee; for COD the order total is GrandTotal + CodFee.
CREATE TABLE [ordering].[CheckoutSessions]
(
    [Id]                   BIGINT           IDENTITY (1, 1) NOT NULL,
    [SessionId]            UNIQUEIDENTIFIER NOT NULL,
    [UserId]               BIGINT           NOT NULL,
    [PersonAddressId]      BIGINT           NOT NULL,
    [ShippingAddress]      NVARCHAR (2000)  NOT NULL,
    [CouponId]             INT              NULL,
    [CouponCode]           VARCHAR (30)     NULL,
    [PricingSnapshot]      NVARCHAR (MAX)   NOT NULL,
    [ItemCount]            INT              NOT NULL,
    [ItemsTotal]           DECIMAL (12, 2)  NOT NULL,
    [DiscountTotal]        DECIMAL (12, 2)  NOT NULL,
    [ShippingTotal]        DECIMAL (12, 2)  NOT NULL,
    [TaxTotal]             DECIMAL (12, 2)  NOT NULL,
    [GrandTotal]           DECIMAL (12, 2)  NOT NULL,
    [CodFee]               DECIMAL (12, 2)  NOT NULL,
    [IsCodAvailable]       BIT              NOT NULL,
    [CodUnavailableReason] NVARCHAR (200)   NULL,
    [Status]               TINYINT          NOT NULL CONSTRAINT [DF_CheckoutSessions_Status] DEFAULT (1),
    [PaymentMethod]        TINYINT          NULL,
    [ExpiresAt]            DATETIME2 (3)    NOT NULL,
    [OrderId]              BIGINT           NULL,
    [CreatedAt]            DATETIME2 (3)    NOT NULL CONSTRAINT [DF_CheckoutSessions_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [UpdatedAt]            DATETIME2 (3)    NULL,
    [RowVer]               ROWVERSION       NOT NULL,
    CONSTRAINT [PK_CheckoutSessions] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_CheckoutSessions_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [UQ_CheckoutSessions_SessionId] UNIQUE NONCLUSTERED ([SessionId] ASC),
    CONSTRAINT [CK_CheckoutSessions_Status] CHECK ([Status] BETWEEN 1 AND 5),
    CONSTRAINT [CK_CheckoutSessions_PaymentMethod] CHECK ([PaymentMethod] IS NULL OR [PaymentMethod] IN (1, 2)),
    CONSTRAINT [CK_CheckoutSessions_Snapshot] CHECK (ISJSON([PricingSnapshot]) = 1 AND ISJSON([ShippingAddress]) = 1),
    CONSTRAINT [CK_CheckoutSessions_Totals] CHECK ([ItemsTotal] >= 0 AND [DiscountTotal] >= 0 AND [ShippingTotal] >= 0 AND [TaxTotal] >= 0
                                                   AND [CodFee] >= 0 AND [GrandTotal] = [ItemsTotal] - [DiscountTotal] + [ShippingTotal])
);
GO

CREATE NONCLUSTERED INDEX [IX_CheckoutSessions_UserStatus]
    ON [ordering].[CheckoutSessions] ([UserId] ASC, [Status] ASC);
GO

CREATE NONCLUSTERED INDEX [IX_CheckoutSessions_Expiry]
    ON [ordering].[CheckoutSessions] ([Status] ASC, [ExpiresAt] ASC)
    WHERE ([Status] IN (1, 2));
GO
