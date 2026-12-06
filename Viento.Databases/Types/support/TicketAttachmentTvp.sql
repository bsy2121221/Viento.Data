-- Files attached to a new ticket message (already saved to private storage by the API).
CREATE TYPE [support].[TicketAttachmentTvp] AS TABLE
(
    [FileKey]     NVARCHAR (400) NOT NULL,
    [FileName]    NVARCHAR (150) NOT NULL,
    [ContentType] VARCHAR (50)   NOT NULL,
    [SizeBytes]   BIGINT         NOT NULL,
    [SortOrder]   INT            NOT NULL,
    PRIMARY KEY ([SortOrder])
);
GO
