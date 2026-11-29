-- Seller summary by exactly one of @SellerId or @OwnerUserId (0 or 1 row).
-- Used for the token's seller id, the approved-seller check and the seller status page.
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_Get]
    @SellerId    BIGINT = NULL,
    @OwnerUserId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        s.[Id], s.[SellerCode], s.[OwnerUserId], s.[StoreName], s.[Slug], s.[LogoUrl], s.[Status], s.[IsOfficialStore],
        s.[ReviewNote], s.[SubmittedAt], s.[ApprovedAt], s.[CreatedAt], s.[UpdatedAt], s.[RowVer],
        (SELECT COUNT(*) FROM [sellers].[SellerOnboardingSteps] st WHERE st.[SellerId] = s.[Id]) AS [CompletedSteps]
    FROM [sellers].[Sellers] s
    WHERE (@SellerId IS NOT NULL AND s.[Id] = @SellerId)
       OR (@SellerId IS NULL AND @OwnerUserId IS NOT NULL AND s.[OwnerUserId] = @OwnerUserId);
END
GO
