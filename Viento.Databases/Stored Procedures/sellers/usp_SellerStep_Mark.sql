-- Internal helper: marks an onboarding step complete (@Done = 1) or not complete (@Done = 0). Idempotent.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerStep_Mark]
    @SellerId BIGINT,
    @Step     TINYINT,
    @Done     BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    IF @Done = 1
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM [sellers].[SellerOnboardingSteps] WITH (UPDLOCK, HOLDLOCK) WHERE [SellerId] = @SellerId AND [Step] = @Step)
            INSERT INTO [sellers].[SellerOnboardingSteps] ([SellerId], [Step]) VALUES (@SellerId, @Step);
    END
    ELSE
        DELETE FROM [sellers].[SellerOnboardingSteps] WHERE [SellerId] = @SellerId AND [Step] = @Step;
END
GO
