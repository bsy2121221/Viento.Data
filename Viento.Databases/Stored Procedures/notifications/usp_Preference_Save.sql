-- Saves one category's SMS / email / WhatsApp switches for a user (insert or update).
-- @WhatsAppEnabled NULL keeps the saved value (on for a new row), so an older API build that does not send it still works.
CREATE OR ALTER PROCEDURE [notifications].[usp_Preference_Save]
    @UserId          BIGINT,
    @Category        VARCHAR (20),
    @SmsEnabled      BIT,
    @EmailEnabled    BIT,
    @WhatsAppEnabled BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Category NOT IN ('orders', 'returns', 'reviews', 'support', 'account', 'offers')
        THROW 63400, N'Notifications.InvalidCategory|Unknown notification category.', 1;

    BEGIN TRAN;

    UPDATE [notifications].[UserNotificationPreferences] WITH (UPDLOCK, HOLDLOCK)
    SET [SmsEnabled] = @SmsEnabled, [EmailEnabled] = @EmailEnabled, [WhatsAppEnabled] = ISNULL(@WhatsAppEnabled, [WhatsAppEnabled]),
        [UpdatedAt] = SYSUTCDATETIME()
    WHERE [UserId] = @UserId AND [Category] = @Category;

    IF @@ROWCOUNT = 0
        INSERT INTO [notifications].[UserNotificationPreferences] ([UserId], [Category], [SmsEnabled], [EmailEnabled], [WhatsAppEnabled])
        VALUES (@UserId, @Category, @SmsEnabled, @EmailEnabled, ISNULL(@WhatsAppEnabled, 1));

    COMMIT;
END
GO
