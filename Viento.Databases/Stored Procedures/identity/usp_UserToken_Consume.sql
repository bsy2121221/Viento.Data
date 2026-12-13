-- Uses a one-time email link. Returns one row (UserId) when the token exists, has the purpose, is unused, not expired
-- and was sent to the user's current login email; the token is marked used at once, so it never works twice.
-- Email verification (purpose 2) also sets Users.EmailVerifiedAt. No row = invalid or expired link.
CREATE OR ALTER PROCEDURE [identity].[usp_UserToken_Consume]
    @TokenHash CHAR (64),
    @Purpose   TINYINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Used TABLE ([UserId] BIGINT, [Email] NVARCHAR (256));

    BEGIN TRAN;

    UPDATE t
    SET t.[UsedAt] = @Now
    OUTPUT inserted.[UserId], inserted.[Email] INTO @Used
    FROM [identity].[UserTokens] t
    JOIN [identity].[Users] u ON u.[Id] = t.[UserId]
    WHERE t.[TokenHash] = @TokenHash AND t.[Purpose] = @Purpose AND t.[UsedAt] IS NULL AND t.[ExpiresAt] > @Now
      AND u.[Email] = t.[Email] AND u.[Status] = 1;

    IF @Purpose = 2
        UPDATE u
        SET u.[EmailVerifiedAt] = ISNULL(u.[EmailVerifiedAt], @Now), u.[UpdatedAt] = @Now
        FROM [identity].[Users] u
        JOIN @Used x ON x.[UserId] = u.[Id];

    COMMIT;

    SELECT [UserId] FROM @Used;
END
GO
