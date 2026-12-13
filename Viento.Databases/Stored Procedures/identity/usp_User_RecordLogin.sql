-- Successful sign-in: updates LastLoginAt, clears failed-attempt counters and writes the audit row.
-- @Method: 1 = Otp, 2 = Password, 3 = Refresh, 5 = Google, 6 = Facebook.
CREATE OR ALTER PROCEDURE [identity].[usp_User_RecordLogin]
    @UserId     BIGINT,
    @Method     TINYINT,
    @Identifier NVARCHAR (256) = NULL,
    @IpHash     CHAR (64)      = NULL,
    @UserAgent  NVARCHAR (256) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    IF @Method IN (1, 2, 5, 6)
        UPDATE [identity].[Users]
        SET [LastLoginAt] = @Now, [FailedLoginCount] = 0, [LockoutEndAt] = NULL
        WHERE [Id] = @UserId;

    INSERT INTO [identity].[LoginAudit] ([UserId], [Identifier], [Method], [Success], [IpHash], [UserAgent], [At])
    VALUES (@UserId, @Identifier, @Method, 1, @IpHash, LEFT(@UserAgent, 256), @Now);

    COMMIT;
END
GO
