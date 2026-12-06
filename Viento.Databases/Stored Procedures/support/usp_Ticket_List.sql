-- Paged tickets. Requester: @UserId + @RequesterType. Admin queue: @UserId NULL plus filters.
-- @Statuses: comma-separated (e.g. '1,2'). @RequesterType also filters the admin queue (customers or sellers).
-- @AssignedToUserId: tickets assigned to that admin; @Unassigned = 1: tickets nobody has picked up.
-- @Search matches the ticket, order or sub-order number and the subject, and for admins also the requester's name,
-- mobile and store name. Sort: lastMessageAt (default), createdAt, priority.
CREATE OR ALTER PROCEDURE [support].[usp_Ticket_List]
    @UserId           BIGINT         = NULL,
    @RequesterType    TINYINT        = NULL,
    @Statuses         VARCHAR (20)   = NULL,
    @Category         VARCHAR (20)   = NULL,
    @Priority         TINYINT        = NULL,
    @AssignedToUserId BIGINT         = NULL,
    @Unassigned       BIT            = 0,
    @Search           NVARCHAR (100) = NULL,
    @PageNumber       INT            = 1,
    @PageSize         INT            = 20,
    @SortBy           VARCHAR (20)   = NULL,
    @SortDir          VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;
    DECLARE @StatusList TABLE ([Status] TINYINT PRIMARY KEY);
    INSERT INTO @StatusList ([Status])
    SELECT DISTINCT TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT)
    FROM STRING_SPLIT(NULLIF(LTRIM(RTRIM(@Statuses)), ''), ',')
    WHERE TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT) IS NOT NULL;
    DECLARE @AnyStatus BIT = CASE WHEN EXISTS (SELECT 1 FROM @StatusList) THEN 0 ELSE 1 END;

    SELECT t.[Id], t.[TicketNumber], t.[RequesterType], t.[RequesterName], t.[RequesterMobile], t.[SellerName], t.[OrderNumber],
           t.[SubOrderNumber], t.[Category], t.[Subject], t.[Status], t.[Priority], t.[AssignedToUserId], t.[AssignedToName],
           t.[MessageCount], t.[LastMessageAt], t.[LastReplyBy], t.[CreatedAt], t.[ResolvedAt], t.[ClosedAt]
    FROM [support].[Tickets] t
    WHERE (@UserId IS NULL OR t.[UserId] = @UserId)
      AND (@RequesterType IS NULL OR t.[RequesterType] = @RequesterType)
      AND (@AnyStatus = 1 OR t.[Status] IN (SELECT [Status] FROM @StatusList))
      AND (@Category IS NULL OR t.[Category] = @Category)
      AND (@Priority IS NULL OR t.[Priority] = @Priority)
      AND (@AssignedToUserId IS NULL OR t.[AssignedToUserId] = @AssignedToUserId)
      AND (@Unassigned = 0 OR t.[AssignedToUserId] IS NULL)
      AND (@Pattern IS NULL OR t.[TicketNumber] LIKE @Pattern OR t.[OrderNumber] LIKE @Pattern OR t.[SubOrderNumber] LIKE @Pattern
           OR t.[Subject] LIKE @Pattern
           OR (@UserId IS NULL AND (t.[RequesterName] LIKE @Pattern OR t.[RequesterMobile] LIKE @Pattern OR t.[SellerName] LIKE @Pattern)))
    ORDER BY
        CASE WHEN @SortBy = 'priority' AND @Desc = 0 THEN t.[Priority] END ASC,
        CASE WHEN @SortBy = 'priority' AND @Desc = 1 THEN t.[Priority] END DESC,
        CASE WHEN @SortBy = 'createdAt' AND @Desc = 0 THEN t.[CreatedAt] END ASC,
        CASE WHEN @SortBy = 'createdAt' AND @Desc = 1 THEN t.[CreatedAt] END DESC,
        CASE WHEN ISNULL(@SortBy, '') NOT IN ('priority', 'createdAt') AND @Desc = 0 THEN t.[LastMessageAt] END ASC,
        CASE WHEN ISNULL(@SortBy, '') NOT IN ('priority', 'createdAt') AND @Desc = 1 THEN t.[LastMessageAt] END DESC,
        t.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [support].[Tickets] t
    WHERE (@UserId IS NULL OR t.[UserId] = @UserId)
      AND (@RequesterType IS NULL OR t.[RequesterType] = @RequesterType)
      AND (@AnyStatus = 1 OR t.[Status] IN (SELECT [Status] FROM @StatusList))
      AND (@Category IS NULL OR t.[Category] = @Category)
      AND (@Priority IS NULL OR t.[Priority] = @Priority)
      AND (@AssignedToUserId IS NULL OR t.[AssignedToUserId] = @AssignedToUserId)
      AND (@Unassigned = 0 OR t.[AssignedToUserId] IS NULL)
      AND (@Pattern IS NULL OR t.[TicketNumber] LIKE @Pattern OR t.[OrderNumber] LIKE @Pattern OR t.[SubOrderNumber] LIKE @Pattern
           OR t.[Subject] LIKE @Pattern
           OR (@UserId IS NULL AND (t.[RequesterName] LIKE @Pattern OR t.[RequesterMobile] LIKE @Pattern OR t.[SellerName] LIKE @Pattern)));
END
GO
