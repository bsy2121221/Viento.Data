-- Seller terms accepted: which version, when and from where (the IP is stored only as a keyed hash).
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
GO
