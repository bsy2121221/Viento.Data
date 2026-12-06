-- Adds a message (and its attachments) to a ticket and moves the ticket on:
--   Requester (@AuthorRole 1): a reply on a ticket waiting for them or resolved re-opens it (Open); otherwise the status
--     stays. @UserId + @RequesterType restrict the call to the requester's own ticket.
--   Agent (@AuthorRole 2), public reply: the status becomes @NewStatus (2 InProgress, 3 AwaitingRequester, 4 Resolved or
--     5 Closed), AwaitingRequester by default. The first agent reply sets FirstResponseAt.
--   Agent internal note (@IsInternal 1): never shown to the requester; the status changes only when @NewStatus is set.
-- A closed ticket takes no more messages. Results: TicketId, MessageId, FromStatus, ToStatus.
CREATE OR ALTER PROCEDURE [support].[usp_Ticket_AddMessage]
    @TicketId      BIGINT,
    @AuthorUserId  BIGINT,
    @AuthorRole    TINYINT,
    @AuthorName    NVARCHAR (150)  = NULL,
    @Body          NVARCHAR (4000),
    @IsInternal    BIT             = 0,
    @NewStatus     TINYINT         = NULL,
    @UserId        BIGINT          = NULL,
    @RequesterType TINYINT         = NULL,
    @Attachments   [support].[TicketAttachmentTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT, @To TINYINT, @MessageId BIGINT;

    IF NULLIF(LTRIM(RTRIM(@Body)), N'') IS NULL
        THROW 65400, N'Support.MessageRequired|Write a message.', 1;
    IF @AuthorRole NOT IN (1, 2)
        THROW 65400, N'Support.InvalidAuthor|Unsupported message author.', 1;
    IF @AuthorRole = 1 AND (@IsInternal = 1 OR @NewStatus IS NOT NULL)
        THROW 65400, N'Support.InvalidMessage|Requesters cannot add internal notes or change the status.', 1;
    IF @NewStatus IS NOT NULL AND @NewStatus NOT BETWEEN 2 AND 5
        THROW 65400, N'Support.InvalidStatus|Choose In progress, Waiting for reply, Resolved or Closed.', 1;

    BEGIN TRAN;

    SELECT @From = [Status]
    FROM [support].[Tickets] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @TicketId
      AND (@UserId IS NULL OR [UserId] = @UserId)
      AND (@RequesterType IS NULL OR [RequesterType] = @RequesterType);

    IF @From IS NULL
        THROW 65404, N'Support.TicketNotFound|Ticket not found.', 1;
    IF @From = 5
        THROW 65409, N'Support.TicketClosed|This ticket is closed. Please raise a new ticket if you still need help.', 1;

    SET @To = CASE
                  WHEN @AuthorRole = 1 THEN CASE WHEN @From IN (3, 4) THEN 1 ELSE @From END
                  WHEN @IsInternal = 1 THEN ISNULL(@NewStatus, @From)
                  ELSE ISNULL(@NewStatus, 3)
              END;

    INSERT INTO [support].[TicketMessages] ([TicketId], [AuthorUserId], [AuthorRole], [AuthorName], [Body], [IsInternal], [CreatedAt])
    VALUES (@TicketId, @AuthorUserId, @AuthorRole, @AuthorName, @Body, @IsInternal, @Now);
    SET @MessageId = SCOPE_IDENTITY();

    INSERT INTO [support].[TicketAttachments] ([TicketId], [MessageId], [FileKey], [FileName], [ContentType], [SizeBytes], [CreatedAt])
    SELECT @TicketId, @MessageId, a.[FileKey], a.[FileName], a.[ContentType], a.[SizeBytes], @Now
    FROM @Attachments a
    ORDER BY a.[SortOrder];

    UPDATE [support].[Tickets]
    SET [Status] = @To,
        [MessageCount] = [MessageCount] + CASE WHEN @IsInternal = 0 THEN 1 ELSE 0 END,
        [LastMessageAt] = CASE WHEN @IsInternal = 0 THEN @Now ELSE [LastMessageAt] END,
        [LastReplyBy] = CASE WHEN @IsInternal = 0 THEN @AuthorRole ELSE [LastReplyBy] END,
        [FirstResponseAt] = CASE WHEN @AuthorRole = 2 AND @IsInternal = 0 AND [FirstResponseAt] IS NULL THEN @Now ELSE [FirstResponseAt] END,
        [ResolvedAt] = CASE WHEN @To = 4 AND @From <> 4 THEN @Now WHEN @To < 4 THEN NULL ELSE [ResolvedAt] END,
        [ClosedAt] = CASE WHEN @To = 5 THEN @Now ELSE [ClosedAt] END,
        [UpdatedAt] = @Now,
        [UpdatedBy] = @AuthorUserId
    WHERE [Id] = @TicketId;

    COMMIT;

    SELECT @TicketId AS [TicketId], @MessageId AS [MessageId], @From AS [FromStatus], @To AS [ToStatus];
END
GO
