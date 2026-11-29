-- Records acceptance of the seller terms (step 8). Accepting the same version again is a no-op.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerAgreement_Accept]
    @SellerId     BIGINT,
    @TermsVersion VARCHAR (20),
    @AcceptedBy   BIGINT,
    @IpHash       CHAR (64)      = NULL,
    @UserAgent    NVARCHAR (256) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF NULLIF(LTRIM(RTRIM(@TermsVersion)), '') IS NULL
        THROW 54400, N'Sellers.TermsVersionRequired|Terms version is required.', 1;

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    IF NOT EXISTS (SELECT 1 FROM [sellers].[SellerAgreements] WHERE [SellerId] = @SellerId AND [TermsVersion] = @TermsVersion)
        INSERT INTO [sellers].[SellerAgreements] ([SellerId], [TermsVersion], [AcceptedAt], [AcceptedBy], [IpHash], [UserAgent])
        VALUES (@SellerId, @TermsVersion, @Now, @AcceptedBy, @IpHash, LEFT(@UserAgent, 256));

    EXEC [sellers].[usp_SellerStep_Mark] @SellerId = @SellerId, @Step = 8;

    UPDATE [sellers].[Sellers] SET [UpdatedAt] = @Now, [UpdatedBy] = @AcceptedBy WHERE [Id] = @SellerId;

    COMMIT;
END
GO
