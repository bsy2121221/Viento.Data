/* =====================================================================
   VIENTO - Phase 2 deployment script (Seller onboarding and KYC)
   Run in SSMS against the Viento database, after Phase0_Deploy.sql and Phase1_Deploy.sql.
   Safe to run more than once: tables and indexes are created only if missing,
   procedures use CREATE OR ALTER.
   Generated from the individual files in this project; edit those, not this file.
   ===================================================================== */
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF SCHEMA_ID(N'sellers') IS NULL
    EXEC (N'CREATE SCHEMA [sellers] AUTHORIZATION [dbo];');
GO

PRINT N'--- Tables ---';
GO

-- Tables/sellers/Sellers.sql
-- A seller account. Created as a Draft right after the seller verifies their mobile (OTP first, then data).
-- One seller per user (OwnerUserId). Store details are filled in during onboarding, so they are nullable here.
-- Status: 1 = Draft, 2 = Submitted, 3 = UnderReview, 4 = ActionRequired, 5 = Approved, 6 = Rejected, 7 = Suspended.
-- SellerCode is the public, non-guessable id shown to the seller and to support (e.g. "VS7K2Q9XMP").
IF OBJECT_ID(N'[sellers].[Sellers]', N'U') IS NULL
BEGIN
    CREATE TABLE [sellers].[Sellers]
    (
        [Id]              BIGINT          IDENTITY (1, 1) NOT NULL,
        [SellerCode]      CHAR (10)       NOT NULL,
        [OwnerUserId]     BIGINT          NOT NULL,
        [StoreName]       NVARCHAR (100)  NULL,
        [Slug]            VARCHAR (120)   NULL,
        [LogoUrl]         NVARCHAR (500)  NULL,
        [BannerUrl]       NVARCHAR (500)  NULL,
        [Description]     NVARCHAR (2000) NULL,
        [SupportEmail]    NVARCHAR (256)  NULL,
        [SupportPhone]    VARCHAR (16)    NULL,
        [Status]          TINYINT         NOT NULL CONSTRAINT [DF_Sellers_Status] DEFAULT (1),
        [IsOfficialStore] BIT             NOT NULL CONSTRAINT [DF_Sellers_IsOfficialStore] DEFAULT (0),
        [Rating]          DECIMAL (3, 2)  NULL,
        [ReviewNote]      NVARCHAR (1000) NULL,
        [SubmittedAt]     DATETIME2 (3)   NULL,
        [ApprovedAt]      DATETIME2 (3)   NULL,
        [CreatedAt]       DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Sellers_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy]       BIGINT          NULL,
        [UpdatedAt]       DATETIME2 (3)   NULL,
        [UpdatedBy]       BIGINT          NULL,
        [RowVer]          ROWVERSION      NOT NULL,
        CONSTRAINT [PK_Sellers] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_Sellers_Users] FOREIGN KEY ([OwnerUserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [UQ_Sellers_OwnerUserId] UNIQUE NONCLUSTERED ([OwnerUserId] ASC),
        CONSTRAINT [UQ_Sellers_SellerCode] UNIQUE NONCLUSTERED ([SellerCode] ASC),
        CONSTRAINT [CK_Sellers_Status] CHECK ([Status] BETWEEN 1 AND 7),
        CONSTRAINT [CK_Sellers_Slug] CHECK ([Slug] IS NULL OR [Slug] NOT LIKE '%[^a-z0-9-]%')
    );
    PRINT N'Created [sellers].[Sellers]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Sellers_Slug' AND object_id = OBJECT_ID(N'[sellers].[Sellers]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_Sellers_Slug]
        ON [sellers].[Sellers] ([Slug] ASC)
        WHERE ([Slug] IS NOT NULL);
    PRINT N'Created index UX_Sellers_Slug';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Sellers_Status' AND object_id = OBJECT_ID(N'[sellers].[Sellers]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Sellers_Status]
        ON [sellers].[Sellers] ([Status] ASC, [SubmittedAt] DESC)
        INCLUDE ([StoreName], [OwnerUserId]);
    PRINT N'Created index IX_Sellers_Status';
END
GO

-- Tables/sellers/SellerBusinessDetails.sql
-- Legal and tax details of a seller (1:1 with Sellers).
-- BusinessType: 1 = Individual, 2 = Proprietorship, 3 = Partnership, 4 = LLP, 5 = PrivateLimited, 6 = PublicLimited, 7 = Other.
-- Either Gstin or EnrolmentId (GST enrolment id for non-GST sellers) is required.
IF OBJECT_ID(N'[sellers].[SellerBusinessDetails]', N'U') IS NULL
BEGIN
    CREATE TABLE [sellers].[SellerBusinessDetails]
    (
        [SellerId]     BIGINT         NOT NULL,
        [BusinessType] TINYINT        NOT NULL,
        [LegalName]    NVARCHAR (200) NOT NULL,
        [Gstin]        CHAR (15)      NULL,
        [Pan]          CHAR (10)      NOT NULL,
        [EnrolmentId]  VARCHAR (20)   NULL,
        [CreatedAt]    DATETIME2 (3)  NOT NULL CONSTRAINT [DF_SellerBusinessDetails_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy]    BIGINT         NULL,
        [UpdatedAt]    DATETIME2 (3)  NULL,
        [UpdatedBy]    BIGINT         NULL,
        [RowVer]       ROWVERSION     NOT NULL,
        CONSTRAINT [PK_SellerBusinessDetails] PRIMARY KEY CLUSTERED ([SellerId] ASC),
        CONSTRAINT [FK_SellerBusinessDetails_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [CK_SellerBusinessDetails_BusinessType] CHECK ([BusinessType] BETWEEN 1 AND 7),
        CONSTRAINT [CK_SellerBusinessDetails_Pan] CHECK ([Pan] LIKE '[A-Z][A-Z][A-Z][A-Z][A-Z][0-9][0-9][0-9][0-9][A-Z]'),
        CONSTRAINT [CK_SellerBusinessDetails_TaxId] CHECK ([Gstin] IS NOT NULL OR [EnrolmentId] IS NOT NULL)
    );
    PRINT N'Created [sellers].[SellerBusinessDetails]';
END
GO

-- A GSTIN can belong to only one seller account.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_SellerBusinessDetails_Gstin' AND object_id = OBJECT_ID(N'[sellers].[SellerBusinessDetails]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_SellerBusinessDetails_Gstin]
        ON [sellers].[SellerBusinessDetails] ([Gstin] ASC)
        WHERE ([Gstin] IS NOT NULL);
    PRINT N'Created index UX_SellerBusinessDetails_Gstin';
END
GO

-- Tables/sellers/SellerAddresses.sql
-- (link) A seller's addresses. The location itself is a people.Addresses row (no owner columns there).
-- Type: 1 = Registered, 2 = Pickup, 3 = Return. One active address per type.
IF OBJECT_ID(N'[sellers].[SellerAddresses]', N'U') IS NULL
BEGIN
    CREATE TABLE [sellers].[SellerAddresses]
    (
        [Id]            BIGINT         IDENTITY (1, 1) NOT NULL,
        [SellerId]      BIGINT         NOT NULL,
        [AddressId]     BIGINT         NOT NULL,
        [Type]          TINYINT        NOT NULL,
        [ContactName]   NVARCHAR (150) NOT NULL,
        [ContactMobile] VARCHAR (16)   NOT NULL,
        [IsDeleted]     BIT            NOT NULL CONSTRAINT [DF_SellerAddresses_IsDeleted] DEFAULT (0),
        [DeletedAt]     DATETIME2 (3)  NULL,
        [CreatedAt]     DATETIME2 (3)  NOT NULL CONSTRAINT [DF_SellerAddresses_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy]     BIGINT         NULL,
        [UpdatedAt]     DATETIME2 (3)  NULL,
        [UpdatedBy]     BIGINT         NULL,
        CONSTRAINT [PK_SellerAddresses] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_SellerAddresses_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [FK_SellerAddresses_Addresses] FOREIGN KEY ([AddressId]) REFERENCES [people].[Addresses] ([Id]),
        CONSTRAINT [CK_SellerAddresses_Type] CHECK ([Type] BETWEEN 1 AND 3)
    );
    PRINT N'Created [sellers].[SellerAddresses]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_SellerAddresses_OnePerType' AND object_id = OBJECT_ID(N'[sellers].[SellerAddresses]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_SellerAddresses_OnePerType]
        ON [sellers].[SellerAddresses] ([SellerId] ASC, [Type] ASC)
        WHERE ([IsDeleted] = 0);
    PRINT N'Created index UX_SellerAddresses_OnePerType';
END
GO

-- Tables/sellers/SellerContacts.sql
-- (link) People connected to a seller. Role: 1 = Owner, 2 = Signatory, 3 = Support.
-- The owner row is added when the seller account is created (the owner's person from identity.Users).
IF OBJECT_ID(N'[sellers].[SellerContacts]', N'U') IS NULL
BEGIN
    CREATE TABLE [sellers].[SellerContacts]
    (
        [SellerId]  BIGINT        NOT NULL,
        [PersonId]  BIGINT        NOT NULL,
        [Role]      TINYINT       NOT NULL,
        [CreatedAt] DATETIME2 (3) NOT NULL CONSTRAINT [DF_SellerContacts_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy] BIGINT        NULL,
        CONSTRAINT [PK_SellerContacts] PRIMARY KEY CLUSTERED ([SellerId] ASC, [PersonId] ASC, [Role] ASC),
        CONSTRAINT [FK_SellerContacts_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [FK_SellerContacts_Persons] FOREIGN KEY ([PersonId]) REFERENCES [people].[Persons] ([Id]),
        CONSTRAINT [CK_SellerContacts_Role] CHECK ([Role] BETWEEN 1 AND 3)
    );
    PRINT N'Created [sellers].[SellerContacts]';
END
GO

-- Tables/sellers/SellerBankAccounts.sql
-- Payout bank account. The account number is encrypted by the API (ASP.NET Data Protection) before it reaches
-- the database; only the last 4 digits are stored in clear. AccountNoHash (keyed HMAC) allows duplicate checks
-- without decrypting. A replaced account is soft-deleted so payouts already made can still be traced.
-- AccountType: 1 = Savings, 2 = Current.
IF OBJECT_ID(N'[sellers].[SellerBankAccounts]', N'U') IS NULL
BEGIN
    CREATE TABLE [sellers].[SellerBankAccounts]
    (
        [Id]                 BIGINT         IDENTITY (1, 1) NOT NULL,
        [SellerId]           BIGINT         NOT NULL,
        [HolderName]         NVARCHAR (150) NOT NULL,
        [AccountNoEncrypted] VARCHAR (1000) NOT NULL,
        [AccountNoLast4]     CHAR (4)       NOT NULL,
        [AccountNoHash]      CHAR (64)      NOT NULL,
        [Ifsc]               CHAR (11)      NOT NULL,
        [BankName]           NVARCHAR (100) NULL,
        [AccountType]        TINYINT        NOT NULL CONSTRAINT [DF_SellerBankAccounts_AccountType] DEFAULT (1),
        [IsVerified]         BIT            NOT NULL CONSTRAINT [DF_SellerBankAccounts_IsVerified] DEFAULT (0),
        [IsPrimary]          BIT            NOT NULL CONSTRAINT [DF_SellerBankAccounts_IsPrimary] DEFAULT (1),
        [IsDeleted]          BIT            NOT NULL CONSTRAINT [DF_SellerBankAccounts_IsDeleted] DEFAULT (0),
        [DeletedAt]          DATETIME2 (3)  NULL,
        [CreatedAt]          DATETIME2 (3)  NOT NULL CONSTRAINT [DF_SellerBankAccounts_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy]          BIGINT         NULL,
        [UpdatedAt]          DATETIME2 (3)  NULL,
        [UpdatedBy]          BIGINT         NULL,
        [RowVer]             ROWVERSION     NOT NULL,
        CONSTRAINT [PK_SellerBankAccounts] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_SellerBankAccounts_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [CK_SellerBankAccounts_Ifsc] CHECK ([Ifsc] LIKE '[A-Z][A-Z][A-Z][A-Z]0[A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9]'),
        CONSTRAINT [CK_SellerBankAccounts_AccountType] CHECK ([AccountType] IN (1, 2))
    );
    PRINT N'Created [sellers].[SellerBankAccounts]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_SellerBankAccounts_OnePrimary' AND object_id = OBJECT_ID(N'[sellers].[SellerBankAccounts]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_SellerBankAccounts_OnePrimary]
        ON [sellers].[SellerBankAccounts] ([SellerId] ASC)
        WHERE ([IsPrimary] = 1 AND [IsDeleted] = 0);
    PRINT N'Created index UX_SellerBankAccounts_OnePrimary';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SellerBankAccounts_Hash' AND object_id = OBJECT_ID(N'[sellers].[SellerBankAccounts]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_SellerBankAccounts_Hash]
        ON [sellers].[SellerBankAccounts] ([AccountNoHash] ASC)
        WHERE ([IsDeleted] = 0);
    PRINT N'Created index IX_SellerBankAccounts_Hash';
END
GO

-- Tables/sellers/SellerDocuments.sql
-- KYC documents. Files live in private storage (FileKey) and are never served by a public URL.
-- DocType: 1 = GstCertificate, 2 = PanCard, 3 = CancelledCheque, 4 = AddressProof, 5 = Other.
-- Status: 1 = Pending, 2 = Approved, 3 = Rejected. A re-upload soft-deletes the previous file of that type.
IF OBJECT_ID(N'[sellers].[SellerDocuments]', N'U') IS NULL
BEGIN
    CREATE TABLE [sellers].[SellerDocuments]
    (
        [Id]          BIGINT         IDENTITY (1, 1) NOT NULL,
        [SellerId]    BIGINT         NOT NULL,
        [DocType]     TINYINT        NOT NULL,
        [FileKey]     VARCHAR (300)  NOT NULL,
        [FileName]    NVARCHAR (255) NOT NULL,
        [ContentType] VARCHAR (100)  NOT NULL,
        [SizeBytes]   BIGINT         NOT NULL,
        [Status]      TINYINT        NOT NULL CONSTRAINT [DF_SellerDocuments_Status] DEFAULT (1),
        [ReviewNote]  NVARCHAR (500) NULL,
        [ReviewedAt]  DATETIME2 (3)  NULL,
        [ReviewedBy]  BIGINT         NULL,
        [IsDeleted]   BIT            NOT NULL CONSTRAINT [DF_SellerDocuments_IsDeleted] DEFAULT (0),
        [DeletedAt]   DATETIME2 (3)  NULL,
        [CreatedAt]   DATETIME2 (3)  NOT NULL CONSTRAINT [DF_SellerDocuments_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy]   BIGINT         NULL,
        CONSTRAINT [PK_SellerDocuments] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_SellerDocuments_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [CK_SellerDocuments_DocType] CHECK ([DocType] BETWEEN 1 AND 5),
        CONSTRAINT [CK_SellerDocuments_Status] CHECK ([Status] BETWEEN 1 AND 3)
    );
    PRINT N'Created [sellers].[SellerDocuments]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_SellerDocuments_OnePerType' AND object_id = OBJECT_ID(N'[sellers].[SellerDocuments]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_SellerDocuments_OnePerType]
        ON [sellers].[SellerDocuments] ([SellerId] ASC, [DocType] ASC)
        WHERE ([IsDeleted] = 0);
    PRINT N'Created index UX_SellerDocuments_OnePerType';
END
GO

-- Tables/sellers/SellerOnboardingSteps.sql
-- Which onboarding steps a seller has completed. Steps can be saved in any order and resumed later.
-- Step: 1 = MobileVerified, 2 = PersonalDetails, 3 = BusinessDetails, 4 = PickupAddress, 5 = BankAccount,
--       6 = StoreProfile, 7 = Documents, 8 = Agreement.
-- A row exists only while the step is complete (the documents step is removed again when a required file is
-- missing or rejected).
IF OBJECT_ID(N'[sellers].[SellerOnboardingSteps]', N'U') IS NULL
BEGIN
    CREATE TABLE [sellers].[SellerOnboardingSteps]
    (
        [SellerId]    BIGINT        NOT NULL,
        [Step]        TINYINT       NOT NULL,
        [CompletedAt] DATETIME2 (3) NOT NULL CONSTRAINT [DF_SellerOnboardingSteps_CompletedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_SellerOnboardingSteps] PRIMARY KEY CLUSTERED ([SellerId] ASC, [Step] ASC),
        CONSTRAINT [FK_SellerOnboardingSteps_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [CK_SellerOnboardingSteps_Step] CHECK ([Step] BETWEEN 1 AND 8)
    );
    PRINT N'Created [sellers].[SellerOnboardingSteps]';
END
GO

-- Tables/sellers/SellerCategories.sql
-- (link) Categories a seller wants to sell in, chosen in the store profile step.
-- catalog.Categories arrives in Phase 3, so the category is stored by its slug for now. Phase 3 adds
-- CategoryId (FK to catalog.Categories) and back-fills it from the slug.
IF OBJECT_ID(N'[sellers].[SellerCategories]', N'U') IS NULL
BEGIN
    CREATE TABLE [sellers].[SellerCategories]
    (
        [SellerId]     BIGINT        NOT NULL,
        [CategorySlug] VARCHAR (120) NOT NULL,
        [CreatedAt]    DATETIME2 (3) NOT NULL CONSTRAINT [DF_SellerCategories_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_SellerCategories] PRIMARY KEY CLUSTERED ([SellerId] ASC, [CategorySlug] ASC),
        CONSTRAINT [FK_SellerCategories_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id])
    );
    PRINT N'Created [sellers].[SellerCategories]';
END
GO

-- Tables/sellers/SellerStatusHistory.sql
-- Every seller status change, with who made it and why. FromStatus is NULL for the row written on creation.
IF OBJECT_ID(N'[sellers].[SellerStatusHistory]', N'U') IS NULL
BEGIN
    CREATE TABLE [sellers].[SellerStatusHistory]
    (
        [Id]         BIGINT          IDENTITY (1, 1) NOT NULL,
        [SellerId]   BIGINT          NOT NULL,
        [FromStatus] TINYINT         NULL,
        [ToStatus]   TINYINT         NOT NULL,
        [Reason]     NVARCHAR (1000) NULL,
        [ByUserId]   BIGINT          NULL,
        [At]         DATETIME2 (3)   NOT NULL CONSTRAINT [DF_SellerStatusHistory_At] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_SellerStatusHistory] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_SellerStatusHistory_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id])
    );
    PRINT N'Created [sellers].[SellerStatusHistory]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SellerStatusHistory_Seller' AND object_id = OBJECT_ID(N'[sellers].[SellerStatusHistory]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_SellerStatusHistory_Seller]
        ON [sellers].[SellerStatusHistory] ([SellerId] ASC, [At] DESC);
    PRINT N'Created index IX_SellerStatusHistory_Seller';
END
GO

-- Tables/sellers/SellerAgreements.sql
-- Seller terms accepted: which version, when and from where (the IP is stored only as a keyed hash).
IF OBJECT_ID(N'[sellers].[SellerAgreements]', N'U') IS NULL
BEGIN
    CREATE TABLE [sellers].[SellerAgreements]
    (
        [Id]           BIGINT         IDENTITY (1, 1) NOT NULL,
        [SellerId]     BIGINT         NOT NULL,
        [TermsVersion] VARCHAR (20)   NOT NULL,
        [AcceptedAt]   DATETIME2 (3)  NOT NULL CONSTRAINT [DF_SellerAgreements_AcceptedAt] DEFAULT (SYSUTCDATETIME()),
        [AcceptedBy]   BIGINT         NOT NULL,
        [IpHash]       CHAR (64)      NULL,
        [UserAgent]    NVARCHAR (256) NULL,
        CONSTRAINT [PK_SellerAgreements] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_SellerAgreements_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
        CONSTRAINT [UQ_SellerAgreements_Version] UNIQUE NONCLUSTERED ([SellerId] ASC, [TermsVersion] ASC)
    );
    PRINT N'Created [sellers].[SellerAgreements]';
END
GO

PRINT N'--- Stored procedures ---';
GO

-- Stored Procedures/people/usp_Address_Save.sql
-- Inserts (@AddressId NULL) or updates a bare people.Addresses row and returns its id.
-- Used by modules that link addresses through their own tables (e.g. sellers.SellerAddresses).
-- The caller must only pass an @AddressId it got from its own link table.
CREATE OR ALTER PROCEDURE [people].[usp_Address_Save]
    @AddressId BIGINT         = NULL,
    @Line1     NVARCHAR (200),
    @Line2     NVARCHAR (200) = NULL,
    @Landmark  NVARCHAR (100) = NULL,
    @City      NVARCHAR (100),
    @StateId   INT,
    @Pincode   CHAR (6),
    @UpdatedBy BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @CountryId SMALLINT = (SELECT [CountryId] FROM [people].[States] WHERE [Id] = @StateId AND [IsActive] = 1);
    DECLARE @PinStateId INT = (SELECT [StateId] FROM [people].[Pincodes] WHERE [Pincode] = @Pincode);

    IF @CountryId IS NULL
        THROW 52400, N'People.InvalidState|Select a valid state.', 1;

    IF @PinStateId IS NOT NULL AND @PinStateId <> @StateId
        THROW 52400, N'People.PincodeStateMismatch|This PIN code does not belong to the selected state.', 1;

    IF NULLIF(LTRIM(RTRIM(@Line1)), N'') IS NULL OR NULLIF(LTRIM(RTRIM(@City)), N'') IS NULL
        THROW 52400, N'People.AddressIncomplete|Enter the address and city.', 1;

    IF @AddressId IS NOT NULL
    BEGIN
        UPDATE [people].[Addresses]
        SET [Line1]     = LTRIM(RTRIM(@Line1)),
            [Line2]     = NULLIF(LTRIM(RTRIM(@Line2)), N''),
            [Landmark]  = NULLIF(LTRIM(RTRIM(@Landmark)), N''),
            [City]      = LTRIM(RTRIM(@City)),
            [StateId]   = @StateId,
            [Pincode]   = @Pincode,
            [CountryId] = @CountryId,
            [UpdatedAt] = SYSUTCDATETIME(),
            [UpdatedBy] = @UpdatedBy
        WHERE [Id] = @AddressId;

        IF @@ROWCOUNT = 0
            THROW 52404, N'People.AddressNotFound|Address not found.', 1;
    END
    ELSE
    BEGIN
        INSERT INTO [people].[Addresses] ([Line1], [Line2], [Landmark], [City], [StateId], [Pincode], [CountryId], [CreatedBy])
        VALUES (LTRIM(RTRIM(@Line1)), NULLIF(LTRIM(RTRIM(@Line2)), N''), NULLIF(LTRIM(RTRIM(@Landmark)), N''), LTRIM(RTRIM(@City)),
                @StateId, @Pincode, @CountryId, @UpdatedBy);

        SET @AddressId = SCOPE_IDENTITY();
    END

    SELECT @AddressId AS [AddressId];
END
GO

-- Stored Procedures/people/usp_Person_UpdateBasic.sql
-- Updates only name and email of a person (seller onboarding "personal details"), leaving gender, date of
-- birth and other profile fields untouched.
CREATE OR ALTER PROCEDURE [people].[usp_Person_UpdateBasic]
    @PersonId  BIGINT,
    @FirstName NVARCHAR (100),
    @LastName  NVARCHAR (100) = NULL,
    @Email     NVARCHAR (256) = NULL,
    @UpdatedBy BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NULLIF(LTRIM(RTRIM(@FirstName)), N'') IS NULL
        THROW 52400, N'People.FirstNameRequired|First name is required.', 1;

    UPDATE [people].[Persons]
    SET [FirstName] = LTRIM(RTRIM(@FirstName)),
        [LastName]  = NULLIF(LTRIM(RTRIM(@LastName)), N''),
        [Email]     = NULLIF(LTRIM(RTRIM(@Email)), N''),
        [UpdatedAt] = SYSUTCDATETIME(),
        [UpdatedBy] = @UpdatedBy
    WHERE [Id] = @PersonId;

    IF @@ROWCOUNT = 0
        THROW 52404, N'People.PersonNotFound|Profile not found.', 1;
END
GO

-- Stored Procedures/sellers/usp_Seller_AssertEditable.sql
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

-- Stored Procedures/sellers/usp_SellerStep_Mark.sql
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

-- Stored Procedures/sellers/usp_SellerDocuments_RefreshStep.sql
-- Internal helper: recomputes the Documents step (7).
-- Required: PAN card (2) and cancelled cheque (3) always, plus the GST certificate (1) when a GSTIN is saved.
-- A rejected file does not count, so the seller has to upload it again before resubmitting.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerDocuments_RefreshStep]
    @SellerId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @HasGstin BIT =
        CASE WHEN EXISTS (SELECT 1 FROM [sellers].[SellerBusinessDetails] WHERE [SellerId] = @SellerId AND [Gstin] IS NOT NULL)
             THEN 1 ELSE 0 END;

    DECLARE @Complete BIT =
        CASE WHEN EXISTS (SELECT 1 FROM [sellers].[SellerDocuments] WHERE [SellerId] = @SellerId AND [DocType] = 2 AND [IsDeleted] = 0 AND [Status] <> 3)
              AND EXISTS (SELECT 1 FROM [sellers].[SellerDocuments] WHERE [SellerId] = @SellerId AND [DocType] = 3 AND [IsDeleted] = 0 AND [Status] <> 3)
              AND (@HasGstin = 0
                   OR EXISTS (SELECT 1 FROM [sellers].[SellerDocuments] WHERE [SellerId] = @SellerId AND [DocType] = 1 AND [IsDeleted] = 0 AND [Status] <> 3))
             THEN 1 ELSE 0 END;

    EXEC [sellers].[usp_SellerStep_Mark] @SellerId = @SellerId, @Step = 7, @Done = @Complete;
END
GO

-- Stored Procedures/sellers/usp_Seller_Create.sql
-- Called after a successful seller OTP. Creates the Draft seller for the user if there is none yet
-- (with the owner contact, the MobileVerified step and the first history row). Idempotent per user.
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_Create]
    @OwnerUserId BIGINT,
    @PersonId    BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @SellerId BIGINT, @IsNew BIT = 0;
    DECLARE @Alphabet CHAR (32) = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
    DECLARE @Code VARCHAR (10), @Bytes VARBINARY (8), @i INT;

    BEGIN TRAN;

    SELECT @SellerId = [Id]
    FROM [sellers].[Sellers] WITH (UPDLOCK, HOLDLOCK)
    WHERE [OwnerUserId] = @OwnerUserId;

    IF @SellerId IS NULL
    BEGIN
        -- Public code: "VS" + 8 random characters (no 0/O/1/I so it can be read out on the phone).
        WHILE 1 = 1
        BEGIN
            SET @Bytes = CRYPT_GEN_RANDOM(8);
            SET @Code = 'VS';
            SET @i = 1;
            WHILE @i <= 8
            BEGIN
                SET @Code = @Code + SUBSTRING(@Alphabet, CAST(SUBSTRING(@Bytes, @i, 1) AS INT) % 32 + 1, 1);
                SET @i = @i + 1;
            END
            IF NOT EXISTS (SELECT 1 FROM [sellers].[Sellers] WHERE [SellerCode] = @Code) BREAK;
        END

        INSERT INTO [sellers].[Sellers] ([SellerCode], [OwnerUserId], [Status], [CreatedAt], [CreatedBy])
        VALUES (@Code, @OwnerUserId, 1, @Now, @OwnerUserId);

        SET @SellerId = SCOPE_IDENTITY();
        SET @IsNew = 1;

        INSERT INTO [sellers].[SellerContacts] ([SellerId], [PersonId], [Role], [CreatedAt], [CreatedBy])
        VALUES (@SellerId, @PersonId, 1, @Now, @OwnerUserId);

        INSERT INTO [sellers].[SellerOnboardingSteps] ([SellerId], [Step], [CompletedAt])
        VALUES (@SellerId, 1, @Now);

        INSERT INTO [sellers].[SellerStatusHistory] ([SellerId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
        VALUES (@SellerId, NULL, 1, N'Seller account created after mobile verification.', @OwnerUserId, @Now);
    END

    COMMIT;

    SELECT @SellerId AS [SellerId], @IsNew AS [IsNew];
END
GO

-- Stored Procedures/sellers/usp_Seller_Get.sql
-- Seller summary by exactly one of @SellerId or @OwnerUserId (0 or 1 row).
-- Used for the token's seller id, the approved-seller check and the seller status page.
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_Get]
    @SellerId    BIGINT = NULL,
    @OwnerUserId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        s.[Id], s.[SellerCode], s.[OwnerUserId], s.[StoreName], s.[Slug], s.[LogoUrl], s.[Status], s.[IsOfficialStore],
        s.[ReviewNote], s.[SubmittedAt], s.[ApprovedAt], s.[CreatedAt], s.[UpdatedAt], s.[RowVer],
        (SELECT COUNT(*) FROM [sellers].[SellerOnboardingSteps] st WHERE st.[SellerId] = s.[Id]) AS [CompletedSteps]
    FROM [sellers].[Sellers] s
    WHERE (@SellerId IS NOT NULL AND s.[Id] = @SellerId)
       OR (@SellerId IS NULL AND @OwnerUserId IS NOT NULL AND s.[OwnerUserId] = @OwnerUserId);
END
GO

-- Stored Procedures/sellers/usp_Seller_GetOnboarding.sql
-- Everything saved for one seller's onboarding, for the seller wizard and the admin review screen.
-- The caller decides which seller (seller endpoints pass the seller of the signed-in user, never a client id).
-- Reads people/identity only for display (owner name, address text); it never writes outside [sellers].
-- Result sets:
--   1) seller + owner   2) business details   3) addresses   4) primary bank account (masked)
--   5) documents        6) completed steps    7) categories  8) latest agreement   9) status history
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_GetOnboarding]
    @SellerId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        s.[Id], s.[SellerCode], s.[OwnerUserId], s.[StoreName], s.[Slug], s.[LogoUrl], s.[BannerUrl], s.[Description],
        s.[SupportEmail], s.[SupportPhone], s.[Status], s.[IsOfficialStore], s.[ReviewNote], s.[SubmittedAt],
        s.[ApprovedAt], s.[CreatedAt], s.[UpdatedAt], s.[RowVer],
        u.[MobileE164] AS [OwnerMobile], u.[PersonId] AS [OwnerPersonId],
        p.[FirstName] AS [OwnerFirstName], p.[LastName] AS [OwnerLastName], p.[Email] AS [OwnerEmail]
    FROM [sellers].[Sellers] s
    JOIN [identity].[Users] u ON u.[Id] = s.[OwnerUserId]
    LEFT JOIN [people].[Persons] p ON p.[Id] = u.[PersonId]
    WHERE s.[Id] = @SellerId;

    SELECT [BusinessType], [LegalName], [Gstin], [Pan], [EnrolmentId], [UpdatedAt], [RowVer]
    FROM [sellers].[SellerBusinessDetails]
    WHERE [SellerId] = @SellerId;

    SELECT
        sa.[Id], sa.[Type], sa.[AddressId], sa.[ContactName], sa.[ContactMobile],
        a.[Line1], a.[Line2], a.[Landmark], a.[City], a.[StateId], st.[Name] AS [StateName], st.[Code] AS [StateCode], a.[Pincode]
    FROM [sellers].[SellerAddresses] sa
    JOIN [people].[Addresses] a ON a.[Id] = sa.[AddressId]
    JOIN [people].[States] st ON st.[Id] = a.[StateId]
    WHERE sa.[SellerId] = @SellerId AND sa.[IsDeleted] = 0
    ORDER BY sa.[Type];

    SELECT [Id], [HolderName], [AccountNoLast4], [Ifsc], [BankName], [AccountType], [IsVerified], [CreatedAt]
    FROM [sellers].[SellerBankAccounts]
    WHERE [SellerId] = @SellerId AND [IsPrimary] = 1 AND [IsDeleted] = 0;

    SELECT [Id], [DocType], [FileName], [ContentType], [SizeBytes], [Status], [ReviewNote], [ReviewedAt], [CreatedAt]
    FROM [sellers].[SellerDocuments]
    WHERE [SellerId] = @SellerId AND [IsDeleted] = 0
    ORDER BY [DocType];

    SELECT [Step], [CompletedAt]
    FROM [sellers].[SellerOnboardingSteps]
    WHERE [SellerId] = @SellerId
    ORDER BY [Step];

    SELECT [CategorySlug]
    FROM [sellers].[SellerCategories]
    WHERE [SellerId] = @SellerId
    ORDER BY [CategorySlug];

    SELECT TOP (1) [TermsVersion], [AcceptedAt]
    FROM [sellers].[SellerAgreements]
    WHERE [SellerId] = @SellerId
    ORDER BY [AcceptedAt] DESC;

    SELECT
        h.[Id], h.[FromStatus], h.[ToStatus], h.[Reason], h.[ByUserId], h.[At],
        NULLIF(LTRIM(RTRIM(CONCAT(p.[FirstName], N' ', p.[LastName]))), N'') AS [ByName],
        CAST(CASE WHEN h.[ByUserId] = s.[OwnerUserId] THEN 1 ELSE 0 END AS BIT) AS [BySeller]
    FROM [sellers].[SellerStatusHistory] h
    JOIN [sellers].[Sellers] s ON s.[Id] = h.[SellerId]
    LEFT JOIN [identity].[Users] u ON u.[Id] = h.[ByUserId]
    LEFT JOIN [people].[Persons] p ON p.[Id] = u.[PersonId]
    WHERE h.[SellerId] = @SellerId
    ORDER BY h.[At] DESC, h.[Id] DESC;
