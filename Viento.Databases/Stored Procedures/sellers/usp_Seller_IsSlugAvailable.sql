-- True when no other seller uses @Slug (used by the store profile form while typing).
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_IsSlugAvailable]
    @Slug     VARCHAR (120),
    @SellerId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT CAST(CASE WHEN EXISTS (
        SELECT 1 FROM [sellers].[Sellers] WHERE [Slug] = LOWER(LTRIM(RTRIM(@Slug))) AND (@SellerId IS NULL OR [Id] <> @SellerId)
    ) THEN 0 ELSE 1 END AS BIT) AS [IsAvailable];
END
GO
