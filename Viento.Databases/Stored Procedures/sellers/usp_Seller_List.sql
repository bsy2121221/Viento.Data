-- Admin seller queue. Filters: @Status, @Search (store, legal name, seller code, GSTIN, owner name or mobile).
-- @SortBy: submittedAt (default), createdAt, storeName, status. Two result sets: rows, then TotalCount.
-- Reads identity/people for the owner's name and mobile (display only).
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_List]
    @Status     TINYINT       = NULL,
    @Search     NVARCHAR (100) = NULL,
    @PageNumber INT           = 1,
    @PageSize   INT           = 20,
    @SortBy     VARCHAR (30)  = NULL,
    @SortDir    VARCHAR (4)   = 'desc'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Like NVARCHAR (210) = NULL;
    SET @Search = NULLIF(LTRIM(RTRIM(@Search)), N'');
    IF @Search IS NOT NULL
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(@Search, N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    SET @PageNumber = CASE WHEN @PageNumber < 1 THEN 1 ELSE @PageNumber END;
    SET @PageSize = CASE WHEN @PageSize < 1 THEN 20 WHEN @PageSize > 100 THEN 100 ELSE @PageSize END;
    SET @SortBy = ISNULL(@SortBy, 'submittedAt');
    SET @SortDir = CASE WHEN LOWER(@SortDir) = 'asc' THEN 'asc' ELSE 'desc' END;

    DECLARE @Ids TABLE ([Id] BIGINT PRIMARY KEY);

    INSERT INTO @Ids ([Id])
    SELECT s.[Id]
    FROM [sellers].[Sellers] s
    JOIN [identity].[Users] u ON u.[Id] = s.[OwnerUserId]
    LEFT JOIN [people].[Persons] p ON p.[Id] = u.[PersonId]
    LEFT JOIN [sellers].[SellerBusinessDetails] b ON b.[SellerId] = s.[Id]
    WHERE (@Status IS NULL OR s.[Status] = @Status)
      AND (@Like IS NULL
           OR s.[StoreName] LIKE @Like
           OR s.[SellerCode] LIKE @Like
           OR b.[LegalName] LIKE @Like
           OR b.[Gstin] LIKE @Like
           OR u.[MobileE164] LIKE @Like
           OR CONCAT(p.[FirstName], N' ', p.[LastName]) LIKE @Like);

    SELECT
        s.[Id], s.[SellerCode], s.[StoreName], s.[Slug], s.[LogoUrl], s.[Status], s.[IsOfficialStore],
        s.[SubmittedAt], s.[ApprovedAt], s.[CreatedAt], s.[UpdatedAt],
        u.[MobileE164] AS [OwnerMobile],
        NULLIF(LTRIM(RTRIM(CONCAT(p.[FirstName], N' ', p.[LastName]))), N'') AS [OwnerName],
        b.[LegalName], b.[Gstin],
        a.[City], st.[Name] AS [StateName],
        (SELECT COUNT(*) FROM [sellers].[SellerOnboardingSteps] os WHERE os.[SellerId] = s.[Id]) AS [CompletedSteps]
    FROM @Ids i
    JOIN [sellers].[Sellers] s ON s.[Id] = i.[Id]
    JOIN [identity].[Users] u ON u.[Id] = s.[OwnerUserId]
    LEFT JOIN [people].[Persons] p ON p.[Id] = u.[PersonId]
    LEFT JOIN [sellers].[SellerBusinessDetails] b ON b.[SellerId] = s.[Id]
    LEFT JOIN [sellers].[SellerAddresses] sa ON sa.[SellerId] = s.[Id] AND sa.[Type] = 2 AND sa.[IsDeleted] = 0
    LEFT JOIN [people].[Addresses] a ON a.[Id] = sa.[AddressId]
    LEFT JOIN [people].[States] st ON st.[Id] = a.[StateId]
    ORDER BY
        CASE WHEN @SortBy = 'storeName' AND @SortDir = 'asc'  THEN s.[StoreName] END ASC,
        CASE WHEN @SortBy = 'storeName' AND @SortDir = 'desc' THEN s.[StoreName] END DESC,
        CASE WHEN @SortBy = 'status'    AND @SortDir = 'asc'  THEN s.[Status] END ASC,
        CASE WHEN @SortBy = 'status'    AND @SortDir = 'desc' THEN s.[Status] END DESC,
        CASE WHEN @SortBy = 'createdAt' AND @SortDir = 'asc'  THEN s.[CreatedAt] END ASC,
        CASE WHEN @SortBy = 'createdAt' AND @SortDir = 'desc' THEN s.[CreatedAt] END DESC,
        CASE WHEN @SortBy NOT IN ('storeName', 'status', 'createdAt') AND @SortDir = 'asc'  THEN ISNULL(s.[SubmittedAt], s.[CreatedAt]) END ASC,
        CASE WHEN @SortBy NOT IN ('storeName', 'status', 'createdAt') AND @SortDir = 'desc' THEN ISNULL(s.[SubmittedAt], s.[CreatedAt]) END DESC,
        s.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount] FROM @Ids;
END
GO
