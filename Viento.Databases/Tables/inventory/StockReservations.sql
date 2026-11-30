-- Stock held for a checkout session so two buyers cannot pay for the last unit. While Active, the quantity is counted
-- in inventory.Stock.Reserved. Status: 1 = Active, 2 = Committed (order placed, stock deducted), 3 = Released
-- (checkout replaced or cancelled), 4 = Expired (released by the expiry job after ExpiresAt).
CREATE TABLE [inventory].[StockReservations]
(
    [Id]                BIGINT           IDENTITY (1, 1) NOT NULL,
    [VariantId]         BIGINT           NOT NULL,
    [Qty]               INT              NOT NULL,
    [CheckoutSessionId] UNIQUEIDENTIFIER NOT NULL,
    [ExpiresAt]         DATETIME2 (3)    NOT NULL,
    [Status]            TINYINT          NOT NULL CONSTRAINT [DF_StockReservations_Status] DEFAULT (1),
    [CreatedAt]         DATETIME2 (3)    NOT NULL CONSTRAINT [DF_StockReservations_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [UpdatedAt]         DATETIME2 (3)    NULL,
    CONSTRAINT [PK_StockReservations] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_StockReservations_Stock] FOREIGN KEY ([VariantId]) REFERENCES [inventory].[Stock] ([VariantId]),
    CONSTRAINT [UQ_StockReservations_SessionVariant] UNIQUE NONCLUSTERED ([CheckoutSessionId] ASC, [VariantId] ASC),
    CONSTRAINT [CK_StockReservations_Qty] CHECK ([Qty] > 0),
    CONSTRAINT [CK_StockReservations_Status] CHECK ([Status] BETWEEN 1 AND 4)
);
GO

CREATE NONCLUSTERED INDEX [IX_StockReservations_ActiveExpiry]
    ON [inventory].[StockReservations] ([ExpiresAt] ASC)
    INCLUDE ([VariantId], [Qty])
    WHERE ([Status] = 1);
GO
