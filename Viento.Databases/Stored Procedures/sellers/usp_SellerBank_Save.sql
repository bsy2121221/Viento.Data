-- Saves the payout bank account (step 5). The previous primary account is soft-deleted, not overwritten.
-- @AccountNoEncrypted is produced by the API; the plain account number never reaches the database.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerBank_Save]
    @SellerId           BIGINT,
    @HolderName         NVARCHAR (150),
    @AccountNoEncrypted VARCHAR (1000),
    @AccountNoLast4     CHAR (4),
    @AccountNoHash      CHAR (64),
    @Ifsc               CHAR (11),
    @BankName           NVARCHAR (100) = NULL,
    @AccountType        TINYINT        = 1,
    @UpdatedBy          BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF NULLIF(LTRIM(RTRIM(@HolderName)), N'') IS NULL
        THROW 54400, N'Sellers.HolderNameRequired|Enter the account holder name as printed on the cheque / passbook.', 1;

    IF @AccountType NOT IN (1, 2)
        THROW 54400, N'Sellers.InvalidAccountType|Select savings or current account.', 1;

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    IF EXISTS (SELECT 1 FROM [sellers].[SellerBankAccounts] WHERE [AccountNoHash] = @AccountNoHash AND [IsDeleted] = 0 AND [SellerId] <> @SellerId)
        THROW 54409, N'Sellers.BankAccountInUse|This bank account is already linked to another seller account.', 1;

    UPDATE [sellers].[SellerBankAccounts]
    SET [IsPrimary] = 0, [IsDeleted] = 1, [DeletedAt] = @Now, [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
    WHERE [SellerId] = @SellerId AND [IsDeleted] = 0;

    INSERT INTO [sellers].[SellerBankAccounts]
        ([SellerId], [HolderName], [AccountNoEncrypted], [AccountNoLast4], [AccountNoHash], [Ifsc], [BankName], [AccountType],
         [IsVerified], [IsPrimary], [CreatedAt], [CreatedBy])
    VALUES
        (@SellerId, LTRIM(RTRIM(@HolderName)), @AccountNoEncrypted, @AccountNoLast4, @AccountNoHash, UPPER(@Ifsc),
         NULLIF(LTRIM(RTRIM(@BankName)), N''), @AccountType, 0, 1, @Now, @UpdatedBy);

    EXEC [sellers].[usp_SellerStep_Mark] @SellerId = @SellerId, @Step = 5;

    UPDATE [sellers].[Sellers] SET [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy WHERE [Id] = @SellerId;

    COMMIT;
END
GO
