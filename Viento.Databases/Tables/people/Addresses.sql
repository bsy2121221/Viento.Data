-- A location only. No owner columns: ownership lives in link tables (PersonAddresses, later SellerAddresses).
-- Pincode is stored as the 6-digit code (validated against people.Pincodes when it exists there), so an
-- address can still be saved while the PIN master is only partly loaded.
CREATE TABLE [people].[Addresses]
(
    [Id]        BIGINT          IDENTITY (1, 1) NOT NULL,
    [Line1]     NVARCHAR (200)  NOT NULL,
    [Line2]     NVARCHAR (200)  NULL,
    [Landmark]  NVARCHAR (100)  NULL,
    [City]      NVARCHAR (100)  NOT NULL,
    [StateId]   INT             NOT NULL,
    [Pincode]   CHAR (6)        NOT NULL,
    [CountryId] SMALLINT        NOT NULL,
    [Latitude]  DECIMAL (9, 6)  NULL,
    [Longitude] DECIMAL (9, 6)  NULL,
    [CreatedAt] DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Addresses_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] BIGINT          NULL,
    [UpdatedAt] DATETIME2 (3)   NULL,
    [UpdatedBy] BIGINT          NULL,
    [RowVer]    ROWVERSION      NOT NULL,
    CONSTRAINT [PK_Addresses] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_Addresses_States] FOREIGN KEY ([StateId]) REFERENCES [people].[States] ([Id]),
    CONSTRAINT [FK_Addresses_Countries] FOREIGN KEY ([CountryId]) REFERENCES [people].[Countries] ([Id]),
    CONSTRAINT [CK_Addresses_Pincode] CHECK ([Pincode] LIKE '[1-9][0-9][0-9][0-9][0-9][0-9]')
);
GO
