-- A user's in-app notifications, newest first. @UnreadOnly = 1 for the unread tab.
-- Results: 1 rows, 2 TotalCount, 3 UnreadCount (all unread, whatever the filter).
CREATE OR ALTER PROCEDURE [notifications].[usp_Notification_List]
    @UserId     BIGINT,
    @UnreadOnly BIT          = 0,
    @Category   VARCHAR (20) = NULL,
    @PageNumber INT          = 1,
    @PageSize   INT          = 20,
    @SortBy     VARCHAR (20) = NULL,
    @SortDir    VARCHAR (4)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Id], [TemplateCode], [Category], [Title], [Body], [Link], [ReadAt], [CreatedAt]
    FROM [notifications].[Notifications]
    WHERE [UserId] = @UserId
      AND (@UnreadOnly = 0 OR [ReadAt] IS NULL)
      AND (@Category IS NULL OR [Category] = @Category)
    ORDER BY [Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [notifications].[Notifications]
    WHERE [UserId] = @UserId
      AND (@UnreadOnly = 0 OR [ReadAt] IS NULL)
      AND (@Category IS NULL OR [Category] = @Category);

    SELECT COUNT(*) AS [UnreadCount]
    FROM [notifications].[Notifications]
    WHERE [UserId] = @UserId AND [ReadAt] IS NULL;
END
GO
