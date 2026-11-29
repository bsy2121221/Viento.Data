-- Master: states and union territories. GstStateCode is the 2-digit code used in GSTINs and invoices.
CREATE TABLE [people].[States]
(
    [Id]           INT            IDENTITY (1, 1) NOT NULL,
    [CountryId]    SMALLINT       NOT NULL,
    [Code]         VARCHAR (5)    NOT NULL,
    [Name]         NVARCHAR (100) NOT NULL,
    [GstStateCode] CHAR (2)       NULL,
    [IsUnionTerritory] BIT        NOT NULL CONSTRAINT [DF_States_IsUnionTerritory] DEFAULT (0),
    [IsActive]     BIT            NOT NULL CONSTRAINT [DF_States_IsActive] DEFAULT (1),
    CONSTRAINT [PK_States] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_States_Countries] FOREIGN KEY ([CountryId]) REFERENCES [people].[Countries] ([Id]),
    CONSTRAINT [UQ_States_Country_Code] UNIQUE NONCLUSTERED ([CountryId] ASC, [Code] ASC)
);
GO
