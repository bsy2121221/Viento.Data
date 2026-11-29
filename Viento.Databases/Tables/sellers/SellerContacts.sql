-- (link) People connected to a seller. Role: 1 = Owner, 2 = Signatory, 3 = Support.
-- The owner row is added when the seller account is created (the owner's person from identity.Users).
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
GO
