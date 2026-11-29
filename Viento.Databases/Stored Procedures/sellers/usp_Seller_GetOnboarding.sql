-- Everything saved for one seller's onboarding, for the seller wizard and the admin review screen.
-- The caller decides which seller (seller endpoints pass the seller of the signed-in user, never a client id).
-- Reads people/identity only for display (owner name, address text); it never writes outside [sellers].
-- Result sets:
--   1) seller + owner   2) business details   3) addresses   4) primary bank account (masked)
--   5) documents        6) completed steps    7) categories  8) latest agreement   9) status history
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_GetOnboarding]
    @SellerId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        s.[Id], s.[SellerCode], s.[OwnerUserId], s.[StoreName], s.[Slug], s.[LogoUrl], s.[BannerUrl], s.[Description],
        s.[SupportEmail], s.[SupportPhone], s.[Status], s.[IsOfficialStore], s.[ReviewNote], s.[SubmittedAt],
        s.[ApprovedAt], s.[CreatedAt], s.[UpdatedAt], s.[RowVer],
        u.[MobileE164] AS [OwnerMobile], u.[PersonId] AS [OwnerPersonId],
        p.[FirstName] AS [OwnerFirstName], p.[LastName] AS [OwnerLastName], p.[Email] AS [OwnerEmail]
    FROM [sellers].[Sellers] s
    JOIN [identity].[Users] u ON u.[Id] = s.[OwnerUserId]
    LEFT JOIN [people].[Persons] p ON p.[Id] = u.[PersonId]
    WHERE s.[Id] = @SellerId;

    SELECT [BusinessType], [LegalName], [Gstin], [Pan], [EnrolmentId], [UpdatedAt], [RowVer]
    FROM [sellers].[SellerBusinessDetails]
    WHERE [SellerId] = @SellerId;

    SELECT
        sa.[Id], sa.[Type], sa.[AddressId], sa.[ContactName], sa.[ContactMobile],
        a.[Line1], a.[Line2], a.[Landmark], a.[City], a.[StateId], st.[Name] AS [StateName], st.[Code] AS [StateCode], a.[Pincode]
    FROM [sellers].[SellerAddresses] sa
    JOIN [people].[Addresses] a ON a.[Id] = sa.[AddressId]
    JOIN [people].[States] st ON st.[Id] = a.[StateId]
    WHERE sa.[SellerId] = @SellerId AND sa.[IsDeleted] = 0
    ORDER BY sa.[Type];

    SELECT [Id], [HolderName], [AccountNoLast4], [Ifsc], [BankName], [AccountType], [IsVerified], [CreatedAt]
    FROM [sellers].[SellerBankAccounts]
    WHERE [SellerId] = @SellerId AND [IsPrimary] = 1 AND [IsDeleted] = 0;

    SELECT [Id], [DocType], [FileName], [ContentType], [SizeBytes], [Status], [ReviewNote], [ReviewedAt], [CreatedAt]
    FROM [sellers].[SellerDocuments]
    WHERE [SellerId] = @SellerId AND [IsDeleted] = 0
    ORDER BY [DocType];

    SELECT [Step], [CompletedAt]
    FROM [sellers].[SellerOnboardingSteps]
    WHERE [SellerId] = @SellerId
    ORDER BY [Step];

    SELECT [CategorySlug]
    FROM [sellers].[SellerCategories]
    WHERE [SellerId] = @SellerId
    ORDER BY [CategorySlug];

    SELECT TOP (1) [TermsVersion], [AcceptedAt]
    FROM [sellers].[SellerAgreements]
    WHERE [SellerId] = @SellerId
    ORDER BY [AcceptedAt] DESC;

    SELECT
        h.[Id], h.[FromStatus], h.[ToStatus], h.[Reason], h.[ByUserId], h.[At],
        NULLIF(LTRIM(RTRIM(CONCAT(p.[FirstName], N' ', p.[LastName]))), N'') AS [ByName],
        CAST(CASE WHEN h.[ByUserId] = s.[OwnerUserId] THEN 1 ELSE 0 END AS BIT) AS [BySeller]
    FROM [sellers].[SellerStatusHistory] h
    JOIN [sellers].[Sellers] s ON s.[Id] = h.[SellerId]
    LEFT JOIN [identity].[Users] u ON u.[Id] = h.[ByUserId]
    LEFT JOIN [people].[Persons] p ON p.[Id] = u.[PersonId]
    WHERE h.[SellerId] = @SellerId
    ORDER BY h.[At] DESC, h.[Id] DESC;
END
GO
