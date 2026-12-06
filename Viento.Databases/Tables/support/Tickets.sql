-- A support ticket raised by a buyer or a seller, handled by the VIENTO support team (admins with support.manage).
-- TicketNumber = "TK" + yyMM + 6-digit number derived from Id (TK2612000123).
-- RequesterType: 1 = Customer, 2 = Seller (UserId is the seller's owner login; SellerId is set).
-- Category: order, delivery, return_refund, payment, account, product, seller_payout, seller_account, other.
-- Status: 1 = Open (waiting for support), 2 = InProgress, 3 = AwaitingRequester (support replied), 4 = Resolved,
--         5 = Closed (final; resolved tickets are closed automatically after Support:AutoCloseDays).
-- Priority: 1 = Low, 2 = Normal, 3 = High, 4 = Urgent. LastReplyBy: 1 = Requester, 2 = Agent.
-- The requester's name, mobile and email and the order numbers are snapshots taken when the ticket is raised
-- (OrderId is checked against the requester's own orders by the API).
CREATE TABLE [support].[Tickets]
(
    [Id]               BIGINT          IDENTITY (1, 1) NOT NULL,
    [TicketNumber]     VARCHAR (16)    NOT NULL,
    [UserId]           BIGINT          NOT NULL,
    [RequesterType]    TINYINT         NOT NULL,
    [RequesterName]    NVARCHAR (150)  NOT NULL,
    [RequesterMobile]  VARCHAR (16)    NULL,
    [RequesterEmail]   NVARCHAR (254)  NULL,
    [SellerId]         BIGINT          NULL,
    [SellerName]       NVARCHAR (150)  NULL,
    [OrderId]          BIGINT          NULL,
    [OrderNumber]      VARCHAR (16)    NULL,
    [SubOrderNumber]   VARCHAR (24)    NULL,
    [Category]         VARCHAR (20)    NOT NULL,
    [Subject]          NVARCHAR (200)  NOT NULL,
    [Status]           TINYINT         NOT NULL CONSTRAINT [DF_Tickets_Status] DEFAULT (1),
    [Priority]         TINYINT         NOT NULL CONSTRAINT [DF_Tickets_Priority] DEFAULT (2),
    [AssignedToUserId] BIGINT          NULL,
    [AssignedToName]   NVARCHAR (150)  NULL,
    [MessageCount]     INT             NOT NULL CONSTRAINT [DF_Tickets_MessageCount] DEFAULT (0),
    [LastMessageAt]    DATETIME2 (3)   NOT NULL,
    [LastReplyBy]      TINYINT         NOT NULL CONSTRAINT [DF_Tickets_LastReplyBy] DEFAULT (1),
    [FirstResponseAt]  DATETIME2 (3)   NULL,
    [ResolvedAt]       DATETIME2 (3)   NULL,
    [ClosedAt]         DATETIME2 (3)   NULL,
    [CreatedAt]        DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Tickets_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]        BIGINT          NULL,
    [UpdatedAt]        DATETIME2 (3)   NULL,
    [UpdatedBy]        BIGINT          NULL,
    [RowVer]           ROWVERSION      NOT NULL,
    CONSTRAINT [PK_Tickets] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UQ_Tickets_TicketNumber] UNIQUE NONCLUSTERED ([TicketNumber] ASC),
    CONSTRAINT [FK_Tickets_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [FK_Tickets_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
    CONSTRAINT [FK_Tickets_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
    CONSTRAINT [FK_Tickets_AssignedTo] FOREIGN KEY ([AssignedToUserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [CK_Tickets_RequesterType] CHECK ([RequesterType] IN (1, 2)),
    CONSTRAINT [CK_Tickets_Seller] CHECK ([RequesterType] = 1 OR [SellerId] IS NOT NULL),
    CONSTRAINT [CK_Tickets_Category] CHECK ([Category] IN ('order', 'delivery', 'return_refund', 'payment', 'account', 'product',
                                                          'seller_payout', 'seller_account', 'other')),
    CONSTRAINT [CK_Tickets_Status] CHECK ([Status] BETWEEN 1 AND 5),
    CONSTRAINT [CK_Tickets_Priority] CHECK ([Priority] BETWEEN 1 AND 4),
    CONSTRAINT [CK_Tickets_LastReplyBy] CHECK ([LastReplyBy] IN (1, 2))
);
GO

CREATE NONCLUSTERED INDEX [IX_Tickets_User]
    ON [support].[Tickets] ([UserId] ASC, [RequesterType] ASC, [LastMessageAt] DESC);
GO

CREATE NONCLUSTERED INDEX [IX_Tickets_Queue]
    ON [support].[Tickets] ([Status] ASC, [LastMessageAt] DESC)
    INCLUDE ([Priority], [AssignedToUserId], [Category], [RequesterType]);
GO

CREATE NONCLUSTERED INDEX [IX_Tickets_Order]
    ON [support].[Tickets] ([OrderId] ASC)
    WHERE ([OrderId] IS NOT NULL);
GO
