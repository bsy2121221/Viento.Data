-- What shipping and invoicing need about a seller: the legal name and tax ids printed on GST invoices, the contact
-- numbers, and the registered, pickup and return addresses (with state code and GST state code).
-- Results: 1 seller, 2 addresses (Type 1 = Registered, 2 = Pickup, 3 = Return).
-- Reads identity.Users (owner mobile) and people.Addresses / people.States (display, see README).
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_GetShippingProfile]
    @SellerId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT s.[Id] AS [SellerId], s.[SellerCode], s.[StoreName], s.[Slug], s.[SupportEmail], s.[SupportPhone], s.[IsOfficialStore],
           u.[MobileE164] AS [OwnerMobileE164], b.[LegalName], b.[Gstin], b.[Pan], b.[EnrolmentId]
    FROM [sellers].[Sellers] s
    JOIN [identity].[Users] u ON u.[Id] = s.[OwnerUserId]
    LEFT JOIN [sellers].[SellerBusinessDetails] b ON b.[SellerId] = s.[Id]
    WHERE s.[Id] = @SellerId;

    SELECT sa.[Type], sa.[ContactName], sa.[ContactMobile], a.[Line1], a.[Line2], a.[Landmark], a.[City], a.[Pincode],
           st.[Name] AS [StateName], st.[Code] AS [StateCode], st.[GstStateCode]
    FROM [sellers].[SellerAddresses] sa
    JOIN [people].[Addresses] a ON a.[Id] = sa.[AddressId]
    JOIN [people].[States] st ON st.[Id] = a.[StateId]
    WHERE sa.[SellerId] = @SellerId AND sa.[IsDeleted] = 0
    ORDER BY sa.[Type];
END
GO
