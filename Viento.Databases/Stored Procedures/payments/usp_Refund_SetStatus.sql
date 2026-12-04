-- Updates a refund after a gateway call, a refund webhook, or the admin recording a bank transfer.
-- @AllowedFrom (optional) lists the statuses the change is allowed from. Completing a refund twice does nothing.
-- BecameCompleted = 1 only on the call that completed it (the API then records the refund on the order, once).
-- @CountAttempt adds one to Attempts (gateway calls). Result: Id, FromStatus, ToStatus, BecameCompleted.
CREATE OR ALTER PROCEDURE [payments].[usp_Refund_SetStatus]
    @Id              BIGINT,
    @Status          TINYINT,
    @AllowedFrom     VARCHAR (20)   = NULL,
    @GatewayRefundId VARCHAR (64)   = NULL,
    @UtrNumber       VARCHAR (40)   = NULL,
    @LastError       NVARCHAR (500) = NULL,
    @CountAttempt    BIT            = 0,
    @ByUserId        BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT;

    IF @Status NOT BETWEEN 1 AND 5
        THROW 58400, N'Payments.InvalidRefundStatus|Unsupported refund status.', 1;

    BEGIN TRAN;

    SELECT @From = [Status] FROM [payments].[Refunds] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id;
    IF @From IS NULL
        THROW 58404, N'Payments.RefundNotFound|Refund not found.', 1;

    IF @From = 3 OR (@From = 5 AND @Status <> 5)
    BEGIN
        COMMIT;
        SELECT @Id AS [Id], @From AS [FromStatus], @From AS [ToStatus], CAST(0 AS BIT) AS [BecameCompleted];
        RETURN;
    END

    IF @AllowedFrom IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM STRING_SPLIT(@AllowedFrom, ',') WHERE TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT) = @From)
        THROW 58409, N'Payments.RefundStatus|This refund cannot be changed in its current status.', 1;

    UPDATE [payments].[Refunds]
    SET [Status] = @Status,
        [GatewayRefundId] = ISNULL(@GatewayRefundId, [GatewayRefundId]),
        [UtrNumber] = ISNULL(@UtrNumber, [UtrNumber]),
        [LastError] = CASE WHEN @Status = 4 THEN @LastError WHEN @Status = 3 THEN NULL ELSE ISNULL(@LastError, [LastError]) END,
        [Attempts] = [Attempts] + CASE WHEN @CountAttempt = 1 THEN 1 ELSE 0 END,
        [ProcessedAt] = CASE WHEN @Status IN (2, 3) AND [ProcessedAt] IS NULL THEN @Now ELSE [ProcessedAt] END,
        [CompletedAt] = CASE WHEN @Status = 3 THEN @Now ELSE [CompletedAt] END,
        [UpdatedAt] = @Now,
        [UpdatedBy] = @ByUserId
    WHERE [Id] = @Id;

    COMMIT;

    SELECT @Id AS [Id], @From AS [FromStatus], @Status AS [ToStatus], CAST(CASE WHEN @Status = 3 THEN 1 ELSE 0 END AS BIT) AS [BecameCompleted];
END
GO
