-- Master: fine-grained admin permissions, e.g. "catalog.approve". Issued in the JWT as "perm" claims.
CREATE TABLE [identity].[Permissions]
(
    [Id]          SMALLINT       IDENTITY (1, 1) NOT NULL,
    [Code]        VARCHAR (100)  NOT NULL,
    [Description] NVARCHAR (200) NULL,
    CONSTRAINT [PK_Permissions] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UQ_Permissions_Code] UNIQUE NONCLUSTERED ([Code] ASC)
);
GO
