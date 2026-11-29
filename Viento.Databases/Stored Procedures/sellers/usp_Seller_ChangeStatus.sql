-- Admin review action. Allowed transitions:
--   Submitted (2)   -> UnderReview (3), ActionRequired (4), Approved (5), Rejected (6)
--   UnderReview (3) -> ActionRequired (4), Approved (5), Rejected (6)
--   Approved (5)    -> Suspended (7)
--   Suspended (7)   -> Approved (5)
-- A reason is required for ActionRequired, Rejected and Suspended; the seller sees it.
-- Approving also approves every document still pending. @RowVer (optional) stops two admins acting at once.
-- Returns the change plus the owner's contact details for the notification.
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_ChangeStatus]
    @SellerId BIGINT,
    @ToStatus TINYINT,
    @Reason   NVARCHAR (1000) = NULL,
    @ByUserId BIGINT,
    @RowVer   BINARY (8)      = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT, @Official BIT, @CurrentRowVer BINARY (8), @Message NVARCHAR (400);

    SET @Reason = NULLIF(LTRIM(RTRIM(@Reason)), N'');

    IF @ToStatus NOT IN (3, 4, 5, 6, 7)
        THROW 54400, N'Sellers.InvalidStatus|This status cannot be set by an admin.', 1;

    IF @ToStatus IN (4, 6, 7) AND @Reason IS NULL
        THROW 54400, N'Sellers.ReasonRequired|Enter a reason. The seller will see it.', 1;

    BEGIN TRAN;

    SELECT @From = [Status], @Official = [IsOfficialStore], @CurrentRowVer = [RowVer]
    FROM [sellers].[Sellers] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @SellerId;

    IF @From IS NULL
        THROW 54404, N'Sellers.NotFound|Seller not found.', 1;

    IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
        THROW 54409, N'Sellers.Concurrency|This seller was changed by someone else. Reload and try again.', 1;

    IF NOT ((@From = 2 AND @ToStatus IN (3, 4, 5, 6))
         OR (@From = 3 AND @ToStatus IN (4, 5, 6))
         OR (@From = 5 AND @ToStatus = 7)
         OR (@From = 7 AND @ToStatus = 5))
    BEGIN
        SET @Message = CONCAT(N'Sellers.InvalidTransition|A seller that is ',
            CHOOSE(@From, N'in draft', N'submitted', N'under review', N'waiting for changes', N'approved', N'rejected', N'suspended'),
            N' cannot be moved to ',
            CHOOSE(@ToStatus, N'draft', N'submitted', N'under review', N'action required', N'approved', N'rejected', N'suspended'), N'.');
        THROW 54409, @Message, 1;
    END

    IF @ToStatus = 7 AND @Official = 1
        THROW 54409, N'Sellers.OfficialStore|The official store cannot be suspended.', 1;

    IF @ToStatus = 5 AND (SELECT COUNT(*) FROM [sellers].[SellerOnboardingSteps] WHERE [SellerId] = @SellerId) < 8
        THROW 54409, N'Sellers.IncompleteOnboarding|This seller has not completed every onboarding step. Ask for changes instead.', 1;

    IF @ToStatus = 5 AND EXISTS (SELECT 1 FROM [sellers].[SellerDocuments] WHERE [SellerId] = @SellerId AND [IsDeleted] = 0 AND [Status] = 3)
        THROW 54409, N'Sellers.DocumentRejected|A document is marked as rejected. Ask the seller for changes instead of approving.', 1;

    UPDATE [sellers].[Sellers]
    SET [Status]     = @ToStatus,
        [ReviewNote] = CASE WHEN @ToStatus IN (4, 6, 7) THEN @Reason ELSE NULL END,
        [ApprovedAt] = CASE WHEN @ToStatus = 5 THEN ISNULL([ApprovedAt], @Now) ELSE [ApprovedAt] END,
        [UpdatedAt]  = @Now,
        [UpdatedBy]  = @ByUserId
    WHERE [Id] = @SellerId;

    IF @ToStatus = 5
        UPDATE [sellers].[SellerDocuments]
        SET [Status] = 2, [ReviewedAt] = @Now, [ReviewedBy] = @ByUserId
        WHERE [SellerId] = @SellerId AND [IsDeleted] = 0 AND [Status] = 1;

    INSERT INTO [sellers].[SellerStatusHistory] ([SellerId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@SellerId, @From, @ToStatus, @Reason, @ByUserId, @Now);

    COMMIT;

    SELECT
        @From AS [FromStatus], @ToStatus AS [ToStatus], s.[OwnerUserId], s.[SellerCode], s.[StoreName],
        u.[MobileE164] AS [OwnerMobile], p.[FirstName] AS [OwnerFirstName], p.[Email] AS [OwnerEmail]
    FROM [sellers].[Sellers] s
    JOIN [identity].[Users] u ON u.[Id] = s.[OwnerUserId]
    LEFT JOIN [people].[Persons] p ON p.[Id] = u.[PersonId]
    WHERE s.[Id] = @SellerId;
END
GO