END
GO

-- Stored Procedures/sellers/usp_SellerPersonal_Complete.sql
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

-- Stored Procedures/sellers/usp_SellerBusiness_Save.sql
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

-- Stored Procedures/sellers/usp_SellerAddress_Set.sql
-- Links a people.Addresses row to the seller as its Registered (1), Pickup (2) or Return (3) address,
-- replacing the previous link of that type. Saving the pickup address completes step 4.
-- The address row is written first by people.usp_Address_Save in the same unit of work.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerAddress_Set]
    @SellerId      BIGINT,
    @Type          TINYINT,
    @AddressId     BIGINT,
    @ContactName   NVARCHAR (150),
    @ContactMobile VARCHAR (16),
    @UpdatedBy     BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @Type NOT BETWEEN 1 AND 3
        THROW 54400, N'Sellers.InvalidAddressType|Unknown address type.', 1;

    IF NULLIF(LTRIM(RTRIM(@ContactName)), N'') IS NULL
        THROW 54400, N'Sellers.ContactNameRequired|Enter the contact person for this address.', 1;

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    UPDATE [sellers].[SellerAddresses]
    SET [AddressId]     = @AddressId,
        [ContactName]   = LTRIM(RTRIM(@ContactName)),
        [ContactMobile] = @ContactMobile,
        [UpdatedAt]     = @Now,
        [UpdatedBy]     = @UpdatedBy
    WHERE [SellerId] = @SellerId AND [Type] = @Type AND [IsDeleted] = 0;

    IF @@ROWCOUNT = 0
        INSERT INTO [sellers].[SellerAddresses] ([SellerId], [AddressId], [Type], [ContactName], [ContactMobile], [CreatedAt], [CreatedBy])
        VALUES (@SellerId, @AddressId, @Type, LTRIM(RTRIM(@ContactName)), @ContactMobile, @Now, @UpdatedBy);

    IF @Type = 2
        EXEC [sellers].[usp_SellerStep_Mark] @SellerId = @SellerId, @Step = 4;

    UPDATE [sellers].[Sellers] SET [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy WHERE [Id] = @SellerId;

    COMMIT;
END
GO

-- Stored Procedures/sellers/usp_SellerAddress_Remove.sql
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

-- Stored Procedures/sellers/usp_SellerBank_Save.sql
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

-- Stored Procedures/sellers/usp_SellerStore_Save.sql
-- Saves the Store profile step (6): store name, public link (slug), description, support contacts and the
-- categories the seller wants to sell in (@CategorySlugs = comma-separated slugs, 1 to 10).
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerStore_Save]
    @SellerId      BIGINT,
    @StoreName     NVARCHAR (100),
    @Slug          VARCHAR (120),
    @Description   NVARCHAR (2000) = NULL,
    @SupportEmail  NVARCHAR (256)  = NULL,
    @SupportPhone  VARCHAR (16)    = NULL,
    @CategorySlugs VARCHAR (2000),
    @UpdatedBy     BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Categories TABLE ([Slug] VARCHAR (120) PRIMARY KEY);

    SET @StoreName = LTRIM(RTRIM(@StoreName));
    SET @Slug = LOWER(LTRIM(RTRIM(@Slug)));

    IF LEN(@StoreName) < 3
        THROW 54400, N'Sellers.StoreNameRequired|Enter a store name of at least 3 characters.', 1;

    IF LEN(@Slug) < 3 OR @Slug LIKE '%[^a-z0-9-]%' OR @Slug LIKE '-%' OR @Slug LIKE '%-'
        THROW 54400, N'Sellers.InvalidSlug|The store link can use lower-case letters, numbers and hyphens (3 to 120 characters).', 1;

    INSERT INTO @Categories ([Slug])
    SELECT DISTINCT LOWER(LTRIM(RTRIM([value])))
    FROM STRING_SPLIT(@CategorySlugs, ',')
    WHERE LTRIM(RTRIM([value])) <> '';

    IF NOT EXISTS (SELECT 1 FROM @Categories)
        THROW 54400, N'Sellers.CategoriesRequired|Choose at least one category you want to sell in.', 1;

    IF (SELECT COUNT(*) FROM @Categories) > 10
        THROW 54400, N'Sellers.TooManyCategories|Choose up to 10 categories.', 1;

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    IF EXISTS (SELECT 1 FROM [sellers].[Sellers] WHERE [Slug] = @Slug AND [Id] <> @SellerId)
        THROW 54409, N'Sellers.SlugTaken|This store link is already taken. Try a different one.', 1;

    IF EXISTS (SELECT 1 FROM [sellers].[Sellers] WHERE [StoreName] = @StoreName AND [Id] <> @SellerId)
        THROW 54409, N'Sellers.StoreNameTaken|Another seller already uses this store name. Please choose another.', 1;

    UPDATE [sellers].[Sellers]
    SET [StoreName]    = @StoreName,
        [Slug]         = @Slug,
        [Description]  = NULLIF(LTRIM(RTRIM(@Description)), N''),
        [SupportEmail] = NULLIF(LTRIM(RTRIM(@SupportEmail)), N''),
        [SupportPhone] = NULLIF(@SupportPhone, ''),
        [UpdatedAt]    = @Now,
        [UpdatedBy]    = @UpdatedBy
    WHERE [Id] = @SellerId;

    DELETE FROM [sellers].[SellerCategories] WHERE [SellerId] = @SellerId;

    INSERT INTO [sellers].[SellerCategories] ([SellerId], [CategorySlug], [CreatedAt])
    SELECT @SellerId, [Slug], @Now FROM @Categories;

    EXEC [sellers].[usp_SellerStep_Mark] @SellerId = @SellerId, @Step = 6;

    COMMIT;
