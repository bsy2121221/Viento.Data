-- Marks one notification (@Id) or all of the user's notifications (@Id NULL) as read. Another user's id changes
-- nothing. Returns the remaining UnreadCount.
CREATE OR ALTER PROCEDURE [notifications].[usp_Notification_MarkRead]
    @UserId BIGINT,
    @Id     BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [notifications].[Notifications]
    SET [ReadAt] = SYSUTCDATETIME()
    WHERE [UserId] = @UserId
      AND [ReadAt] IS NULL
      AND (@Id IS NULL OR [Id] = @Id);

    SELECT COUNT(*) AS [UnreadCount]
    FROM [notifications].[Notifications]
    WHERE [UserId] = @UserId AND [ReadAt] IS NULL;
END
GO
