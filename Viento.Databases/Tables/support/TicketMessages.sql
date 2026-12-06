-- The conversation on a ticket, oldest first. AuthorRole: 1 = Requester, 2 = Agent (support team), 3 = System
-- (status, priority and assignment changes). IsInternal = 1: a support-team note (or an assignment/priority change),
-- never shown to the requester.
-- AuthorName is a snapshot (the requester sees agents as "VIENTO Support").
CREATE TABLE [support].[TicketMessages]
(
    [Id]           BIGINT          IDENTITY (1, 1) NOT NULL,
    [TicketId]     BIGINT          NOT NULL,
    [AuthorUserId] BIGINT          NULL,
    [AuthorRole]   TINYINT         NOT NULL,
    [AuthorName]   NVARCHAR (150)  NULL,
    [Body]         NVARCHAR (4000) NOT NULL,
    [IsInternal]   BIT             NOT NULL CONSTRAINT [DF_TicketMessages_IsInternal] DEFAULT (0),
    [CreatedAt]    DATETIME2 (3)   NOT NULL CONSTRAINT [DF_TicketMessages_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_TicketMessages] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_TicketMessages_Tickets] FOREIGN KEY ([TicketId]) REFERENCES [support].[Tickets] ([Id]),
    CONSTRAINT [FK_TicketMessages_Users] FOREIGN KEY ([AuthorUserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [CK_TicketMessages_AuthorRole] CHECK ([AuthorRole] IN (1, 2, 3)),
    CONSTRAINT [CK_TicketMessages_Internal] CHECK ([IsInternal] = 0 OR [AuthorRole] IN (2, 3))
);
GO

CREATE NONCLUSTERED INDEX [IX_TicketMessages_Ticket]
    ON [support].[TicketMessages] ([TicketId] ASC, [Id] ASC);
GO
