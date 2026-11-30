-- Marks a webhook event as processed, with a short result for support ("order VN2611300001 placed", "ignored" ...).
CREATE OR ALTER PROCEDURE [payments].[usp_Webhook_MarkProcessed]
    @Id     BIGINT,
    @Result NVARCHAR (500)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [payments].[WebhookEvents]
    SET [ProcessedAt] = SYSUTCDATETIME(), [Result] = LEFT(@Result, 500)
    WHERE [Id] = @Id;
END
GO
