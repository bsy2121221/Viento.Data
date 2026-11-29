-- A human being. No login data here (that is identity.Users). A person without a login is allowed
-- (e.g. a seller's authorised signatory).
-- Gender: 1 = Male, 2 = Female, 3 = Other, 4 = Prefer not to say.
CREATE TABLE [people].[Persons]
(
    [Id]              BIGINT         IDENTITY (1, 1) NOT NULL,
    [FirstName]       NVARCHAR (100) NULL,
    [LastName]        NVARCHAR (100) NULL,
    [Gender]          TINYINT        NULL,
    [DateOfBirth]     DATE           NULL,
    [ProfileImageUrl] NVARCHAR (500) NULL,
    [Email]           NVARCHAR (256) NULL,
    [AlternateMobile] VARCHAR (16)   NULL,
    [CreatedAt]       DATETIME2 (3)  NOT NULL CONSTRAINT [DF_Persons_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]       BIGINT         NULL,
    [UpdatedAt]       DATETIME2 (3)  NULL,
    [UpdatedBy]       BIGINT         NULL,
    [RowVer]          ROWVERSION     NOT NULL,
    CONSTRAINT [PK_Persons] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [CK_Persons_Gender] CHECK ([Gender] IS NULL OR [Gender] BETWEEN 1 AND 4)
);
GO
