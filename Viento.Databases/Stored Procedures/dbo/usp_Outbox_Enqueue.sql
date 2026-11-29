-- Adds an event to the outbox. Call inside the same transaction as the business change.
CREATE OR ALTER PROCEDURE [dbo].[usp_Outbox_Enqueue]
    @MessageId UNIQUEIDENTIFIER,
    @Type      NVARCHAR (200),
    @Payload   NVARCHAR (MAX)
AS
BEGIN
    SET NOCOUNT ON;

    IF NULLIF(LTRIM(RTRIM(@Type)), N'') IS NULL
        THROW 50400, N'Outbox.TypeRequired|Outbox message type is required.', 1;

    IF ISJSON(@Payload) <> 1
        THROW 50400, N'Outbox.InvalidPayload|Outbox payload must be valid JSON.', 1;

    INSERT INTO [dbo].[OutboxMessages] ([MessageId], [Type], [Payload])
    VALUES (@MessageId, @Type, @Payload);
END
GO
