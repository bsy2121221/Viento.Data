-- A seller account. Created as a Draft right after the seller verifies their mobile (OTP first, then data).
-- One seller per user (OwnerUserId). Store details are filled in during onboarding, so they are nullable here.
-- Status: 1 = Draft, 2 = Submitted, 3 = UnderReview, 4 = ActionRequired, 5 = Approved, 6 = Rejected, 7 = Suspended.
-- SellerCode is the public, non-guessable id shown to the seller and to support (e.g. "VS7K2Q9XMP").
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
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_Sellers_Slug]
    ON [sellers].[Sellers] ([Slug] ASC)
    WHERE ([Slug] IS NOT NULL);
GO

CREATE NONCLUSTERED INDEX [IX_Sellers_Status]
    ON [sellers].[Sellers] ([Status] ASC, [SubmittedAt] DESC)
    INCLUDE ([StoreName], [OwnerUserId]);
GO
