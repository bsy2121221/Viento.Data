-- Sets a new password (reset link, or change while signed in). Clears the lockout, rotates the security stamp and,
-- with @RevokeSessions = 1, signs the user out everywhere. @VerifyEmail = 1 (reset link opened) marks the login
-- email verified, since the link proves the person owns it.
CREATE OR ALTER PROCEDURE [identity].[usp_User_SetPassword]
    @UserId         BIGINT,
    @PasswordHash   VARCHAR (100),
    @VerifyEmail    BIT = 0,
    @RevokeSessions BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    UPDATE [identity].[Users]
    SET [PasswordHash]     = @PasswordHash,
        [SecurityStamp]    = NEWID(),
        [FailedLoginCount] = 0,
        [LockoutEndAt]     = NULL,
        [EmailVerifiedAt]  = CASE WHEN @VerifyEmail = 1 AND [Email] IS NOT NULL THEN ISNULL([EmailVerifiedAt], @Now) ELSE [EmailVerifiedAt] END,
        [UpdatedAt]        = @Now,
        [UpdatedBy]        = @UserId
    WHERE [Id] = @UserId;

    IF @@ROWCOUNT = 0
    BEGIN
        ROLLBACK;
        THROW 51404, N'Identity.UserNotFound|Account not found.', 1;
    END

    IF @RevokeSessions = 1
        UPDATE [identity].[RefreshTokens]
        SET [RevokedAt] = @Now, [RevokedReason] = 'password-changed'
        WHERE [UserId] = @UserId AND [RevokedAt] IS NULL;

    COMMIT;
END
GO
