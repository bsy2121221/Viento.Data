-- Saves the Business details step (3). Formats are validated by the API; the rules that need the
-- database (GSTIN used by another seller, GSTIN/PAN match) are checked here too.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerBusiness_Save]
    @SellerId     BIGINT,
    @BusinessType TINYINT,
    @LegalName    NVARCHAR (200),
    @Gstin        VARCHAR (15) = NULL,
    @Pan          VARCHAR (10),
    @EnrolmentId  VARCHAR (20) = NULL,
    @UpdatedBy    BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    SET @Gstin = NULLIF(UPPER(LTRIM(RTRIM(@Gstin))), '');
    SET @Pan = UPPER(LTRIM(RTRIM(@Pan)));
    SET @EnrolmentId = NULLIF(UPPER(LTRIM(RTRIM(@EnrolmentId))), '');
    SET @LegalName = LTRIM(RTRIM(@LegalName));

    IF @BusinessType NOT BETWEEN 1 AND 7
        THROW 54400, N'Sellers.InvalidBusinessType|Select your business type.', 1;

    IF NULLIF(@LegalName, N'') IS NULL
        THROW 54400, N'Sellers.LegalNameRequired|Enter the legal name of the business (as on PAN / GST).', 1;

    IF @Gstin IS NULL AND @EnrolmentId IS NULL
        THROW 54400, N'Sellers.TaxIdRequired|Enter your GSTIN, or your GST enrolment ID if you are not registered for GST.', 1;

    IF @Gstin IS NOT NULL AND SUBSTRING(@Gstin, 3, 10) <> @Pan
        THROW 54400, N'Sellers.GstinPanMismatch|The PAN inside your GSTIN (characters 3 to 12) does not match the PAN you entered.', 1;

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    IF @Gstin IS NOT NULL AND EXISTS (SELECT 1 FROM [sellers].[SellerBusinessDetails] WHERE [Gstin] = @Gstin AND [SellerId] <> @SellerId)
        THROW 54409, N'Sellers.GstinInUse|This GSTIN is already registered with another seller account.', 1;

    UPDATE [sellers].[SellerBusinessDetails]
    SET [BusinessType] = @BusinessType,
        [LegalName]    = @LegalName,
        [Gstin]        = @Gstin,
        [Pan]          = @Pan,
        [EnrolmentId]  = @EnrolmentId,
        [UpdatedAt]    = @Now,
        [UpdatedBy]    = @UpdatedBy
    WHERE [SellerId] = @SellerId;

    IF @@ROWCOUNT = 0
        INSERT INTO [sellers].[SellerBusinessDetails] ([SellerId], [BusinessType], [LegalName], [Gstin], [Pan], [EnrolmentId], [CreatedAt], [CreatedBy])
        VALUES (@SellerId, @BusinessType, @LegalName, @Gstin, @Pan, @EnrolmentId, @Now, @UpdatedBy);

    EXEC [sellers].[usp_SellerStep_Mark] @SellerId = @SellerId, @Step = 3;

    -- Adding or removing a GSTIN changes which documents are required.
    EXEC [sellers].[usp_SellerDocuments_RefreshStep] @SellerId = @SellerId;

    UPDATE [sellers].[Sellers] SET [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy WHERE [Id] = @SellerId;

    COMMIT;
END
GO
