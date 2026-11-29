-- (link) A person's address book entry. Label: 1 = Home, 2 = Work, 3 = Other.
-- Soft-deleted so the Address row can still be referenced by history; at most one default per person.
CREATE TABLE [people].[PersonAddresses]
(
    [Id]            BIGINT         IDENTITY (1, 1) NOT NULL,
    [PersonId]      BIGINT         NOT NULL,
    [AddressId]     BIGINT         NOT NULL,
    [Label]         TINYINT        NOT NULL CONSTRAINT [DF_PersonAddresses_Label] DEFAULT (1),
    [ContactName]   NVARCHAR (150) NOT NULL,
    [ContactMobile] VARCHAR (16)   NOT NULL,
    [IsDefault]     BIT            NOT NULL CONSTRAINT [DF_PersonAddresses_IsDefault] DEFAULT (0),
    [IsDeleted]     BIT            NOT NULL CONSTRAINT [DF_PersonAddresses_IsDeleted] DEFAULT (0),
    [DeletedAt]     DATETIME2 (3)  NULL,
    [CreatedAt]     DATETIME2 (3)  NOT NULL CONSTRAINT [DF_PersonAddresses_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]     BIGINT         NULL,
    [UpdatedAt]     DATETIME2 (3)  NULL,
    [UpdatedBy]     BIGINT         NULL,
    [RowVer]        ROWVERSION     NOT NULL,
    CONSTRAINT [PK_PersonAddresses] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_PersonAddresses_Persons] FOREIGN KEY ([PersonId]) REFERENCES [people].[Persons] ([Id]),
    CONSTRAINT [FK_PersonAddresses_Addresses] FOREIGN KEY ([AddressId]) REFERENCES [people].[Addresses] ([Id]),
    CONSTRAINT [CK_PersonAddresses_Label] CHECK ([Label] BETWEEN 1 AND 3)
);
GO

CREATE NONCLUSTERED INDEX [IX_PersonAddresses_Person]
    ON [people].[PersonAddresses] ([PersonId] ASC)
    INCLUDE ([IsDefault])
    WHERE ([IsDeleted] = 0);
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_PersonAddresses_OneDefault]
    ON [people].[PersonAddresses] ([PersonId] ASC)
    WHERE ([IsDefault] = 1 AND [IsDeleted] = 0);
GO
