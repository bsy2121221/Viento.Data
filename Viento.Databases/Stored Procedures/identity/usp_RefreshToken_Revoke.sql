-- Sign out: revokes one refresh token (this device), or all active tokens of the user when @AllForUser = 1.
CREATE OR ALTER PROCEDURE [identity].[usp_RefreshToken_Revoke]
    @TokenHash  CHAR (64),
    @AllForUser BIT         = 0,
    @Reason     VARCHAR (30) = 'Logout'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @UserId BIGINT = (SELECT [UserId] FROM [identity].[RefreshTokens] WHERE [TokenHash] = @TokenHash);

    IF @UserId IS NULL RETURN;

    BEGIN TRAN;

    UPDATE [identity].[RefreshTokens]
    SET [RevokedAt] = @Now, [RevokedReason] = @Reason
    WHERE [RevokedAt] IS NULL
      AND ([TokenHash] = @TokenHash OR (@AllForUser = 1 AND [UserId] = @UserId));

    INSERT INTO [identity].[LoginAudit] ([UserId], [Method], [Success], [At])
    VALUES (@UserId, 4, 1, @Now);

    COMMIT;
END
GO
