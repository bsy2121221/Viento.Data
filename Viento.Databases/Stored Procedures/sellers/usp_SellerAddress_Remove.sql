-- Removes the seller's address of one type (e.g. the return address when "same as pickup" is chosen).
-- Removing the pickup address re-opens step 4.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerAddress_Remove]
    @SellerId  BIGINT,
    @Type      TINYINT,
    @UpdatedBy BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    UPDATE [sellers].[SellerAddresses]
    SET [IsDeleted] = 1, [DeletedAt] = @Now, [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
    WHERE [SellerId] = @SellerId AND [Type] = @Type AND [IsDeleted] = 0;

    IF @Type = 2
        EXEC [sellers].[usp_SellerStep_Mark] @SellerId = @SellerId, @Step = 4, @Done = 0;

    COMMIT;
END
GO
