-- Money going back to a buyer. RefundNumber (RF00000001) is derived from Id.
-- Method: 1 = Source (back to the original online payment through the gateway), 2 = BankTransfer (cash on delivery
-- orders: the admin pays the buyer's bank account and records the UTR).
-- Status: 1 = Pending (not yet sent / waiting for the admin), 2 = Processing (accepted by the gateway),
--         3 = Completed, 4 = Failed (retried by the background job until Attempts reaches the limit), 5 = Cancelled.
-- RefType / RefId: what the refund is for: 'Cancellation' (RefId = OrderId), 'Return' (ordering.ReturnRequests.Id),
-- 'PaidNotPlaced' (payments.PaymentIntents.Id: money captured but no order), 'Manual'.
-- IdempotencyKey makes creating the same refund twice harmless (e.g. cancel:{RequestId}, return:{ReturnId}).
-- The bank account number is encrypted by the API (Data Protection); only the last 4 digits are stored in clear.
CREATE TABLE [payments].[Refunds]
(
    [Id]                   BIGINT          IDENTITY (1, 1) NOT NULL,
    [RefundNumber]         AS ('RF' + RIGHT('0000000' + CAST([Id] AS VARCHAR (19)), 8)) PERSISTED,
    [IdempotencyKey]       VARCHAR (80)    NOT NULL,
    [OrderId]              BIGINT          NULL,
    [OrderNumber]          VARCHAR (16)    NULL,
    [UserId]               BIGINT          NOT NULL,
    [PaymentIntentId]      BIGINT          NULL,
    [Gateway]              VARCHAR (20)    NULL,
    [GatewayPaymentId]     VARCHAR (64)    NULL,
    [Method]               TINYINT         NOT NULL,
    [Amount]               DECIMAL (12, 2) NOT NULL,
    [Reason]               NVARCHAR (300)  NOT NULL,
    [RefType]              VARCHAR (20)    NOT NULL,
    [RefId]                BIGINT          NULL,
    [Status]               TINYINT         NOT NULL CONSTRAINT [DF_Refunds_Status] DEFAULT (1),
    [GatewayRefundId]      VARCHAR (64)    NULL,
    [BankHolderName]       NVARCHAR (150)  NULL,
    [BankAccountEncrypted] VARCHAR (1000)  NULL,
    [BankAccountLast4]     CHAR (4)        NULL,
    [BankIfsc]             CHAR (11)       NULL,
    [UtrNumber]            VARCHAR (40)    NULL,
    [Attempts]             INT             NOT NULL CONSTRAINT [DF_Refunds_Attempts] DEFAULT (0),
    [LastError]            NVARCHAR (500)  NULL,
    [CreatedBy]            BIGINT          NULL,
    [CreatedAt]            DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Refunds_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [ProcessedAt]          DATETIME2 (3)   NULL,
    [CompletedAt]          DATETIME2 (3)   NULL,
    [UpdatedAt]            DATETIME2 (3)   NULL,
    [UpdatedBy]            BIGINT          NULL,
    [RowVer]               ROWVERSION      NOT NULL,
    CONSTRAINT [PK_Refunds] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_Refunds_PaymentIntents] FOREIGN KEY ([PaymentIntentId]) REFERENCES [payments].[PaymentIntents] ([Id]),
    CONSTRAINT [UQ_Refunds_IdempotencyKey] UNIQUE NONCLUSTERED ([IdempotencyKey] ASC),
    CONSTRAINT [CK_Refunds_Method] CHECK ([Method] IN (1, 2)),
    CONSTRAINT [CK_Refunds_Status] CHECK ([Status] BETWEEN 1 AND 5),
    CONSTRAINT [CK_Refunds_Amount] CHECK ([Amount] > 0),
    CONSTRAINT [CK_Refunds_RefType] CHECK ([RefType] IN ('Cancellation', 'Return', 'PaidNotPlaced', 'Manual')),
    CONSTRAINT [CK_Refunds_Source] CHECK ([Method] = 2 OR ([PaymentIntentId] IS NOT NULL AND [GatewayPaymentId] IS NOT NULL))
);
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_Refunds_RefundNumber]
    ON [payments].[Refunds] ([RefundNumber] ASC);
GO

CREATE NONCLUSTERED INDEX [IX_Refunds_Order]
    ON [payments].[Refunds] ([OrderId] ASC)
    WHERE ([OrderId] IS NOT NULL);
GO

CREATE NONCLUSTERED INDEX [IX_Refunds_Due]
    ON [payments].[Refunds] ([Status] ASC, [Method] ASC, [CreatedAt] ASC)
    WHERE ([Status] IN (1, 2, 4));
GO

CREATE NONCLUSTERED INDEX [IX_Refunds_GatewayRefund]
    ON [payments].[Refunds] ([GatewayRefundId] ASC)
    WHERE ([GatewayRefundId] IS NOT NULL);
GO

-- Completed refunds by day (Phase 7 reconciliation).
CREATE NONCLUSTERED INDEX [IX_Refunds_CompletedAt]
    ON [payments].[Refunds] ([CompletedAt] ASC)
    INCLUDE ([Amount], [Method], [Gateway], [RefType])
    WHERE ([Status] = 3);
GO
