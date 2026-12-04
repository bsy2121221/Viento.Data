-- Gateway refunds (Method 1) the background job should work on: new ones (Pending), failed ones that may be retried
-- (fewer than @MaxAttempts, last try more than @RetryAfterSeconds ago), and ones the gateway accepted more than
-- @CheckAfterMinutes ago without a final answer (status check).
CREATE OR ALTER PROCEDURE [payments].[usp_Refund_ListDue]
    @MaxAttempts       INT = 5,
    @RetryAfterSeconds INT = 300,
    @CheckAfterMinutes INT = 30,
    @Top               INT = 25
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    SELECT TOP (@Top) r.[Id]
    FROM [payments].[Refunds] r
    WHERE r.[Method] = 1
      AND (r.[Status] = 1
           OR (r.[Status] = 4 AND r.[Attempts] < @MaxAttempts AND ISNULL(r.[UpdatedAt], r.[CreatedAt]) < DATEADD(SECOND, -@RetryAfterSeconds, @Now))
           OR (r.[Status] = 2 AND ISNULL(r.[UpdatedAt], r.[CreatedAt]) < DATEADD(MINUTE, -@CheckAfterMinutes, @Now)))
    ORDER BY r.[CreatedAt];
END
GO
