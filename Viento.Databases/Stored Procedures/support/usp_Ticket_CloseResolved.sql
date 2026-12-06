-- Closes up to @Top tickets that have been Resolved since before @ResolvedBefore (UTC) without a reply from the
-- requester. Used by the support background job (Support:AutoCloseDays). Returns the closed tickets.
CREATE OR ALTER PROCEDURE [support].[usp_Ticket_CloseResolved]
    @ResolvedBefore DATETIME2 (3),
    @Top            INT = 100
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Closed TABLE ([Id] BIGINT PRIMARY KEY, [TicketNumber] VARCHAR (16) NOT NULL);

    BEGIN TRAN;

    UPDATE TOP (@Top) t
    SET [Status] = 5, [ClosedAt] = @Now, [UpdatedAt] = @Now, [UpdatedBy] = NULL
    OUTPUT inserted.[Id], inserted.[TicketNumber] INTO @Closed ([Id], [TicketNumber])
    FROM [support].[Tickets] t WITH (UPDLOCK, READPAST)
    WHERE t.[Status] = 4 AND t.[ResolvedAt] < @ResolvedBefore;

    INSERT INTO [support].[TicketMessages] ([TicketId], [AuthorUserId], [AuthorRole], [AuthorName], [Body], [IsInternal], [CreatedAt])
    SELECT c.[Id], NULL, 3, N'VIENTO Support', N'Ticket closed automatically because there was no further reply after it was resolved.', 0, @Now
    FROM @Closed c;

    COMMIT;

    SELECT c.[Id], c.[TicketNumber] FROM @Closed c ORDER BY c.[Id];
END
GO
