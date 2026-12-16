-- A user's saved notification switches. Categories without a row are on (the API fills in the defaults).
CREATE OR ALTER PROCEDURE [notifications].[usp_Preference_List]
    @UserId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Category], [SmsEnabled], [EmailEnabled], [WhatsAppEnabled], [UpdatedAt]
    FROM [notifications].[UserNotificationPreferences]
    WHERE [UserId] = @UserId;
END
GO
