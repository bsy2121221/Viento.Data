-- An online payment for one checkout session (one intent per session; the buyer can retry on the same gateway order).
-- IntentId is the public id. Gateway: 'razorpay' or 'simulated' (development). Amount is in rupees.
-- Status: 1 = Created (waiting for payment), 2 = Paid (order placed, OrderId set), 3 = Failed (gave up),
--         4 = Expired, 5 = PaidNotPlaced (money captured but the order could not be placed, e.g. stock ran out after the
--         reservation expired; needs a refund by the admin).
-- IdempotencyKey = the checkout session id, so starting payment twice reuses the same gateway order.
CREATE TABLE [payments].[PaymentIntents]
(
    [Id]                BIGINT           IDENTITY (1, 1) NOT NULL,
    [IntentId]          UNIQUEIDENTIFIER NOT NULL,
    [CheckoutSessionId] UNIQUEIDENTIFIER NOT NULL,
    [UserId]            BIGINT           NOT NULL,
    [OrderId]           BIGINT           NULL,
    [Gateway]           VARCHAR (20)     NOT NULL,
    [GatewayOrderId]    VARCHAR (64)     NULL,
    [Amount]            DECIMAL (12, 2)  NOT NULL,
    [CurrencyCode]      CHAR (3)         NOT NULL CONSTRAINT [DF_PaymentIntents_CurrencyCode] DEFAULT ('INR'),
    [Status]            TINYINT          NOT NULL CONSTRAINT [DF_PaymentIntents_Status] DEFAULT (1),
    [IdempotencyKey]    VARCHAR (64)     NOT NULL,
    [LastError]         NVARCHAR (500)   NULL,
    [PaidAt]            DATETIME2 (3)    NULL,
    [CreatedAt]         DATETIME2 (3)    NOT NULL CONSTRAINT [DF_PaymentIntents_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [UpdatedAt]         DATETIME2 (3)    NULL,
    [RowVer]            ROWVERSION       NOT NULL,
    CONSTRAINT [PK_PaymentIntents] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_PaymentIntents_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [FK_PaymentIntents_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
    CONSTRAINT [UQ_PaymentIntents_IntentId] UNIQUE NONCLUSTERED ([IntentId] ASC),
    CONSTRAINT [UQ_PaymentIntents_IdempotencyKey] UNIQUE NONCLUSTERED ([IdempotencyKey] ASC),
    CONSTRAINT [CK_PaymentIntents_Status] CHECK ([Status] BETWEEN 1 AND 5),
    CONSTRAINT [CK_PaymentIntents_Amount] CHECK ([Amount] > 0)
);
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_PaymentIntents_GatewayOrder]
    ON [payments].[PaymentIntents] ([Gateway] ASC, [GatewayOrderId] ASC)
    WHERE ([GatewayOrderId] IS NOT NULL);
GO

CREATE NONCLUSTERED INDEX [IX_PaymentIntents_Pending]
    ON [payments].[PaymentIntents] ([Status] ASC, [CreatedAt] ASC)
    WHERE ([Status] = 1);
GO
