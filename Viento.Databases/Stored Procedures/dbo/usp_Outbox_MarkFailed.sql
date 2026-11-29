-- Records a failure. Retries with exponential backoff (1, 2, 4, 8 ... minutes, max ~8.5 hours)
-- until @MaxAttempts is reached, then marks the message Failed (3) for manual review.
CREATE OR ALTER PROCEDURE [dbo].[usp_Outbox_MarkFailed]
    @Id          BIGINT,
    @Error       NVARCHAR (2000),
    @MaxAttempts INT = 5
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [dbo].[OutboxMessages]
    SET [Status]        = CASE WHEN [Attempts] >= @MaxAttempts THEN 3 ELSE 0 END,
        [LastError]     = @Error,
        [LockedUntil]   = NULL,
        [NextAttemptAt] = DATEADD(MINUTE, POWER(2, CASE WHEN [Attempts] > 9 THEN 9 ELSE [Attempts] - 1 END), SYSUTCDATETIME())
    WHERE [Id] = @Id;
END
GO
