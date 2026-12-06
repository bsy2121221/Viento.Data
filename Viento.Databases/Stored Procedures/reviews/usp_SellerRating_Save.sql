-- Saves (or changes) the buyer's rating of the seller for one delivered seller order. The API has checked that the
-- seller order is the buyer's and delivered (ordering.usp_SellerOrder_GetForRating).
-- Returns the seller's new average and count; the API writes the average to sellers.Sellers (sellers.usp_Seller_SetRating).
CREATE OR ALTER PROCEDURE [reviews].[usp_SellerRating_Save]
    @SellerOrderId BIGINT,
    @SellerId      BIGINT,
    @UserId        BIGINT,
    @Rating        TINYINT,
    @Comment       NVARCHAR (500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Rating NOT BETWEEN 1 AND 5
        THROW 61400, N'Reviews.InvalidRating|Choose a rating from 1 to 5 stars.', 1;
    SET @Comment = NULLIF(LTRIM(RTRIM(@Comment)), N'');

    BEGIN TRAN;

    DECLARE @OwnerId BIGINT;
    SELECT @OwnerId = [UserId] FROM [reviews].[SellerRatings] WITH (UPDLOCK, HOLDLOCK) WHERE [SellerOrderId] = @SellerOrderId;

    IF @OwnerId IS NULL
        INSERT INTO [reviews].[SellerRatings] ([SellerOrderId], [SellerId], [UserId], [Rating], [Comment])
        VALUES (@SellerOrderId, @SellerId, @UserId, @Rating, @Comment);
    ELSE IF @OwnerId <> @UserId
        THROW 61404, N'Reviews.NotFound|Order not found.', 1;
    ELSE
        UPDATE [reviews].[SellerRatings]
        SET [Rating] = @Rating, [Comment] = @Comment, [UpdatedAt] = SYSUTCDATETIME()
        WHERE [SellerOrderId] = @SellerOrderId;

    COMMIT;

    SELECT @SellerId AS [SellerId],
           CAST(ROUND(AVG(CAST([Rating] AS DECIMAL (5, 2))), 2) AS DECIMAL (3, 2)) AS [AvgRating],
           COUNT(*) AS [RatingCount]
    FROM [reviews].[SellerRatings]
    WHERE [SellerId] = @SellerId;
END
GO
