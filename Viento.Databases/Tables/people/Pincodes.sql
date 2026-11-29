-- Master: Indian PIN codes. Used for address auto-fill (city/state) and, from Phase 4, delivery and COD serviceability.
-- A sample set is seeded; import the full India Post list later (see Seed/people.Pincodes.sql).
CREATE TABLE [people].[Pincodes]
(
    [Id]             INT            IDENTITY (1, 1) NOT NULL,
    [Pincode]        CHAR (6)       NOT NULL,
    [City]           NVARCHAR (100) NOT NULL,
    [District]       NVARCHAR (100) NOT NULL,
    [StateId]        INT            NOT NULL,
    [IsServiceable]  BIT            NOT NULL CONSTRAINT [DF_Pincodes_IsServiceable] DEFAULT (1),
    [IsCodAvailable] BIT            NOT NULL CONSTRAINT [DF_Pincodes_IsCodAvailable] DEFAULT (1),
    [UpdatedAt]      DATETIME2 (3)  NOT NULL CONSTRAINT [DF_Pincodes_UpdatedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_Pincodes] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_Pincodes_States] FOREIGN KEY ([StateId]) REFERENCES [people].[States] ([Id]),
    CONSTRAINT [UQ_Pincodes_Pincode] UNIQUE NONCLUSTERED ([Pincode] ASC),
    CONSTRAINT [CK_Pincodes_Pincode] CHECK ([Pincode] LIKE '[1-9][0-9][0-9][0-9][0-9][0-9]')
);
GO
