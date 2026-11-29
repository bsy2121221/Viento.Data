-- Marks the Personal details step (2) complete. The details themselves are saved in people.Persons by
-- people.usp_Person_UpdateBasic in the same unit of work, so a seller that cannot be edited rolls both back.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerPersonal_Complete]
    @SellerId  BIGINT,
    @UpdatedBy BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;
    EXEC [sellers].[usp_SellerStep_Mark] @SellerId = @SellerId, @Step = 2;

    UPDATE [sellers].[Sellers] SET [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UpdatedBy WHERE [Id] = @SellerId;

    COMMIT;
END
GO
