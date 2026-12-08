-- Each payment attempt reported by the gateway for an intent (a buyer may fail once and succeed on retry).
-- Method: upi, card, netbanking, wallet, emi, paylater (as reported by the gateway).
-- Status: 1 = Authorized, 2 = Captured, 3 = Failed. RawResponse keeps the gateway's payment entity (JSON) for support.
CREATE TABLE [payments].[PaymentTransactions]
(
    [Id]               BIGINT          IDENTITY (1, 1) NOT NULL,
    [IntentId]         BIGINT          NOT NULL,
    [GatewayPaymentId] VARCHAR (64)    NOT NULL,
    [Method]           VARCHAR (20)    NULL,
    [Amount]           DECIMAL (12, 2) NOT NULL,
    [Status]           TINYINT         NOT NULL,
    [ErrorCode]        VARCHAR (60)    NULL,
    [ErrorDescription] NVARCHAR (500)  NULL,
    [RawResponse]      NVARCHAR (MAX)  NULL,
    [CreatedAt]        DATETIME2 (3)   NOT NULL CONSTRAINT [DF_PaymentTransactions_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [UpdatedAt]        DATETIME2 (3)   NULL,
    CONSTRAINT [PK_PaymentTransactions] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_PaymentTransactions_Intents] FOREIGN KEY ([IntentId]) REFERENCES [payments].[PaymentIntents] ([Id]),
    CONSTRAINT [UQ_PaymentTransactions_Payment] UNIQUE NONCLUSTERED ([IntentId] ASC, [GatewayPaymentId] ASC),
    CONSTRAINT [CK_PaymentTransactions_Status] CHECK ([Status] BETWEEN 1 AND 3),
    CONSTRAINT [CK_PaymentTransactions_Amount] CHECK ([Amount] >= 0)
);
GO

-- Payments reconciliation by day (Phase 7).
CREATE NONCLUSTERED INDEX [IX_PaymentTransactions_CreatedAt]
    ON [payments].[PaymentTransactions] ([CreatedAt] ASC)
    INCLUDE ([IntentId], [Amount], [Status], [Method]);
GO
