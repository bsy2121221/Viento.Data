-- One ticket by number (or id). Requester view: @UserId + @RequesterType (another user's ticket is not returned) and
-- @IncludeInternal = 0. Admin view: @UserId NULL and @IncludeInternal = 1.
-- Results: 1 ticket, 2 messages (oldest first), 3 attachments.
CREATE OR ALTER PROCEDURE [support].[usp_Ticket_Get]
    @TicketNumber    VARCHAR (16) = NULL,
    @TicketId        BIGINT       = NULL,
    @UserId          BIGINT       = NULL,
    @RequesterType   TINYINT      = NULL,
    @IncludeInternal BIT          = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id BIGINT;
    SELECT @Id = t.[Id]
    FROM [support].[Tickets] t
    WHERE (t.[TicketNumber] = @TicketNumber OR t.[Id] = @TicketId)
      AND (@UserId IS NULL OR t.[UserId] = @UserId)
      AND (@RequesterType IS NULL OR t.[RequesterType] = @RequesterType);

    SELECT t.[Id], t.[TicketNumber], t.[UserId], t.[RequesterType], t.[RequesterName], t.[RequesterMobile], t.[RequesterEmail],
           t.[SellerId], t.[SellerName], t.[OrderId], t.[OrderNumber], t.[SubOrderNumber], t.[Category], t.[Subject], t.[Status],
           t.[Priority], t.[AssignedToUserId], t.[AssignedToName], t.[MessageCount], t.[LastMessageAt], t.[LastReplyBy],
           t.[FirstResponseAt], t.[ResolvedAt], t.[ClosedAt], t.[CreatedAt], t.[UpdatedAt], t.[RowVer]
    FROM [support].[Tickets] t
    WHERE t.[Id] = @Id;

    SELECT m.[Id], m.[AuthorUserId], m.[AuthorRole], m.[AuthorName], m.[Body], m.[IsInternal], m.[CreatedAt]
    FROM [support].[TicketMessages] m
    WHERE m.[TicketId] = @Id AND (@IncludeInternal = 1 OR m.[IsInternal] = 0)
    ORDER BY m.[Id];

    SELECT a.[Id], a.[MessageId], a.[FileKey], a.[FileName], a.[ContentType], a.[SizeBytes]
    FROM [support].[TicketAttachments] a
    JOIN [support].[TicketMessages] m ON m.[Id] = a.[MessageId]
    WHERE a.[TicketId] = @Id AND (@IncludeInternal = 1 OR m.[IsInternal] = 0)
    ORDER BY a.[Id];
END
GO
