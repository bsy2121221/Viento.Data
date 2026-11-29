-- Which onboarding steps a seller has completed. Steps can be saved in any order and resumed later.
-- Step: 1 = MobileVerified, 2 = PersonalDetails, 3 = BusinessDetails, 4 = PickupAddress, 5 = BankAccount,
--       6 = StoreProfile, 7 = Documents, 8 = Agreement.
-- A row exists only while the step is complete (the documents step is removed again when a required file is
-- missing or rejected).
CREATE TABLE [sellers].[SellerOnboardingSteps]
(
    [SellerId]    BIGINT        NOT NULL,
    [Step]        TINYINT       NOT NULL,
    [CompletedAt] DATETIME2 (3) NOT NULL CONSTRAINT [DF_SellerOnboardingSteps_CompletedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_SellerOnboardingSteps] PRIMARY KEY CLUSTERED ([SellerId] ASC, [Step] ASC),
    CONSTRAINT [FK_SellerOnboardingSteps_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
    CONSTRAINT [CK_SellerOnboardingSteps_Step] CHECK ([Step] BETWEEN 1 AND 8)
);
GO
