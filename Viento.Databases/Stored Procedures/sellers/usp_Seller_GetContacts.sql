-- Who to notify for each seller (new order alerts): store name, owner mobile and email.
-- Reads identity.Users and people.Persons for the contact details (display/notification read, see README).
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_GetContacts]
    @SellerIds [catalog].[IdListTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;

    SELECT s.[Id] AS [SellerId], s.[SellerCode], s.[StoreName], s.[Slug],
           u.[MobileE164] AS [OwnerMobileE164],
           COALESCE(s.[SupportEmail], p.[Email], u.[Email]) AS [Email],
           p.[FirstName] AS [OwnerFirstName]
    FROM @SellerIds i
    JOIN [sellers].[Sellers] s ON s.[Id] = i.[Id]
    JOIN [identity].[Users] u ON u.[Id] = s.[OwnerUserId]
    LEFT JOIN [people].[Persons] p ON p.[Id] = u.[PersonId]
    ORDER BY i.[Ordinal];
END
GO
