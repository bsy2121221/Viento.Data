-- Stores a webhook whose signature was verified. (Gateway, EventId) is unique: a repeat delivery increments Deliveries.
-- ShouldProcess = 1 for a new event, or a repeat of one that was never processed successfully; 0 for a replay of an
-- event that was already processed (the caller just answers 200).
CREATE OR ALTER PROCEDURE [payments].[usp_Webhook_Record]
    @Gateway   VARCHAR (20),
    @EventId   VARCHAR (100),
    @EventType VARCHAR (60),
    @Payload   NVARCHAR (MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @Id BIGINT, @ProcessedAt DATETIME2 (3);
    SELECT @Id = [Id], @ProcessedAt = [ProcessedAt]
    FROM [payments].[WebhookEvents] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Gateway] = @Gateway AND [EventId] = @EventId;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [payments].[WebhookEvents] ([Gateway], [EventId], [EventType], [Payload]) VALUES (@Gateway, @EventId, @EventType, @Payload);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE [payments].[WebhookEvents] SET [Deliveries] = [Deliveries] + 1 WHERE [Id] = @Id;

    COMMIT;

    SELECT @Id AS [Id], CAST(CASE WHEN @ProcessedAt IS NULL THEN 1 ELSE 0 END AS BIT) AS [ShouldProcess];
END
GO
