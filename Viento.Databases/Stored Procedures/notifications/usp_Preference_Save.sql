-- Saves one category's SMS / email switches for a user (insert or update).
CREATE OR ALTER PROCEDURE [notifications].[usp_Preference_Save]
    @UserId       BIGINT,
    @Category     VARCHAR (20),
    @SmsEnabled   BIT,
    @EmailEnabled BIT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Category NOT IN ('orders', 'returns', 'reviews', 'support', 'account', 'offers')
        THROW 63400, N'Notifications.InvalidCategory|Unknown notification category.', 1;

    BEGIN TRAN;

    UPDATE [notifications].[UserNotificationPreferences] WITH (UPDLOCK, HOLDLOCK)
    SET [SmsEnabled] = @SmsEnabled, [EmailEnabled] = @EmailEnabled, [UpdatedAt] = SYSUTCDATETIME()
    WHERE [UserId] = @UserId AND [Category] = @Category;

    IF @@ROWCOUNT = 0
        INSERT INTO [notifications].[UserNotificationPreferences] ([UserId], [Category], [SmsEnabled], [EmailEnabled])
        VALUES (@UserId, @Category, @SmsEnabled, @EmailEnabled);

    COMMIT;
END
GO
