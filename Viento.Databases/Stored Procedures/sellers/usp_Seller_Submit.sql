-- Seller submits (or resubmits after "action required") the application for review.
-- All 8 steps must be complete. Returns the status change.
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_Submit]
    @SellerId BIGINT,
    @UserId   BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT, @Missing NVARCHAR (500), @Message NVARCHAR (800);

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    SELECT @From = [Status] FROM [sellers].[Sellers] WHERE [Id] = @SellerId;

    -- Recompute the documents step first, in case the required set changed since the last upload.
    EXEC [sellers].[usp_SellerDocuments_RefreshStep] @SellerId = @SellerId;

    SELECT @Missing = STRING_AGG(n.[Name], N', ') WITHIN GROUP (ORDER BY n.[Step])
    FROM (VALUES
        (1, N'mobile verification'), (2, N'personal details'), (3, N'business details'), (4, N'pickup address'),
        (5, N'bank account'), (6, N'store profile'), (7, N'documents'), (8, N'seller agreement')
    ) AS n ([Step], [Name])
    WHERE NOT EXISTS (SELECT 1 FROM [sellers].[SellerOnboardingSteps] s WHERE s.[SellerId] = @SellerId AND s.[Step] = n.[Step]);

    IF @Missing IS NOT NULL
    BEGIN
        SET @Message = CONCAT(N'Sellers.IncompleteOnboarding|Complete these steps before submitting: ', @Missing, N'.');
        THROW 54400, @Message, 1;
    END

    UPDATE [sellers].[Sellers]
    SET [Status] = 2, [SubmittedAt] = @Now, [ReviewNote] = NULL, [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    WHERE [Id] = @SellerId;

    INSERT INTO [sellers].[SellerStatusHistory] ([SellerId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@SellerId, @From, 2, CASE WHEN @From = 4 THEN N'Resubmitted after changes.' ELSE N'Application submitted.' END, @UserId, @Now);

    COMMIT;

    SELECT @From AS [FromStatus], CAST(2 AS TINYINT) AS [ToStatus];
END
GO
