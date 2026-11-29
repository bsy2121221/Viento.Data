-- Internal helper: throws unless the seller can still change onboarding data (Draft or ActionRequired).
-- Call it inside the caller's transaction; the UPDLOCK keeps a parallel submit from slipping in between.
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_AssertEditable]
    @SellerId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Status TINYINT = (SELECT [Status] FROM [sellers].[Sellers] WITH (UPDLOCK, ROWLOCK) WHERE [Id] = @SellerId);

    IF @Status IS NULL
        THROW 54404, N'Sellers.NotFound|Seller account not found.', 1;

    IF @Status IN (2, 3)
        THROW 54409, N'Sellers.NotEditable|Your application is with our team for review, so it cannot be changed right now.', 1;

    IF @Status = 5
        THROW 54409, N'Sellers.NotEditable|Your seller account is approved. These details can no longer be changed from onboarding.', 1;

    IF @Status IN (6, 7)
        THROW 54409, N'Sellers.NotEditable|This seller account is closed for changes. Please contact seller support.', 1;
END
GO
