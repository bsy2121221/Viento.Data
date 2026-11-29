-- (link) A seller's addresses. The location itself is a people.Addresses row (no owner columns there).
-- Type: 1 = Registered, 2 = Pickup, 3 = Return. One active address per type.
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
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_SellerAddresses_OnePerType]
    ON [sellers].[SellerAddresses] ([SellerId] ASC, [Type] ASC)
    WHERE ([IsDeleted] = 0);
GO
