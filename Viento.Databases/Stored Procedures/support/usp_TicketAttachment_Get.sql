-- One attachment of a ticket, if the viewer may see it. Requester: @UserId + @RequesterType and @IncludeInternal = 0
-- (files on internal notes are not returned). Admin: @UserId NULL and @IncludeInternal = 1.
CREATE OR ALTER PROCEDURE [support].[usp_TicketAttachment_Get]
    @TicketNumber    VARCHAR (16),
    @AttachmentId    BIGINT,
    @UserId          BIGINT  = NULL,
    @RequesterType   TINYINT = NULL,
    @IncludeInternal BIT     = 0
AS
BEGIN
    SET NOCOUNT ON;

    SELECT a.[Id], a.[MessageId], a.[FileKey], a.[FileName], a.[ContentType], a.[SizeBytes]
    FROM [support].[TicketAttachments] a
    JOIN [support].[Tickets] t ON t.[Id] = a.[TicketId]
    JOIN [support].[TicketMessages] m ON m.[Id] = a.[MessageId]
    WHERE a.[Id] = @AttachmentId
      AND t.[TicketNumber] = @TicketNumber
      AND (@UserId IS NULL OR t.[UserId] = @UserId)
      AND (@RequesterType IS NULL OR t.[RequesterType] = @RequesterType)
      AND (@IncludeInternal = 1 OR m.[IsInternal] = 0);
END
GO
