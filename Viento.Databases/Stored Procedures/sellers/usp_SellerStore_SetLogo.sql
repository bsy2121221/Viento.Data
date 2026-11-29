-- Sets the store logo URL (public image). Returns the previous URL so the API can delete the old file.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerStore_SetLogo]
    @SellerId  BIGINT,
    @LogoUrl   NVARCHAR (500) = NULL,
    @UpdatedBy BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Previous NVARCHAR (500);

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    SELECT @Previous = [LogoUrl] FROM [sellers].[Sellers] WHERE [Id] = @SellerId;

    UPDATE [sellers].[Sellers]
    SET [LogoUrl] = NULLIF(@LogoUrl, N''), [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UpdatedBy
    WHERE [Id] = @SellerId;

    COMMIT;

    SELECT @Previous AS [PreviousLogoUrl];
END
GO
