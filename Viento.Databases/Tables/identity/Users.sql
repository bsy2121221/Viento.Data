-- Login identity only. Human details live in people.Persons (PersonId).
-- Customers and sellers sign in with mobile + OTP (no password). Admins use Email + PasswordHash + OTP.
-- Status: 1 = Active, 2 = Blocked, 3 = Deleted.
CREATE TABLE [identity].[Users]
(
    [Id]                BIGINT           IDENTITY (1, 1) NOT NULL,
    [PersonId]          BIGINT           NULL,
    [MobileE164]        VARCHAR (16)     NOT NULL,
    [MobileVerifiedAt]  DATETIME2 (3)    NULL,
    [Email]             NVARCHAR (256)   NULL,
    [EmailVerifiedAt]   DATETIME2 (3)    NULL,
    [PasswordHash]      VARCHAR (100)    NULL,
    [Status]            TINYINT          NOT NULL CONSTRAINT [DF_Users_Status] DEFAULT (1),
    [SecurityStamp]     UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_Users_SecurityStamp] DEFAULT (NEWID()),
    [FailedLoginCount]  TINYINT          NOT NULL CONSTRAINT [DF_Users_FailedLoginCount] DEFAULT (0),
    [LockoutEndAt]      DATETIME2 (3)    NULL,
    [LastLoginAt]       DATETIME2 (3)    NULL,
    [CreatedAt]         DATETIME2 (3)    NOT NULL CONSTRAINT [DF_Users_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]         BIGINT           NULL,
    [UpdatedAt]         DATETIME2 (3)    NULL,
    [UpdatedBy]         BIGINT           NULL,
    [RowVer]            ROWVERSION       NOT NULL,
    CONSTRAINT [PK_Users] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_Users_Persons] FOREIGN KEY ([PersonId]) REFERENCES [people].[Persons] ([Id]),
    CONSTRAINT [UQ_Users_MobileE164] UNIQUE NONCLUSTERED ([MobileE164] ASC),
    CONSTRAINT [CK_Users_Status] CHECK ([Status] IN (1, 2, 3)),
    CONSTRAINT [CK_Users_MobileE164] CHECK ([MobileE164] LIKE '+[1-9]%')
);
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_Users_Email]
    ON [identity].[Users] ([Email] ASC)
    WHERE ([Email] IS NOT NULL);
GO

CREATE NONCLUSTERED INDEX [IX_Users_PersonId]
    ON [identity].[Users] ([PersonId] ASC)
    WHERE ([PersonId] IS NOT NULL);
GO
