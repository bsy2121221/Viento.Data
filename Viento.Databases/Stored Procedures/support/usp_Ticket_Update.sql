-- Changes a ticket's status, priority and/or assignment and records each change as a System message.
-- Status changes are shown to the requester; priority and assignment changes are internal.
-- @AssignToUserId assigns the ticket (with @AssignToName as the display name); @Unassign = 1 clears it.
-- @UserId + @RequesterType restrict the call to the requester's own ticket (the API only lets requesters close).
-- @RowVer (optional) must match the ticket's current row version. A closed ticket cannot change.
-- Result: TicketId, FromStatus, ToStatus, Changed (0 when nothing was different).
CREATE OR ALTER PROCEDURE [support].[usp_Ticket_Update]
    @TicketId       BIGINT,
    @ByUserId       BIGINT,
    @ByName         NVARCHAR (150) = NULL,
    @Status         TINYINT        = NULL,
    @Priority       TINYINT        = NULL,
    @AssignToUserId BIGINT         = NULL,
    @AssignToName   NVARCHAR (150) = NULL,
    @Unassign       BIT            = 0,
    @Note           NVARCHAR (500) = NULL,
    @UserId         BIGINT         = NULL,
    @RequesterType  TINYINT        = NULL,
    @RowVer         BINARY (8)     = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT, @OldPriority TINYINT, @OldAssignee BIGINT, @CurrentRowVer BINARY (8);
    DECLARE @To TINYINT, @NewPriority TINYINT, @NewAssignee BIGINT, @NewAssigneeName NVARCHAR (150);
    DECLARE @Who NVARCHAR (150) = ISNULL(NULLIF(LTRIM(RTRIM(@ByName)), N''), N'VIENTO Support');

    IF @Status IS NOT NULL AND @Status NOT BETWEEN 1 AND 5
        THROW 65400, N'Support.InvalidStatus|Unsupported ticket status.', 1;
    IF @Priority IS NOT NULL AND @Priority NOT BETWEEN 1 AND 4
        THROW 65400, N'Support.InvalidPriority|Choose Low, Normal, High or Urgent.', 1;

    BEGIN TRAN;

    SELECT @From = [Status], @OldPriority = [Priority], @OldAssignee = [AssignedToUserId], @CurrentRowVer = CAST([RowVer] AS BINARY (8)),
           @NewAssigneeName = [AssignedToName]
    FROM [support].[Tickets] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @TicketId
      AND (@UserId IS NULL OR [UserId] = @UserId)
      AND (@RequesterType IS NULL OR [RequesterType] = @RequesterType);

    IF @From IS NULL
        THROW 65404, N'Support.TicketNotFound|Ticket not found.', 1;
    IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
        THROW 65409, N'Support.Concurrency|Someone else has just updated this ticket. Reload it and try again.', 1;

    SET @To = ISNULL(@Status, @From);
    SET @NewPriority = ISNULL(@Priority, @OldPriority);
    SET @NewAssignee = CASE WHEN @Unassign = 1 THEN NULL ELSE ISNULL(@AssignToUserId, @OldAssignee) END;
    IF @Unassign = 1 SET @NewAssigneeName = NULL;
    ELSE IF @AssignToUserId IS NOT NULL SET @NewAssigneeName = @AssignToName;

    IF @To = @From AND @NewPriority = @OldPriority AND ISNULL(@NewAssignee, -1) = ISNULL(@OldAssignee, -1)
    BEGIN
        COMMIT;
        SELECT @TicketId AS [TicketId], @From AS [FromStatus], @To AS [ToStatus], CAST(0 AS BIT) AS [Changed];
        RETURN;
    END

    IF @From = 5
        THROW 65409, N'Support.TicketClosed|This ticket is closed and cannot be changed.', 1;

    UPDATE [support].[Tickets]
    SET [Status] = @To,
        [Priority] = @NewPriority,
        [AssignedToUserId] = @NewAssignee,
        [AssignedToName] = @NewAssigneeName,
        [ResolvedAt] = CASE WHEN @To = 4 AND @From <> 4 THEN @Now WHEN @To < 4 THEN NULL ELSE [ResolvedAt] END,
        [ClosedAt] = CASE WHEN @To = 5 THEN @Now ELSE [ClosedAt] END,
        [UpdatedAt] = @Now,
        [UpdatedBy] = @ByUserId
    WHERE [Id] = @TicketId;

    IF @To <> @From
        INSERT INTO [support].[TicketMessages] ([TicketId], [AuthorUserId], [AuthorRole], [AuthorName], [Body], [IsInternal], [CreatedAt])
        VALUES (@TicketId, @ByUserId, 3, @Who,
                CONCAT(N'Status changed to ', CHOOSE(@To, N'Open', N'In progress', N'Waiting for your reply', N'Resolved', N'Closed'), N'.',
                       CASE WHEN NULLIF(LTRIM(RTRIM(@Note)), N'') IS NOT NULL THEN CONCAT(N' ', LTRIM(RTRIM(@Note))) ELSE N'' END),
                0, @Now);

    IF @NewPriority <> @OldPriority
        INSERT INTO [support].[TicketMessages] ([TicketId], [AuthorUserId], [AuthorRole], [AuthorName], [Body], [IsInternal], [CreatedAt])
        VALUES (@TicketId, @ByUserId, 3, @Who,
                CONCAT(N'Priority changed to ', CHOOSE(@NewPriority, N'Low', N'Normal', N'High', N'Urgent'), N' by ', @Who, N'.'), 1, @Now);

    IF ISNULL(@NewAssignee, -1) <> ISNULL(@OldAssignee, -1)
        INSERT INTO [support].[TicketMessages] ([TicketId], [AuthorUserId], [AuthorRole], [AuthorName], [Body], [IsInternal], [CreatedAt])
        VALUES (@TicketId, @ByUserId, 3, @Who,
                CASE WHEN @NewAssignee IS NULL THEN CONCAT(N'Unassigned by ', @Who, N'.')
                     ELSE CONCAT(N'Assigned to ', ISNULL(@NewAssigneeName, N'an agent'), N' by ', @Who, N'.') END, 1, @Now);

    COMMIT;

    SELECT @TicketId AS [TicketId], @From AS [FromStatus], @To AS [ToStatus], CAST(1 AS BIT) AS [Changed];
END
GO
