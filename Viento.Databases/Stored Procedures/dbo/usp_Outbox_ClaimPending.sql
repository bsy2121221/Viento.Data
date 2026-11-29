-- Claims a batch of due messages for the dispatcher and locks them for @LockSeconds.
-- READPAST lets several API instances run the dispatcher without picking the same rows.
-- A message stuck in Processing (the API crashed mid-way) is picked up again once its lock expires.
CREATE OR ALTER PROCEDURE [dbo].[usp_Outbox_ClaimPending]
    @BatchSize   INT = 20,
    @LockSeconds INT = 60
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    WITH [Due] AS
    (
        SELECT TOP (@BatchSize)
            [Id], [MessageId], [Type], [Payload], [OccurredAt], [Attempts], [Status], [LockedUntil]
        FROM [dbo].[OutboxMessages] WITH (ROWLOCK, UPDLOCK, READPAST)
        WHERE ([Status] = 0 AND [NextAttemptAt] <= @Now)
           OR ([Status] = 1 AND [LockedUntil] < @Now)
        ORDER BY [Id]
    )
    UPDATE [Due]
    SET [Status]      = 1,
        [LockedUntil] = DATEADD(SECOND, @LockSeconds, @Now),
        [Attempts]    = [Attempts] + 1
    OUTPUT
        [inserted].[Id],
        [inserted].[MessageId],
        [inserted].[Type],
        [inserted].[Payload],
        [inserted].[OccurredAt],
        [inserted].[Attempts];
END
GO