END
GO

-- Stored Procedures/sellers/usp_SellerStore_SetLogo.sql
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

-- Stored Procedures/sellers/usp_SellerDocument_Add.sql
-- Records an uploaded KYC document (the file is already in private storage). A previous file of the same
-- type is soft-deleted (kept for audit). Recomputes the Documents step and returns the new document row.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerDocument_Add]
    @SellerId    BIGINT,
    @DocType     TINYINT,
    @FileKey     VARCHAR (300),
    @FileName    NVARCHAR (255),
    @ContentType VARCHAR (100),
    @SizeBytes   BIGINT,
    @CreatedBy   BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @DocumentId BIGINT;

    IF @DocType NOT BETWEEN 1 AND 5
        THROW 54400, N'Sellers.InvalidDocumentType|Unknown document type.', 1;

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    UPDATE [sellers].[SellerDocuments]
    SET [IsDeleted] = 1, [DeletedAt] = @Now
    WHERE [SellerId] = @SellerId AND [DocType] = @DocType AND [IsDeleted] = 0;

    INSERT INTO [sellers].[SellerDocuments] ([SellerId], [DocType], [FileKey], [FileName], [ContentType], [SizeBytes], [Status], [CreatedAt], [CreatedBy])
    VALUES (@SellerId, @DocType, @FileKey, @FileName, @ContentType, @SizeBytes, 1, @Now, @CreatedBy);

    SET @DocumentId = SCOPE_IDENTITY();

    EXEC [sellers].[usp_SellerDocuments_RefreshStep] @SellerId = @SellerId;

    UPDATE [sellers].[Sellers] SET [UpdatedAt] = @Now, [UpdatedBy] = @CreatedBy WHERE [Id] = @SellerId;

    COMMIT;

    SELECT [Id], [DocType], [FileName], [ContentType], [SizeBytes], [Status], [ReviewNote], [ReviewedAt], [CreatedAt]
    FROM [sellers].[SellerDocuments]
    WHERE [Id] = @DocumentId;
