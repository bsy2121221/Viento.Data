-- Failed sign-in: writes the audit row and, for a known user, counts the failure.
-- After @MaxFailures failures in a row the account is locked for @LockoutMinutes.
-- Returns the lockout end time (NULL if not locked).
CREATE OR ALTER PROCEDURE [identity].[usp_User_RecordLoginFailure]
    @UserId         BIGINT         = NULL,
    @Identifier     NVARCHAR (256) = NULL,
    @Method         TINYINT,
    @Reason         VARCHAR (50),
    @IpHash         CHAR (64)      = NULL,
    @UserAgent      NVARCHAR (256) = NULL,
    @MaxFailures    TINYINT        = 5,
    @LockoutMinutes INT            = 15
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @LockoutEndAt DATETIME2 (3);

    BEGIN TRAN;

    IF @UserId IS NOT NULL
    BEGIN
        UPDATE [identity].[Users]
        SET [FailedLoginCount] = CASE WHEN [FailedLoginCount] + 1 >= @MaxFailures THEN 0 ELSE [FailedLoginCount] + 1 END,
            [LockoutEndAt]     = CASE WHEN [FailedLoginCount] + 1 >= @MaxFailures THEN DATEADD(MINUTE, @LockoutMinutes, @Now) ELSE [LockoutEndAt] END,
            @LockoutEndAt      = CASE WHEN [FailedLoginCount] + 1 >= @MaxFailures THEN DATEADD(MINUTE, @LockoutMinutes, @Now) ELSE [LockoutEndAt] END
        WHERE [Id] = @UserId;
    END

    INSERT INTO [identity].[LoginAudit] ([UserId], [Identifier], [Method], [Success], [FailureReason], [IpHash], [UserAgent], [At])
    VALUES (@UserId, @Identifier, @Method, 0, @Reason, @IpHash, LEFT(@UserAgent, 256), @Now);

    COMMIT;

    SELECT CASE WHEN @LockoutEndAt > @Now THEN @LockoutEndAt END AS [LockoutEndAt];
END
GO
