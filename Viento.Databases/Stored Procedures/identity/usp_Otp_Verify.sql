-- Verifies an OTP and consumes it on success.
-- Returns a status instead of THROW so that a wrong attempt is counted (THROW would roll the count back).
--   Result: 0 = Ok, 1 = Wrong code, 2 = Expired, 3 = Too many attempts, 4 = Not found / already used / replaced
-- @MobileE164 is optional (admin login verifies by request id only); when given it must match.
CREATE OR ALTER PROCEDURE [identity].[usp_Otp_Verify]
    @RequestId  UNIQUEIDENTIFIER,
    @MobileE164 VARCHAR (16) = NULL,
    @Purpose    TINYINT,
    @OtpHash    CHAR (64)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Result TINYINT, @AttemptsLeft INT = 0;
    DECLARE @StoredHash CHAR (64), @ExpiresAt DATETIME2 (3), @Attempts TINYINT, @MaxAttempts TINYINT,
            @ConsumedAt DATETIME2 (3), @SupersededAt DATETIME2 (3), @Mobile VARCHAR (16), @UserId BIGINT;

    BEGIN TRAN;

    SELECT
        @StoredHash   = [OtpHash],
        @ExpiresAt    = [ExpiresAt],
        @Attempts     = [Attempts],
        @MaxAttempts  = [MaxAttempts],
        @ConsumedAt   = [ConsumedAt],
        @SupersededAt = [SupersededAt],
        @Mobile       = [MobileE164],
        @UserId       = [UserId]
    FROM [identity].[OtpRequests] WITH (UPDLOCK, ROWLOCK)
    WHERE [Id] = @RequestId
      AND [Purpose] = @Purpose
      AND (@MobileE164 IS NULL OR [MobileE164] = @MobileE164);

    IF @StoredHash IS NULL OR @ConsumedAt IS NOT NULL OR @SupersededAt IS NOT NULL
        SET @Result = 4;
    ELSE IF @ExpiresAt <= @Now
        SET @Result = 2;
    ELSE IF @Attempts >= @MaxAttempts
        SET @Result = 3;
    ELSE IF @StoredHash <> @OtpHash
    BEGIN
        UPDATE [identity].[OtpRequests] SET [Attempts] = [Attempts] + 1 WHERE [Id] = @RequestId;
        SET @AttemptsLeft = @MaxAttempts - @Attempts - 1;
        SET @Result = CASE WHEN @AttemptsLeft <= 0 THEN 3 ELSE 1 END;
    END
    ELSE
    BEGIN
        UPDATE [identity].[OtpRequests] SET [ConsumedAt] = @Now, [Attempts] = [Attempts] + 1 WHERE [Id] = @RequestId;
        SET @Result = 0;
    END

    COMMIT;

    SELECT
        @Result       AS [Result],
        @AttemptsLeft AS [AttemptsLeft],
        CASE WHEN @Result = 0 THEN @Mobile END AS [MobileE164],
        CASE WHEN @Result = 0 THEN @UserId END AS [UserId];
END
GO
