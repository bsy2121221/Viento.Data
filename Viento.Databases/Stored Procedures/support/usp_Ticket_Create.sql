-- Raises a ticket with its first message (and attachments) in one transaction.
-- The API has already checked the order belongs to the requester and saved the files to private storage.
-- A requester may have at most @MaxOpen tickets that are not resolved or closed (per requester type).
-- Returns the new ticket's Id, TicketNumber and first MessageId.
CREATE OR ALTER PROCEDURE [support].[usp_Ticket_Create]
    @UserId          BIGINT,
    @RequesterType   TINYINT,
    @RequesterName   NVARCHAR (150),
    @RequesterMobile VARCHAR (16)    = NULL,
    @RequesterEmail  NVARCHAR (254)  = NULL,
    @SellerId        BIGINT          = NULL,
    @SellerName      NVARCHAR (150)  = NULL,
    @OrderId         BIGINT          = NULL,
    @OrderNumber     VARCHAR (16)    = NULL,
    @SubOrderNumber  VARCHAR (24)    = NULL,
    @Category        VARCHAR (20),
    @Subject         NVARCHAR (200),
    @Priority        TINYINT         = 2,
    @Body            NVARCHAR (4000),
    @Attachments     [support].[TicketAttachmentTvp] READONLY,
    @MaxOpen         INT             = 10
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @TicketId BIGINT, @MessageId BIGINT, @Number VARCHAR (16);

    IF NULLIF(LTRIM(RTRIM(@Subject)), N'') IS NULL OR NULLIF(LTRIM(RTRIM(@Body)), N'') IS NULL
        THROW 65400, N'Support.MessageRequired|Enter a subject and describe the problem.', 1;

    BEGIN TRAN;

    IF (SELECT COUNT(*) FROM [support].[Tickets] WITH (UPDLOCK, HOLDLOCK)
        WHERE [UserId] = @UserId AND [RequesterType] = @RequesterType AND [Status] < 4) >= @MaxOpen
        THROW 65409, N'Support.TooManyOpenTickets|You already have several open tickets. Please continue in one of them, or wait until they are resolved.', 1;

    INSERT INTO [support].[Tickets]
        ([TicketNumber], [UserId], [RequesterType], [RequesterName], [RequesterMobile], [RequesterEmail], [SellerId], [SellerName],
         [OrderId], [OrderNumber], [SubOrderNumber], [Category], [Subject], [Status], [Priority], [MessageCount], [LastMessageAt],
         [LastReplyBy], [CreatedAt], [CreatedBy])
    VALUES
        (CONCAT('~', LEFT(REPLACE(CONVERT(VARCHAR (36), NEWID()), '-', ''), 15)), @UserId, @RequesterType, @RequesterName,
         @RequesterMobile, @RequesterEmail, @SellerId, @SellerName, @OrderId, @OrderNumber, @SubOrderNumber, @Category,
         LTRIM(RTRIM(@Subject)), 1, @Priority, 1, @Now, 1, @Now, @UserId);
    SET @TicketId = SCOPE_IDENTITY();

    -- TK + yyMM (India time) + 6-digit number from the id.
    SET @Number = CONCAT('TK', FORMAT(DATEADD(MINUTE, 330, @Now), 'yyMM'), RIGHT(CONCAT('000000', @TicketId), 6));
    UPDATE [support].[Tickets] SET [TicketNumber] = @Number WHERE [Id] = @TicketId;

    INSERT INTO [support].[TicketMessages] ([TicketId], [AuthorUserId], [AuthorRole], [AuthorName], [Body], [IsInternal], [CreatedAt])
    VALUES (@TicketId, @UserId, 1, @RequesterName, @Body, 0, @Now);
    SET @MessageId = SCOPE_IDENTITY();

    INSERT INTO [support].[TicketAttachments] ([TicketId], [MessageId], [FileKey], [FileName], [ContentType], [SizeBytes], [CreatedAt])
    SELECT @TicketId, @MessageId, a.[FileKey], a.[FileName], a.[ContentType], a.[SizeBytes], @Now
    FROM @Attachments a
    ORDER BY a.[SortOrder];

    COMMIT;

    SELECT @TicketId AS [TicketId], @Number AS [TicketNumber], @MessageId AS [MessageId];
END
GO