END
GO

-- Stored Procedures/sellers/usp_SellerDocument_Delete.sql
-- Removes one of the seller's own documents (soft delete) and recomputes the Documents step.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerDocument_Delete]
    @SellerId   BIGINT,
    @DocumentId BIGINT,
    @UpdatedBy  BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    UPDATE [sellers].[SellerDocuments]
    SET [IsDeleted] = 1, [DeletedAt] = @Now
    WHERE [Id] = @DocumentId AND [SellerId] = @SellerId AND [IsDeleted] = 0;

    IF @@ROWCOUNT = 0
        THROW 54404, N'Sellers.DocumentNotFound|Document not found.', 1;

    EXEC [sellers].[usp_SellerDocuments_RefreshStep] @SellerId = @SellerId;

    UPDATE [sellers].[Sellers] SET [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy WHERE [Id] = @SellerId;

    COMMIT;
END
GO

-- Stored Procedures/sellers/usp_SellerDocument_Get.sql
-- One active document of one seller, including its private FileKey (for an authorised download).
-- Both ids are required, so a seller can never read another seller's file.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerDocument_Get]
    @SellerId   BIGINT,
    @DocumentId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Id], [SellerId], [DocType], [FileKey], [FileName], [ContentType], [SizeBytes], [Status], [ReviewNote], [ReviewedAt], [CreatedAt]
    FROM [sellers].[SellerDocuments]
    WHERE [Id] = @DocumentId AND [SellerId] = @SellerId AND [IsDeleted] = 0;
