-- Master: roles. Names must match Viento.Auth.Authorization.Roles.
CREATE TABLE [identity].[Roles]
(
    [Id]          TINYINT        NOT NULL,
    [Name]        VARCHAR (50)   NOT NULL,
    [Description] NVARCHAR (200) NULL,
    CONSTRAINT [PK_Roles] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UQ_Roles_Name] UNIQUE NONCLUSTERED ([Name] ASC)
);
GO
