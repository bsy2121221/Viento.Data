-- KYC documents. Files live in private storage (FileKey) and are never served by a public URL.
-- DocType: 1 = GstCertificate, 2 = PanCard, 3 = CancelledCheque, 4 = AddressProof, 5 = Other.
-- Status: 1 = Pending, 2 = Approved, 3 = Rejected. A re-upload soft-deletes the previous file of that type.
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
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_SellerDocuments_OnePerType]
    ON [sellers].[SellerDocuments] ([SellerId] ASC, [DocType] ASC)
    WHERE ([IsDeleted] = 0);
GO
