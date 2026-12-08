-- A buyer's return or exchange request for delivered items of one seller order.
-- ReturnNumber = "R" + SubOrderNumber + "-" + n (RVN2612010001-1-1). Type: 1 = Return (refund), 2 = Exchange (replacement).
-- Status: 1 = Requested, 2 = Approved, 3 = Rejected, 4 = PickupScheduled, 5 = PickedUp, 6 = Received (checked by the
-- seller), 7 = Refunded (refund issued), 8 = Cancelled (by the buyer), 9 = ReplacementShipped, 10 = Completed (exchange).
-- RefundMethod: 1 = Original payment (online orders), 2 = Bank transfer (cash on delivery orders). NULL for exchanges.
-- Bank*: where a cash-on-delivery refund is paid (account number encrypted by the API, last 4 digits in clear).
-- The pickup address is a snapshot of the order's delivery address.
CREATE TABLE [ordering].[ReturnRequests]
(
    [Id]            BIGINT          IDENTITY (1, 1) NOT NULL,
    [ReturnNumber]  VARCHAR (24)    NOT NULL,
    [OrderId]       BIGINT          NOT NULL,
    [SellerOrderId] BIGINT          NOT NULL,
    [SellerId]      BIGINT          NOT NULL,
    [UserId]        BIGINT          NOT NULL,
    [Type]          TINYINT         NOT NULL,
    [ReasonCode]    VARCHAR (30)    NOT NULL,
    [Comment]       NVARCHAR (1000) NULL,
    [Status]        TINYINT         NOT NULL CONSTRAINT [DF_ReturnRequests_Status] DEFAULT (1),
    [RefundMethod]  TINYINT         NULL,
    [RefundAmount]  DECIMAL (12, 2) NOT NULL,
    [SellerNote]    NVARCHAR (500)  NULL,
    [BankHolderName]       NVARCHAR (150) NULL,
    [BankAccountEncrypted] VARCHAR (1000) NULL,
    [BankAccountLast4]     CHAR (4)       NULL,
    [BankIfsc]             CHAR (11)      NULL,
    [ContactName]   NVARCHAR (150)  NOT NULL,
    [ContactMobile] VARCHAR (16)    NOT NULL,
    [Line1]         NVARCHAR (200)  NOT NULL,
    [Line2]         NVARCHAR (200)  NULL,
    [Landmark]      NVARCHAR (100)  NULL,
    [City]          NVARCHAR (100)  NOT NULL,
    [StateName]     NVARCHAR (100)  NOT NULL,
    [StateCode]     VARCHAR (5)     NOT NULL,
    [Pincode]       CHAR (6)        NOT NULL,
    [RequestedAt]   DATETIME2 (3)   NOT NULL CONSTRAINT [DF_ReturnRequests_RequestedAt] DEFAULT (SYSUTCDATETIME()),
    [ApprovedAt]    DATETIME2 (3)   NULL,
    [PickedUpAt]    DATETIME2 (3)   NULL,
    [ReceivedAt]    DATETIME2 (3)   NULL,
    [ClosedAt]      DATETIME2 (3)   NULL,
    [UpdatedAt]     DATETIME2 (3)   NULL,
    [UpdatedBy]     BIGINT          NULL,
    [RowVer]        ROWVERSION      NOT NULL,
    CONSTRAINT [PK_ReturnRequests] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_ReturnRequests_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
    CONSTRAINT [FK_ReturnRequests_SellerOrders] FOREIGN KEY ([SellerOrderId]) REFERENCES [ordering].[SellerOrders] ([Id]),
    CONSTRAINT [UQ_ReturnRequests_ReturnNumber] UNIQUE NONCLUSTERED ([ReturnNumber] ASC),
    CONSTRAINT [CK_ReturnRequests_Type] CHECK ([Type] IN (1, 2)),
    CONSTRAINT [CK_ReturnRequests_Status] CHECK ([Status] BETWEEN 1 AND 10),
    CONSTRAINT [CK_ReturnRequests_RefundMethod] CHECK (([Type] = 1 AND [RefundMethod] IN (1, 2)) OR ([Type] = 2 AND [RefundMethod] IS NULL)),
    CONSTRAINT [CK_ReturnRequests_RefundAmount] CHECK ([RefundAmount] >= 0)
);
GO

CREATE NONCLUSTERED INDEX [IX_ReturnRequests_User]
    ON [ordering].[ReturnRequests] ([UserId] ASC, [RequestedAt] DESC);
GO

CREATE NONCLUSTERED INDEX [IX_ReturnRequests_Seller]
    ON [ordering].[ReturnRequests] ([SellerId] ASC, [Status] ASC, [RequestedAt] DESC);
GO

CREATE NONCLUSTERED INDEX [IX_ReturnRequests_SellerOrder]
    ON [ordering].[ReturnRequests] ([SellerOrderId] ASC);
GO

-- Returns reports by date (Phase 7).
CREATE NONCLUSTERED INDEX [IX_ReturnRequests_RequestedAt]
    ON [ordering].[ReturnRequests] ([RequestedAt] ASC)
    INCLUDE ([SellerId], [Type], [Status], [ReasonCode], [RefundAmount]);
GO
