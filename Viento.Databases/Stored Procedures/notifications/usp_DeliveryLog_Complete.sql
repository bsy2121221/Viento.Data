-- Finishes a delivery log row: @Status 1 = Sent, 2 = Failed (with @Error). @Channel 1 = SMS, 2 = email, 4 = WhatsApp.
CREATE OR ALTER PROCEDURE [notifications].[usp_DeliveryLog_Complete]
    @Channel TINYINT,
    @LogId   BIGINT,
    @Status  TINYINT,
    @Error   NVARCHAR (500) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @Status NOT IN (1, 2)
        THROW 63400, N'Notifications.InvalidStatus|A delivery can only finish as Sent or Failed.', 1;

    IF @Channel = 1
        UPDATE [notifications].[SmsLogs]
        SET [Status] = @Status, [Error] = LEFT(@Error, 500), [CompletedAt] = SYSUTCDATETIME()
        WHERE [Id] = @LogId;
    ELSE IF @Channel = 4
        UPDATE [notifications].[WhatsAppLogs]
        SET [Status] = @Status, [Error] = LEFT(@Error, 500), [CompletedAt] = SYSUTCDATETIME()
        WHERE [Id] = @LogId;
    ELSE
        UPDATE [notifications].[EmailLogs]
        SET [Status] = @Status, [Error] = LEFT(@Error, 500), [CompletedAt] = SYSUTCDATETIME()
        WHERE [Id] = @LogId;
END
GO
