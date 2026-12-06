-- Number of unread in-app notifications for the bell badge, plus the newest id (lets the UI tell when to refresh).
CREATE OR ALTER PROCEDURE [notifications].[usp_Notification_UnreadCount]
    @UserId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        (SELECT COUNT(*) FROM [notifications].[Notifications] WHERE [UserId] = @UserId AND [ReadAt] IS NULL) AS [UnreadCount],
        (SELECT MAX([Id]) FROM [notifications].[Notifications] WHERE [UserId] = @UserId) AS [LatestId];
END
GO