END
GO

-- Stored Procedures/sellers/usp_SellerAgreement_Accept.sql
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

-- Stored Procedures/sellers/usp_Seller_Submit.sql
-- Seller submits (or resubmits after "action required") the application for review.
-- All 8 steps must be complete. Returns the status change.
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_Submit]
    @SellerId BIGINT,
    @UserId   BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT, @Missing NVARCHAR (500), @Message NVARCHAR (800);

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    SELECT @From = [Status] FROM [sellers].[Sellers] WHERE [Id] = @SellerId;

    -- Recompute the documents step first, in case the required set changed since the last upload.
    EXEC [sellers].[usp_SellerDocuments_RefreshStep] @SellerId = @SellerId;

    SELECT @Missing = STRING_AGG(n.[Name], N', ') WITHIN GROUP (ORDER BY n.[Step])
    FROM (VALUES
        (1, N'mobile verification'), (2, N'personal details'), (3, N'business details'), (4, N'pickup address'),
        (5, N'bank account'), (6, N'store profile'), (7, N'documents'), (8, N'seller agreement')
    ) AS n ([Step], [Name])
    WHERE NOT EXISTS (SELECT 1 FROM [sellers].[SellerOnboardingSteps] s WHERE s.[SellerId] = @SellerId AND s.[Step] = n.[Step]);

    IF @Missing IS NOT NULL
    BEGIN
        SET @Message = CONCAT(N'Sellers.IncompleteOnboarding|Complete these steps before submitting: ', @Missing, N'.');
        THROW 54400, @Message, 1;
    END

    UPDATE [sellers].[Sellers]
    SET [Status] = 2, [SubmittedAt] = @Now, [ReviewNote] = NULL, [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    WHERE [Id] = @SellerId;

    INSERT INTO [sellers].[SellerStatusHistory] ([SellerId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@SellerId, @From, 2, CASE WHEN @From = 4 THEN N'Resubmitted after changes.' ELSE N'Application submitted.' END, @UserId, @Now);

    COMMIT;

    SELECT @From AS [FromStatus], CAST(2 AS TINYINT) AS [ToStatus];
END
GO

-- Stored Procedures/sellers/usp_Seller_ChangeStatus.sql
-- Admin review action. Allowed transitions:
--   Submitted (2)   -> UnderReview (3), ActionRequired (4), Approved (5), Rejected (6)
--   UnderReview (3) -> ActionRequired (4), Approved (5), Rejected (6)
--   Approved (5)    -> Suspended (7)
--   Suspended (7)   -> Approved (5)
-- A reason is required for ActionRequired, Rejected and Suspended; the seller sees it.
-- Approving also approves every document still pending. @RowVer (optional) stops two admins acting at once.
-- Returns the change plus the owner's contact details for the notification.
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_ChangeStatus]
    @SellerId BIGINT,
    @ToStatus TINYINT,
    @Reason   NVARCHAR (1000) = NULL,
    @ByUserId BIGINT,
    @RowVer   BINARY (8)      = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT, @Official BIT, @CurrentRowVer BINARY (8), @Message NVARCHAR (400);

    SET @Reason = NULLIF(LTRIM(RTRIM(@Reason)), N'');

    IF @ToStatus NOT IN (3, 4, 5, 6, 7)
        THROW 54400, N'Sellers.InvalidStatus|This status cannot be set by an admin.', 1;

    IF @ToStatus IN (4, 6, 7) AND @Reason IS NULL
        THROW 54400, N'Sellers.ReasonRequired|Enter a reason. The seller will see it.', 1;

    BEGIN TRAN;

    SELECT @From = [Status], @Official = [IsOfficialStore], @CurrentRowVer = [RowVer]
    FROM [sellers].[Sellers] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @SellerId;

    IF @From IS NULL
        THROW 54404, N'Sellers.NotFound|Seller not found.', 1;

    IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
        THROW 54409, N'Sellers.Concurrency|This seller was changed by someone else. Reload and try again.', 1;

    IF NOT ((@From = 2 AND @ToStatus IN (3, 4, 5, 6))
         OR (@From = 3 AND @ToStatus IN (4, 5, 6))
         OR (@From = 5 AND @ToStatus = 7)
         OR (@From = 7 AND @ToStatus = 5))
    BEGIN
        SET @Message = CONCAT(N'Sellers.InvalidTransition|A seller that is ',
            CHOOSE(@From, N'in draft', N'submitted', N'under review', N'waiting for changes', N'approved', N'rejected', N'suspended'),
            N' cannot be moved to ',
            CHOOSE(@ToStatus, N'draft', N'submitted', N'under review', N'action required', N'approved', N'rejected', N'suspended'), N'.');
        THROW 54409, @Message, 1;
    END

    IF @ToStatus = 7 AND @Official = 1
        THROW 54409, N'Sellers.OfficialStore|The official store cannot be suspended.', 1;

    IF @ToStatus = 5 AND (SELECT COUNT(*) FROM [sellers].[SellerOnboardingSteps] WHERE [SellerId] = @SellerId) < 8
        THROW 54409, N'Sellers.IncompleteOnboarding|This seller has not completed every onboarding step. Ask for changes instead.', 1;

    IF @ToStatus = 5 AND EXISTS (SELECT 1 FROM [sellers].[SellerDocuments] WHERE [SellerId] = @SellerId AND [IsDeleted] = 0 AND [Status] = 3)
        THROW 54409, N'Sellers.DocumentRejected|A document is marked as rejected. Ask the seller for changes instead of approving.', 1;

    UPDATE [sellers].[Sellers]
    SET [Status]     = @ToStatus,
        [ReviewNote] = CASE WHEN @ToStatus IN (4, 6, 7) THEN @Reason ELSE NULL END,
        [ApprovedAt] = CASE WHEN @ToStatus = 5 THEN ISNULL([ApprovedAt], @Now) ELSE [ApprovedAt] END,
        [UpdatedAt]  = @Now,
        [UpdatedBy]  = @ByUserId
    WHERE [Id] = @SellerId;

    IF @ToStatus = 5
        UPDATE [sellers].[SellerDocuments]
        SET [Status] = 2, [ReviewedAt] = @Now, [ReviewedBy] = @ByUserId
        WHERE [SellerId] = @SellerId AND [IsDeleted] = 0 AND [Status] = 1;

    INSERT INTO [sellers].[SellerStatusHistory] ([SellerId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@SellerId, @From, @ToStatus, @Reason, @ByUserId, @Now);

    COMMIT;

    SELECT
        @From AS [FromStatus], @ToStatus AS [ToStatus], s.[OwnerUserId], s.[SellerCode], s.[StoreName],
        u.[MobileE164] AS [OwnerMobile], p.[FirstName] AS [OwnerFirstName], p.[Email] AS [OwnerEmail]
    FROM [sellers].[Sellers] s
    JOIN [identity].[Users] u ON u.[Id] = s.[OwnerUserId]
    LEFT JOIN [people].[Persons] p ON p.[Id] = u.[PersonId]
    WHERE s.[Id] = @SellerId;
END
GO

-- Stored Procedures/sellers/usp_SellerDocument_Review.sql
-- Admin marks one KYC document Approved (2) or Rejected (3, note required). Only while the application is
-- Submitted or UnderReview. A rejected document re-opens the seller's Documents step.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerDocument_Review]
    @SellerId   BIGINT,
    @DocumentId BIGINT,
    @Status     TINYINT,
    @Note       NVARCHAR (500) = NULL,
    @ReviewedBy BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @SellerStatus TINYINT;
    SET @Note = NULLIF(LTRIM(RTRIM(@Note)), N'');

    IF @Status NOT IN (2, 3)
        THROW 54400, N'Sellers.InvalidDocumentStatus|A document can only be approved or rejected.', 1;

    IF @Status = 3 AND @Note IS NULL
        THROW 54400, N'Sellers.ReasonRequired|Enter why the document is rejected. The seller will see it.', 1;

    BEGIN TRAN;

    SELECT @SellerStatus = [Status] FROM [sellers].[Sellers] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @SellerId;

    IF @SellerStatus IS NULL
        THROW 54404, N'Sellers.NotFound|Seller not found.', 1;

    IF @SellerStatus NOT IN (2, 3)
        THROW 54409, N'Sellers.NotUnderReview|Documents can be reviewed only while the application is submitted or under review.', 1;

    UPDATE [sellers].[SellerDocuments]
    SET [Status] = @Status, [ReviewNote] = @Note, [ReviewedAt] = @Now, [ReviewedBy] = @ReviewedBy
    WHERE [Id] = @DocumentId AND [SellerId] = @SellerId AND [IsDeleted] = 0;

    IF @@ROWCOUNT = 0
        THROW 54404, N'Sellers.DocumentNotFound|Document not found.', 1;

    EXEC [sellers].[usp_SellerDocuments_RefreshStep] @SellerId = @SellerId;

    COMMIT;
END
GO

-- Stored Procedures/sellers/usp_Seller_List.sql
-- Admin seller queue. Filters: @Status, @Search (store, legal name, seller code, GSTIN, owner name or mobile).
-- @SortBy: submittedAt (default), createdAt, storeName, status. Two result sets: rows, then TotalCount.
-- Reads identity/people for the owner's name and mobile (display only).
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_List]
    @Status     TINYINT       = NULL,
    @Search     NVARCHAR (100) = NULL,
    @PageNumber INT           = 1,
    @PageSize   INT           = 20,
    @SortBy     VARCHAR (30)  = NULL,
    @SortDir    VARCHAR (4)   = 'desc'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Like NVARCHAR (210) = NULL;
    SET @Search = NULLIF(LTRIM(RTRIM(@Search)), N'');
    IF @Search IS NOT NULL
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(@Search, N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    SET @PageNumber = CASE WHEN @PageNumber < 1 THEN 1 ELSE @PageNumber END;
    SET @PageSize = CASE WHEN @PageSize < 1 THEN 20 WHEN @PageSize > 100 THEN 100 ELSE @PageSize END;
    SET @SortBy = ISNULL(@SortBy, 'submittedAt');
    SET @SortDir = CASE WHEN LOWER(@SortDir) = 'asc' THEN 'asc' ELSE 'desc' END;

    DECLARE @Ids TABLE ([Id] BIGINT PRIMARY KEY);

    INSERT INTO @Ids ([Id])
    SELECT s.[Id]
    FROM [sellers].[Sellers] s
    JOIN [identity].[Users] u ON u.[Id] = s.[OwnerUserId]
    LEFT JOIN [people].[Persons] p ON p.[Id] = u.[PersonId]
    LEFT JOIN [sellers].[SellerBusinessDetails] b ON b.[SellerId] = s.[Id]
    WHERE (@Status IS NULL OR s.[Status] = @Status)
      AND (@Like IS NULL
           OR s.[StoreName] LIKE @Like
           OR s.[SellerCode] LIKE @Like
           OR b.[LegalName] LIKE @Like
           OR b.[Gstin] LIKE @Like
           OR u.[MobileE164] LIKE @Like
           OR CONCAT(p.[FirstName], N' ', p.[LastName]) LIKE @Like);

    SELECT
        s.[Id], s.[SellerCode], s.[StoreName], s.[Slug], s.[LogoUrl], s.[Status], s.[IsOfficialStore],
        s.[SubmittedAt], s.[ApprovedAt], s.[CreatedAt], s.[UpdatedAt],
        u.[MobileE164] AS [OwnerMobile],
        NULLIF(LTRIM(RTRIM(CONCAT(p.[FirstName], N' ', p.[LastName]))), N'') AS [OwnerName],
        b.[LegalName], b.[Gstin],
        a.[City], st.[Name] AS [StateName],
        (SELECT COUNT(*) FROM [sellers].[SellerOnboardingSteps] os WHERE os.[SellerId] = s.[Id]) AS [CompletedSteps]
    FROM @Ids i
    JOIN [sellers].[Sellers] s ON s.[Id] = i.[Id]
    JOIN [identity].[Users] u ON u.[Id] = s.[OwnerUserId]
    LEFT JOIN [people].[Persons] p ON p.[Id] = u.[PersonId]
    LEFT JOIN [sellers].[SellerBusinessDetails] b ON b.[SellerId] = s.[Id]
    LEFT JOIN [sellers].[SellerAddresses] sa ON sa.[SellerId] = s.[Id] AND sa.[Type] = 2 AND sa.[IsDeleted] = 0
    LEFT JOIN [people].[Addresses] a ON a.[Id] = sa.[AddressId]
    LEFT JOIN [people].[States] st ON st.[Id] = a.[StateId]
    ORDER BY
        CASE WHEN @SortBy = 'storeName' AND @SortDir = 'asc'  THEN s.[StoreName] END ASC,
        CASE WHEN @SortBy = 'storeName' AND @SortDir = 'desc' THEN s.[StoreName] END DESC,
        CASE WHEN @SortBy = 'status'    AND @SortDir = 'asc'  THEN s.[Status] END ASC,
        CASE WHEN @SortBy = 'status'    AND @SortDir = 'desc' THEN s.[Status] END DESC,
        CASE WHEN @SortBy = 'createdAt' AND @SortDir = 'asc'  THEN s.[CreatedAt] END ASC,
        CASE WHEN @SortBy = 'createdAt' AND @SortDir = 'desc' THEN s.[CreatedAt] END DESC,
        CASE WHEN @SortBy NOT IN ('storeName', 'status', 'createdAt') AND @SortDir = 'asc'  THEN ISNULL(s.[SubmittedAt], s.[CreatedAt]) END ASC,
        CASE WHEN @SortBy NOT IN ('storeName', 'status', 'createdAt') AND @SortDir = 'desc' THEN ISNULL(s.[SubmittedAt], s.[CreatedAt]) END DESC,
        s.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount] FROM @Ids;
END
GO

-- Stored Procedures/sellers/usp_Seller_StatusCounts.sql
-- Number of sellers per status (for the admin filter tabs). Every status is returned, with 0 when empty.
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_StatusCounts]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT v.[Status], COUNT(s.[Id]) AS [Count]
    FROM (VALUES (1), (2), (3), (4), (5), (6), (7)) AS v ([Status])
    LEFT JOIN [sellers].[Sellers] s ON s.[Status] = v.[Status]
    GROUP BY v.[Status]
    ORDER BY v.[Status];
END
GO

-- Stored Procedures/sellers/usp_Seller_IsSlugAvailable.sql
-- True when no other seller uses @Slug (used by the store profile form while typing).
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_IsSlugAvailable]
    @Slug     VARCHAR (120),
    @SellerId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT CAST(CASE WHEN EXISTS (
        SELECT 1 FROM [sellers].[Sellers] WHERE [Slug] = LOWER(LTRIM(RTRIM(@Slug))) AND (@SellerId IS NULL OR [Id] <> @SellerId)
    ) THEN 0 ELSE 1 END AS BIT) AS [IsAvailable];
END
GO

PRINT N'Phase 2 deployment complete.';
GO
