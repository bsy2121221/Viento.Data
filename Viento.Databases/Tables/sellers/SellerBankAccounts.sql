-- Payout bank account. The account number is encrypted by the API (ASP.NET Data Protection) before it reaches
-- the database; only the last 4 digits are stored in clear. AccountNoHash (keyed HMAC) allows duplicate checks
-- without decrypting. A replaced account is soft-deleted so payouts already made can still be traced.
-- AccountType: 1 = Savings, 2 = Current.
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
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_SellerBankAccounts_OnePrimary]
    ON [sellers].[SellerBankAccounts] ([SellerId] ASC)
    WHERE ([IsPrimary] = 1 AND [IsDeleted] = 0);
GO

CREATE NONCLUSTERED INDEX [IX_SellerBankAccounts_Hash]
    ON [sellers].[SellerBankAccounts] ([AccountNoHash] ASC)
    WHERE ([IsDeleted] = 0);
GO
