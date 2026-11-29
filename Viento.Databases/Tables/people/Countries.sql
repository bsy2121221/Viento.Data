-- Master: countries. Only India is active for now.
CREATE TABLE [people].[Countries]
(
    [Id]        SMALLINT       IDENTITY (1, 1) NOT NULL,
    [IsoCode]   CHAR (2)       NOT NULL,
    [Name]      NVARCHAR (100) NOT NULL,
    [PhoneCode] VARCHAR (5)    NOT NULL,
    [IsActive]  BIT            NOT NULL CONSTRAINT [DF_Countries_IsActive] DEFAULT (1),
    CONSTRAINT [PK_Countries] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UQ_Countries_IsoCode] UNIQUE NONCLUSTERED ([IsoCode] ASC)
);
GO
