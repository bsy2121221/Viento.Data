-- Files attached to a ticket message (photos or PDFs; private storage under tickets/, served through authorised
-- endpoints only). The API checks the file content (magic bytes) and the size before saving.
CREATE TABLE [support].[TicketAttachments]
(
    [Id]          BIGINT         IDENTITY (1, 1) NOT NULL,
    [TicketId]    BIGINT         NOT NULL,
    [MessageId]   BIGINT         NOT NULL,
    [FileKey]     NVARCHAR (400) NOT NULL,
    [FileName]    NVARCHAR (150) NOT NULL,
    [ContentType] VARCHAR (50)   NOT NULL,
    [SizeBytes]   BIGINT         NOT NULL,
    [CreatedAt]   DATETIME2 (3)  NOT NULL CONSTRAINT [DF_TicketAttachments_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_TicketAttachments] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_TicketAttachments_Tickets] FOREIGN KEY ([TicketId]) REFERENCES [support].[Tickets] ([Id]),
    CONSTRAINT [FK_TicketAttachments_Messages] FOREIGN KEY ([MessageId]) REFERENCES [support].[TicketMessages] ([Id]),
    CONSTRAINT [CK_TicketAttachments_Size] CHECK ([SizeBytes] > 0)
);
GO

CREATE NONCLUSTERED INDEX [IX_TicketAttachments_Ticket]
    ON [support].[TicketAttachments] ([TicketId] ASC, [MessageId] ASC);
GO
