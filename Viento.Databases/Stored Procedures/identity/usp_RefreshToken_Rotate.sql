-- Exchanges a refresh token for a new one (rotation).
--   Result: 0 = Ok, 1 = Not found, 2 = Expired, 3 = Re-used after rotation (all of the user's sessions are revoked),
--           4 = Revoked (signed out, or already revoked after a detected re-use)
-- Grace window: if the token was rotated less than @GraceSeconds ago (two browser tabs refreshing at the
-- same moment), a new token is issued instead of treating it as theft.
-- Returns a status instead of THROW so the "revoke all" on re-use is not rolled back.
CREATE OR ALTER PROCEDURE [identity].[usp_RefreshToken_Rotate]
    @TokenHash    CHAR (64),
    @NewTokenHash CHAR (64),
    @NewExpiresAt DATETIME2 (3),
    @DeviceInfo   NVARCHAR (256) = NULL,
    @IpHash       CHAR (64)      = NULL,
    @GraceSeconds INT            = 20
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Id BIGINT, @UserId BIGINT, @ExpiresAt DATETIME2 (3), @RevokedAt DATETIME2 (3), @RevokedReason VARCHAR (30);
    DECLARE @Result TINYINT;

    BEGIN TRAN;

    SELECT @Id = [Id], @UserId = [UserId], @ExpiresAt = [ExpiresAt], @RevokedAt = [RevokedAt], @RevokedReason = [RevokedReason]
    FROM [identity].[RefreshTokens] WITH (UPDLOCK, ROWLOCK)
    WHERE [TokenHash] = @TokenHash;

    IF @Id IS NULL
        SET @Result = 1;
    ELSE IF @ExpiresAt <= @Now
        SET @Result = 2;
    ELSE IF @RevokedAt IS NOT NULL
    BEGIN
        IF @RevokedReason = 'Rotated' AND DATEDIFF(SECOND, @RevokedAt, @Now) <= @GraceSeconds
        BEGIN
            INSERT INTO [identity].[RefreshTokens] ([UserId], [TokenHash], [ExpiresAt], [DeviceInfo], [IpHash])
            VALUES (@UserId, @NewTokenHash, @NewExpiresAt, LEFT(@DeviceInfo, 256), @IpHash);
            SET @Result = 0;
        END
        ELSE
        BEGIN
            -- A token that was already used is being used again: assume it was stolen.
            IF @RevokedReason = 'Rotated'
            BEGIN
                UPDATE [identity].[RefreshTokens]
                SET [RevokedAt] = @Now, [RevokedReason] = 'ReuseDetected'
                WHERE [UserId] = @UserId AND [RevokedAt] IS NULL;
                SET @Result = 3;
            END
            ELSE
                SET @Result = 4;
        END
    END
    ELSE
    BEGIN
        UPDATE [identity].[RefreshTokens]
        SET [RevokedAt] = @Now, [RevokedReason] = 'Rotated', [ReplacedByHash] = @NewTokenHash
        WHERE [Id] = @Id;

        INSERT INTO [identity].[RefreshTokens] ([UserId], [TokenHash], [ExpiresAt], [DeviceInfo], [IpHash])
        VALUES (@UserId, @NewTokenHash, @NewExpiresAt, LEFT(@DeviceInfo, 256), @IpHash);

        SET @Result = 0;
    END

    COMMIT;

    SELECT @Result AS [Result], CASE WHEN @Result = 0 THEN @UserId END AS [UserId];
END
GO
