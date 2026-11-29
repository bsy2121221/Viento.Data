-- Legal and tax details of a seller (1:1 with Sellers).
-- BusinessType: 1 = Individual, 2 = Proprietorship, 3 = Partnership, 4 = LLP, 5 = PrivateLimited, 6 = PublicLimited, 7 = Other.
-- Either Gstin or EnrolmentId (GST enrolment id for non-GST sellers) is required.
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
GO

-- A GSTIN can belong to only one seller account.
CREATE UNIQUE NONCLUSTERED INDEX [UX_SellerBusinessDetails_Gstin]
    ON [sellers].[SellerBusinessDetails] ([Gstin] ASC)
    WHERE ([Gstin] IS NOT NULL);
GO
