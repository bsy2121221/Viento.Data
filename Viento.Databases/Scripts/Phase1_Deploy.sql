/* =====================================================================
   VIENTO - Phase 1 deployment script (Identity, People and Masters)
   Run in SSMS against the Viento database, after the earlier phase scripts.
   Safe to run more than once: schemas, tables and indexes are created only if missing,
   procedures use CREATE OR ALTER, seed data uses MERGE.
   Generated from the individual files in this project; edit those, not this file.
   ===================================================================== */
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT N'--- Tables ---';
GO

-- Tables/people/Countries.sql
IF OBJECT_ID(N'[people].[Countries]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [people].[Countries]';
END
GO

-- Tables/people/States.sql
IF OBJECT_ID(N'[people].[States]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [people].[States]';
END
GO

-- Tables/people/Pincodes.sql
IF OBJECT_ID(N'[people].[Pincodes]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [people].[Pincodes]';
END
GO

-- Tables/people/Persons.sql
IF OBJECT_ID(N'[people].[Persons]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [people].[Persons]';
END
GO

-- Tables/people/Addresses.sql
IF OBJECT_ID(N'[people].[Addresses]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [people].[Addresses]';
END
GO

-- Tables/people/PersonAddresses.sql
IF OBJECT_ID(N'[people].[PersonAddresses]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [people].[PersonAddresses]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PersonAddresses_Person' AND object_id = OBJECT_ID(N'[people].[PersonAddresses]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_PersonAddresses_Person]
        ON [people].[PersonAddresses] ([PersonId] ASC)
        INCLUDE ([IsDefault])
        WHERE ([IsDeleted] = 0);
    PRINT N'Created index IX_PersonAddresses_Person';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_PersonAddresses_OneDefault' AND object_id = OBJECT_ID(N'[people].[PersonAddresses]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_PersonAddresses_OneDefault]
        ON [people].[PersonAddresses] ([PersonId] ASC)
        WHERE ([IsDefault] = 1 AND [IsDeleted] = 0);
    PRINT N'Created index UX_PersonAddresses_OneDefault';
END
GO

-- Tables/identity/Roles.sql
IF OBJECT_ID(N'[identity].[Roles]', N'U') IS NULL
BEGIN
    CREATE TABLE [identity].[Roles]
    (
        [Id]          TINYINT        NOT NULL,
        [Name]        VARCHAR (50)   NOT NULL,
        [Description] NVARCHAR (200) NULL,
        CONSTRAINT [PK_Roles] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [UQ_Roles_Name] UNIQUE NONCLUSTERED ([Name] ASC)
    );
    PRINT N'Created [identity].[Roles]';
END
GO

-- Tables/identity/Permissions.sql
IF OBJECT_ID(N'[identity].[Permissions]', N'U') IS NULL
BEGIN
    CREATE TABLE [identity].[Permissions]
    (
        [Id]          SMALLINT       IDENTITY (1, 1) NOT NULL,
        [Code]        VARCHAR (100)  NOT NULL,
        [Description] NVARCHAR (200) NULL,
        CONSTRAINT [PK_Permissions] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [UQ_Permissions_Code] UNIQUE NONCLUSTERED ([Code] ASC)
    );
    PRINT N'Created [identity].[Permissions]';
END
GO

-- Tables/identity/RolePermissions.sql
IF OBJECT_ID(N'[identity].[RolePermissions]', N'U') IS NULL
BEGIN
    CREATE TABLE [identity].[RolePermissions]
    (
        [RoleId]       TINYINT  NOT NULL,
        [PermissionId] SMALLINT NOT NULL,
        CONSTRAINT [PK_RolePermissions] PRIMARY KEY CLUSTERED ([RoleId] ASC, [PermissionId] ASC),
        CONSTRAINT [FK_RolePermissions_Roles] FOREIGN KEY ([RoleId]) REFERENCES [identity].[Roles] ([Id]),
        CONSTRAINT [FK_RolePermissions_Permissions] FOREIGN KEY ([PermissionId]) REFERENCES [identity].[Permissions] ([Id])
    );
    PRINT N'Created [identity].[RolePermissions]';
END
GO

-- Tables/identity/Users.sql
IF OBJECT_ID(N'[identity].[Users]', N'U') IS NULL
BEGIN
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
    PRINT N'Created [identity].[Users]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Users_Email' AND object_id = OBJECT_ID(N'[identity].[Users]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_Users_Email]
        ON [identity].[Users] ([Email] ASC)
        WHERE ([Email] IS NOT NULL);
    PRINT N'Created index UX_Users_Email';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Users_PersonId' AND object_id = OBJECT_ID(N'[identity].[Users]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Users_PersonId]
        ON [identity].[Users] ([PersonId] ASC)
        WHERE ([PersonId] IS NOT NULL);
    PRINT N'Created index IX_Users_PersonId';
END
GO

-- Tables/identity/UserRoles.sql
IF OBJECT_ID(N'[identity].[UserRoles]', N'U') IS NULL
BEGIN
    CREATE TABLE [identity].[UserRoles]
    (
        [UserId]    BIGINT        NOT NULL,
        [RoleId]    TINYINT       NOT NULL,
        [CreatedAt] DATETIME2 (3) NOT NULL CONSTRAINT [DF_UserRoles_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy] BIGINT        NULL,
        CONSTRAINT [PK_UserRoles] PRIMARY KEY CLUSTERED ([UserId] ASC, [RoleId] ASC),
        CONSTRAINT [FK_UserRoles_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [FK_UserRoles_Roles] FOREIGN KEY ([RoleId]) REFERENCES [identity].[Roles] ([Id])
    );
    PRINT N'Created [identity].[UserRoles]';
END
GO

-- Tables/identity/OtpRequests.sql
IF OBJECT_ID(N'[identity].[OtpRequests]', N'U') IS NULL
BEGIN
    CREATE TABLE [identity].[OtpRequests]
    (
        [Id]          UNIQUEIDENTIFIER NOT NULL,
        [MobileE164]  VARCHAR (16)     NOT NULL,
        [Purpose]     TINYINT          NOT NULL,
        [UserId]      BIGINT           NULL,
        [OtpHash]     CHAR (64)        NOT NULL,
        [ExpiresAt]   DATETIME2 (3)    NOT NULL,
        [Attempts]    TINYINT          NOT NULL CONSTRAINT [DF_OtpRequests_Attempts] DEFAULT (0),
        [MaxAttempts] TINYINT          NOT NULL CONSTRAINT [DF_OtpRequests_MaxAttempts] DEFAULT (5),
        [ConsumedAt]  DATETIME2 (3)    NULL,
        [SupersededAt] DATETIME2 (3)   NULL,
        [IpHash]      CHAR (64)        NULL,
        [CreatedAt]   DATETIME2 (3)    NOT NULL CONSTRAINT [DF_OtpRequests_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_OtpRequests] PRIMARY KEY NONCLUSTERED ([Id] ASC),
        CONSTRAINT [FK_OtpRequests_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [CK_OtpRequests_Purpose] CHECK ([Purpose] BETWEEN 1 AND 5)
    );
    PRINT N'Created [identity].[OtpRequests]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'CIX_OtpRequests_CreatedAt' AND object_id = OBJECT_ID(N'[identity].[OtpRequests]'))
BEGIN
    CREATE CLUSTERED INDEX [CIX_OtpRequests_CreatedAt]
        ON [identity].[OtpRequests] ([CreatedAt] ASC);
    PRINT N'Created index CIX_OtpRequests_CreatedAt';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_OtpRequests_Mobile' AND object_id = OBJECT_ID(N'[identity].[OtpRequests]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_OtpRequests_Mobile]
        ON [identity].[OtpRequests] ([MobileE164] ASC, [CreatedAt] DESC)
        INCLUDE ([Purpose], [ConsumedAt], [SupersededAt]);
    PRINT N'Created index IX_OtpRequests_Mobile';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_OtpRequests_IpHash' AND object_id = OBJECT_ID(N'[identity].[OtpRequests]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_OtpRequests_IpHash]
        ON [identity].[OtpRequests] ([IpHash] ASC, [CreatedAt] DESC)
        WHERE ([IpHash] IS NOT NULL);
    PRINT N'Created index IX_OtpRequests_IpHash';
END
GO

-- Tables/identity/RefreshTokens.sql
IF OBJECT_ID(N'[identity].[RefreshTokens]', N'U') IS NULL
BEGIN
    CREATE TABLE [identity].[RefreshTokens]
    (
        [Id]             BIGINT         IDENTITY (1, 1) NOT NULL,
        [UserId]         BIGINT         NOT NULL,
        [TokenHash]      CHAR (64)      NOT NULL,
        [ExpiresAt]      DATETIME2 (3)  NOT NULL,
        [CreatedAt]      DATETIME2 (3)  NOT NULL CONSTRAINT [DF_RefreshTokens_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [RevokedAt]      DATETIME2 (3)  NULL,
        [RevokedReason]  VARCHAR (30)   NULL,
        [ReplacedByHash] CHAR (64)      NULL,
        [DeviceInfo]     NVARCHAR (256) NULL,
        [IpHash]         CHAR (64)      NULL,
        CONSTRAINT [PK_RefreshTokens] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_RefreshTokens_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [UQ_RefreshTokens_TokenHash] UNIQUE NONCLUSTERED ([TokenHash] ASC)
    );
    PRINT N'Created [identity].[RefreshTokens]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_RefreshTokens_User_Active' AND object_id = OBJECT_ID(N'[identity].[RefreshTokens]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_RefreshTokens_User_Active]
        ON [identity].[RefreshTokens] ([UserId] ASC)
        WHERE ([RevokedAt] IS NULL);
    PRINT N'Created index IX_RefreshTokens_User_Active';
END
GO

-- Tables/identity/LoginAudit.sql
IF OBJECT_ID(N'[identity].[LoginAudit]', N'U') IS NULL
BEGIN
    CREATE TABLE [identity].[LoginAudit]
    (
        [Id]            BIGINT         IDENTITY (1, 1) NOT NULL,
        [UserId]        BIGINT         NULL,
        [Identifier]    NVARCHAR (256) NULL,
        [Method]        TINYINT        NOT NULL,
        [Success]       BIT            NOT NULL,
        [FailureReason] VARCHAR (50)   NULL,
        [IpHash]        CHAR (64)      NULL,
        [UserAgent]     NVARCHAR (256) NULL,
        [At]            DATETIME2 (3)  NOT NULL CONSTRAINT [DF_LoginAudit_At] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_LoginAudit] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [CK_LoginAudit_Method] CHECK ([Method] BETWEEN 1 AND 4)
    );
    PRINT N'Created [identity].[LoginAudit]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_LoginAudit_User' AND object_id = OBJECT_ID(N'[identity].[LoginAudit]'))
BEGIN
    CREATE NONCLUSTERED INDEX [IX_LoginAudit_User]
        ON [identity].[LoginAudit] ([UserId] ASC, [At] DESC)
        WHERE ([UserId] IS NOT NULL);
    PRINT N'Created index IX_LoginAudit_User';
END
GO

PRINT N'--- Stored procedures ---';
GO

-- Stored Procedures/people/usp_Person_Create.sql
-- Creates a person (all details optional, so an empty profile can be created at first sign-in).
CREATE OR ALTER PROCEDURE [people].[usp_Person_Create]
    @FirstName NVARCHAR (100) = NULL,
    @LastName  NVARCHAR (100) = NULL,
    @Email     NVARCHAR (256) = NULL,
    @CreatedBy BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO [people].[Persons] ([FirstName], [LastName], [Email], [CreatedBy])
    VALUES (NULLIF(LTRIM(RTRIM(@FirstName)), N''), NULLIF(LTRIM(RTRIM(@LastName)), N''), NULLIF(LTRIM(RTRIM(@Email)), N''), @CreatedBy);

    SELECT CAST(SCOPE_IDENTITY() AS BIGINT) AS [PersonId];
END
GO

-- Stored Procedures/people/usp_Person_GetById.sql
CREATE OR ALTER PROCEDURE [people].[usp_Person_GetById]
    @PersonId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Id], [FirstName], [LastName], [Gender], [DateOfBirth], [ProfileImageUrl], [Email], [AlternateMobile],
           [CreatedAt], [UpdatedAt], [RowVer]
    FROM [people].[Persons]
    WHERE [Id] = @PersonId;
END
GO

-- Stored Procedures/people/usp_Person_Update.sql
-- Updates profile details. @RowVer (optional) protects against overwriting a change made in another tab.
CREATE OR ALTER PROCEDURE [people].[usp_Person_Update]
    @PersonId        BIGINT,
    @FirstName       NVARCHAR (100),
    @LastName        NVARCHAR (100) = NULL,
    @Gender          TINYINT        = NULL,
    @DateOfBirth     DATE           = NULL,
    @Email           NVARCHAR (256) = NULL,
    @AlternateMobile VARCHAR (16)   = NULL,
    @RowVer          BINARY (8)     = NULL,
    @UpdatedBy       BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NULLIF(LTRIM(RTRIM(@FirstName)), N'') IS NULL
        THROW 52400, N'People.FirstNameRequired|First name is required.', 1;

    IF @DateOfBirth IS NOT NULL AND (@DateOfBirth > DATEADD(YEAR, -13, CAST(SYSUTCDATETIME() AS DATE)) OR @DateOfBirth < '1900-01-01')
        THROW 52400, N'People.InvalidDateOfBirth|Enter a valid date of birth (you must be at least 13).', 1;

    UPDATE [people].[Persons]
    SET [FirstName]       = LTRIM(RTRIM(@FirstName)),
        [LastName]        = NULLIF(LTRIM(RTRIM(@LastName)), N''),
        [Gender]          = @Gender,
        [DateOfBirth]     = @DateOfBirth,
        [Email]           = NULLIF(LTRIM(RTRIM(@Email)), N''),
        [AlternateMobile] = NULLIF(@AlternateMobile, ''),
        [UpdatedAt]       = SYSUTCDATETIME(),
        [UpdatedBy]       = @UpdatedBy
    WHERE [Id] = @PersonId
      AND (@RowVer IS NULL OR [RowVer] = @RowVer);

    IF @@ROWCOUNT = 0
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM [people].[Persons] WHERE [Id] = @PersonId)
            THROW 52404, N'People.PersonNotFound|Profile not found.', 1;
        THROW 52409, N'People.Concurrency|Your profile was changed elsewhere. Reload and try again.', 1;
    END

    EXEC [people].[usp_Person_GetById] @PersonId = @PersonId;
END
GO

-- Stored Procedures/people/usp_Country_List.sql
CREATE OR ALTER PROCEDURE [people].[usp_Country_List]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Id], [IsoCode], [Name], [PhoneCode]
    FROM [people].[Countries]
    WHERE [IsActive] = 1
    ORDER BY [Name];
END
GO

-- Stored Procedures/people/usp_State_List.sql
-- States of a country (India when @CountryId is NULL).
CREATE OR ALTER PROCEDURE [people].[usp_State_List]
    @CountryId SMALLINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @CountryId = ISNULL(@CountryId, (SELECT [Id] FROM [people].[Countries] WHERE [IsoCode] = 'IN'));

    SELECT [Id], [CountryId], [Code], [Name], [GstStateCode], [IsUnionTerritory]
    FROM [people].[States]
    WHERE [CountryId] = @CountryId AND [IsActive] = 1
    ORDER BY [Name];
END
GO

-- Stored Procedures/people/usp_Pincode_Get.sql
-- PIN code lookup for address auto-fill. Returns no row if the PIN is not in the master.
CREATE OR ALTER PROCEDURE [people].[usp_Pincode_Get]
    @Pincode CHAR (6)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.[Pincode], p.[City], p.[District], p.[StateId], s.[Name] AS [StateName], s.[Code] AS [StateCode],
           p.[IsServiceable], p.[IsCodAvailable]
    FROM [people].[Pincodes] p
    JOIN [people].[States] s ON s.[Id] = p.[StateId]
    WHERE p.[Pincode] = @Pincode;
END
GO

-- Stored Procedures/people/usp_PersonAddress_List.sql
-- A person's address book, default first. @PersonAddressId filters to one entry (used by Get).
CREATE OR ALTER PROCEDURE [people].[usp_PersonAddress_List]
    @PersonId        BIGINT,
    @PersonAddressId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        pa.[Id], pa.[Label], pa.[ContactName], pa.[ContactMobile], pa.[IsDefault],
        a.[Line1], a.[Line2], a.[Landmark], a.[City], a.[StateId], s.[Name] AS [StateName], s.[Code] AS [StateCode],
        a.[Pincode], c.[IsoCode] AS [CountryCode],
        pa.[CreatedAt], pa.[UpdatedAt], pa.[RowVer]
    FROM [people].[PersonAddresses] pa
    JOIN [people].[Addresses] a ON a.[Id] = pa.[AddressId]
    JOIN [people].[States] s ON s.[Id] = a.[StateId]
    JOIN [people].[Countries] c ON c.[Id] = a.[CountryId]
    WHERE pa.[PersonId] = @PersonId
      AND pa.[IsDeleted] = 0
      AND (@PersonAddressId IS NULL OR pa.[Id] = @PersonAddressId)
    ORDER BY pa.[IsDefault] DESC, ISNULL(pa.[UpdatedAt], pa.[CreatedAt]) DESC;
END
GO

-- Stored Procedures/people/usp_PersonAddress_Create.sql
-- Adds an address to a person's address book. The first address always becomes the default.
CREATE OR ALTER PROCEDURE [people].[usp_PersonAddress_Create]
    @PersonId      BIGINT,
    @Label         TINYINT,
    @ContactName   NVARCHAR (150),
    @ContactMobile VARCHAR (16),
    @Line1         NVARCHAR (200),
    @Line2         NVARCHAR (200) = NULL,
    @Landmark      NVARCHAR (100) = NULL,
    @City          NVARCHAR (100),
    @StateId       INT,
    @Pincode       CHAR (6),
    @IsDefault     BIT            = 0,
    @CreatedBy     BIGINT         = NULL,
    @MaxAddresses  INT            = 20
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @CountryId SMALLINT = (SELECT [CountryId] FROM [people].[States] WHERE [Id] = @StateId AND [IsActive] = 1);
    DECLARE @PinStateId INT = (SELECT [StateId] FROM [people].[Pincodes] WHERE [Pincode] = @Pincode);

    IF @CountryId IS NULL
        THROW 52400, N'People.InvalidState|Select a valid state.', 1;

    IF @PinStateId IS NOT NULL AND @PinStateId <> @StateId
        THROW 52400, N'People.PincodeStateMismatch|This PIN code does not belong to the selected state.', 1;

    IF NOT EXISTS (SELECT 1 FROM [people].[Persons] WHERE [Id] = @PersonId)
        THROW 52404, N'People.PersonNotFound|Profile not found.', 1;

    BEGIN TRAN;

    DECLARE @Count INT = (SELECT COUNT(*) FROM [people].[PersonAddresses] WITH (UPDLOCK, HOLDLOCK) WHERE [PersonId] = @PersonId AND [IsDeleted] = 0);

    IF @Count >= @MaxAddresses
        THROW 52400, N'People.AddressLimit|You can save up to 20 addresses. Delete one to add another.', 1;

    IF @Count = 0 SET @IsDefault = 1;

    IF @IsDefault = 1
        UPDATE [people].[PersonAddresses]
        SET [IsDefault] = 0, [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @CreatedBy
        WHERE [PersonId] = @PersonId AND [IsDefault] = 1 AND [IsDeleted] = 0;

    INSERT INTO [people].[Addresses] ([Line1], [Line2], [Landmark], [City], [StateId], [Pincode], [CountryId], [CreatedBy])
    VALUES (LTRIM(RTRIM(@Line1)), NULLIF(LTRIM(RTRIM(@Line2)), N''), NULLIF(LTRIM(RTRIM(@Landmark)), N''), LTRIM(RTRIM(@City)),
            @StateId, @Pincode, @CountryId, @CreatedBy);

    DECLARE @AddressId BIGINT = SCOPE_IDENTITY();

    INSERT INTO [people].[PersonAddresses] ([PersonId], [AddressId], [Label], [ContactName], [ContactMobile], [IsDefault], [CreatedBy])
    VALUES (@PersonId, @AddressId, @Label, LTRIM(RTRIM(@ContactName)), @ContactMobile, @IsDefault, @CreatedBy);

    DECLARE @PersonAddressId BIGINT = SCOPE_IDENTITY();

    COMMIT;

    EXEC [people].[usp_PersonAddress_List] @PersonId = @PersonId, @PersonAddressId = @PersonAddressId;
END
GO

-- Stored Procedures/people/usp_PersonAddress_Update.sql
-- Edits an address book entry owned by @PersonId (another person's entry returns "not found").
-- Past orders are not affected because orders keep their own address snapshot.
CREATE OR ALTER PROCEDURE [people].[usp_PersonAddress_Update]
    @PersonId        BIGINT,
    @PersonAddressId BIGINT,
    @Label           TINYINT,
    @ContactName     NVARCHAR (150),
    @ContactMobile   VARCHAR (16),
    @Line1           NVARCHAR (200),
    @Line2           NVARCHAR (200) = NULL,
    @Landmark        NVARCHAR (100) = NULL,
    @City            NVARCHAR (100),
    @StateId         INT,
    @Pincode         CHAR (6),
    @IsDefault       BIT            = 0,
    @RowVer          BINARY (8)     = NULL,
    @UpdatedBy       BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @CountryId SMALLINT = (SELECT [CountryId] FROM [people].[States] WHERE [Id] = @StateId AND [IsActive] = 1);
    DECLARE @PinStateId INT = (SELECT [StateId] FROM [people].[Pincodes] WHERE [Pincode] = @Pincode);

    IF @CountryId IS NULL
        THROW 52400, N'People.InvalidState|Select a valid state.', 1;

    IF @PinStateId IS NOT NULL AND @PinStateId <> @StateId
        THROW 52400, N'People.PincodeStateMismatch|This PIN code does not belong to the selected state.', 1;

    BEGIN TRAN;

    DECLARE @AddressId BIGINT, @CurrentRowVer BINARY (8), @WasDefault BIT;

    SELECT @AddressId = [AddressId], @CurrentRowVer = [RowVer], @WasDefault = [IsDefault]
    FROM [people].[PersonAddresses] WITH (UPDLOCK, ROWLOCK)
    WHERE [Id] = @PersonAddressId AND [PersonId] = @PersonId AND [IsDeleted] = 0;

    IF @AddressId IS NULL
        THROW 52404, N'People.AddressNotFound|Address not found.', 1;

    IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
        THROW 52409, N'People.Concurrency|This address was changed elsewhere. Reload and try again.', 1;

    -- The default can be moved to another address but not simply switched off.
    IF @WasDefault = 1 SET @IsDefault = 1;

    IF @IsDefault = 1 AND @WasDefault = 0
        UPDATE [people].[PersonAddresses]
        SET [IsDefault] = 0, [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
        WHERE [PersonId] = @PersonId AND [IsDefault] = 1 AND [IsDeleted] = 0;

    UPDATE [people].[Addresses]
    SET [Line1] = LTRIM(RTRIM(@Line1)), [Line2] = NULLIF(LTRIM(RTRIM(@Line2)), N''), [Landmark] = NULLIF(LTRIM(RTRIM(@Landmark)), N''),
        [City] = LTRIM(RTRIM(@City)), [StateId] = @StateId, [Pincode] = @Pincode, [CountryId] = @CountryId,
        [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
    WHERE [Id] = @AddressId;

    UPDATE [people].[PersonAddresses]
    SET [Label] = @Label, [ContactName] = LTRIM(RTRIM(@ContactName)), [ContactMobile] = @ContactMobile, [IsDefault] = @IsDefault,
        [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
    WHERE [Id] = @PersonAddressId;

    COMMIT;

    EXEC [people].[usp_PersonAddress_List] @PersonId = @PersonId, @PersonAddressId = @PersonAddressId;
END
GO

-- Stored Procedures/people/usp_PersonAddress_Delete.sql
-- Removes an address from the address book (soft delete). If it was the default, the most recently
-- used remaining address becomes the default.
CREATE OR ALTER PROCEDURE [people].[usp_PersonAddress_Delete]
    @PersonId        BIGINT,
    @PersonAddressId BIGINT,
    @UpdatedBy       BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @WasDefault BIT;

    BEGIN TRAN;

    SELECT @WasDefault = [IsDefault]
    FROM [people].[PersonAddresses] WITH (UPDLOCK, ROWLOCK)
    WHERE [Id] = @PersonAddressId AND [PersonId] = @PersonId AND [IsDeleted] = 0;

    IF @WasDefault IS NULL
        THROW 52404, N'People.AddressNotFound|Address not found.', 1;

    UPDATE [people].[PersonAddresses]
    SET [IsDeleted] = 1, [DeletedAt] = @Now, [IsDefault] = 0, [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
    WHERE [Id] = @PersonAddressId;

    IF @WasDefault = 1
        UPDATE TOP (1) pa
        SET [IsDefault] = 1, [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
        FROM [people].[PersonAddresses] pa
        WHERE pa.[Id] =
        (
            SELECT TOP (1) [Id]
            FROM [people].[PersonAddresses]
            WHERE [PersonId] = @PersonId AND [IsDeleted] = 0
            ORDER BY ISNULL([UpdatedAt], [CreatedAt]) DESC
        );

    COMMIT;
END
GO

-- Stored Procedures/people/usp_PersonAddress_SetDefault.sql
CREATE OR ALTER PROCEDURE [people].[usp_PersonAddress_SetDefault]
    @PersonId        BIGINT,
    @PersonAddressId BIGINT,
    @UpdatedBy       BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    IF NOT EXISTS (SELECT 1 FROM [people].[PersonAddresses] WITH (UPDLOCK, HOLDLOCK)
                   WHERE [Id] = @PersonAddressId AND [PersonId] = @PersonId AND [IsDeleted] = 0)
        THROW 52404, N'People.AddressNotFound|Address not found.', 1;

    UPDATE [people].[PersonAddresses]
    SET [IsDefault] = 0, [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
    WHERE [PersonId] = @PersonId AND [IsDefault] = 1 AND [IsDeleted] = 0 AND [Id] <> @PersonAddressId;

    UPDATE [people].[PersonAddresses]
    SET [IsDefault] = 1, [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
    WHERE [Id] = @PersonAddressId AND [IsDefault] = 0;

    COMMIT;

    EXEC [people].[usp_PersonAddress_List] @PersonId = @PersonId;
END
GO

-- Stored Procedures/identity/usp_Otp_Create.sql
-- Records a new OTP (hash only) after enforcing send limits:
--   * resend cooldown per mobile + purpose (default 30 s)
--   * max sends per mobile per hour (default 5)
--   * max sends per IP per hour (default 20)
-- Any earlier unused OTP for the same mobile + purpose is superseded, so only the latest one works.
CREATE OR ALTER PROCEDURE [identity].[usp_Otp_Create]
    @Id                  UNIQUEIDENTIFIER,
    @MobileE164          VARCHAR (16),
    @Purpose             TINYINT,
    @UserId              BIGINT        = NULL,
    @OtpHash             CHAR (64),
    @IpHash              CHAR (64)     = NULL,
    @TtlSeconds          INT           = 300,
    @MaxAttempts         TINYINT       = 5,
    @CooldownSeconds     INT           = 30,
    @MaxPerMobilePerHour INT           = 5,
    @MaxPerIpPerHour     INT           = 20
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @HourAgo DATETIME2 (3) = DATEADD(HOUR, -1, @Now);
    DECLARE @LastSentAt DATETIME2 (3);
    DECLARE @Resource NVARCHAR (100) = N'otp:' + @MobileE164;

    BEGIN TRAN;

    -- Serialise sends for the same mobile so two parallel requests cannot both pass the limits.
    EXEC sp_getapplock @Resource = @Resource, @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 5000;

    SELECT @LastSentAt = MAX([CreatedAt])
    FROM [identity].[OtpRequests]
    WHERE [MobileE164] = @MobileE164 AND [Purpose] = @Purpose AND [CreatedAt] >= @HourAgo;

    IF @LastSentAt IS NOT NULL AND DATEDIFF(SECOND, @LastSentAt, @Now) < @CooldownSeconds
    BEGIN
        DECLARE @Wait INT = @CooldownSeconds - DATEDIFF(SECOND, @LastSentAt, @Now);
        DECLARE @CooldownMsg NVARCHAR (200) = CONCAT(N'Identity.OtpCooldown|Please wait ', @Wait, N' seconds before requesting a new OTP.');
        THROW 51429, @CooldownMsg, 1;
    END

    IF (SELECT COUNT(*) FROM [identity].[OtpRequests] WHERE [MobileE164] = @MobileE164 AND [CreatedAt] >= @HourAgo) >= @MaxPerMobilePerHour
        THROW 51429, N'Identity.OtpLimitMobile|Too many OTP requests for this number. Please try again after an hour.', 1;

    IF @IpHash IS NOT NULL
       AND (SELECT COUNT(*) FROM [identity].[OtpRequests] WHERE [IpHash] = @IpHash AND [CreatedAt] >= @HourAgo) >= @MaxPerIpPerHour
        THROW 51429, N'Identity.OtpLimitIp|Too many OTP requests from your network. Please try again later.', 1;

    UPDATE [identity].[OtpRequests]
    SET [SupersededAt] = @Now
    WHERE [MobileE164] = @MobileE164
      AND [Purpose] = @Purpose
      AND [ConsumedAt] IS NULL
      AND [SupersededAt] IS NULL
      AND [ExpiresAt] > @Now;

    INSERT INTO [identity].[OtpRequests]
        ([Id], [MobileE164], [Purpose], [UserId], [OtpHash], [ExpiresAt], [MaxAttempts], [IpHash], [CreatedAt])
    VALUES
        (@Id, @MobileE164, @Purpose, @UserId, @OtpHash, DATEADD(SECOND, @TtlSeconds, @Now), @MaxAttempts, @IpHash, @Now);

    COMMIT;

    SELECT
        @Id                                AS [RequestId],
        DATEADD(SECOND, @TtlSeconds, @Now) AS [ExpiresAt],
        @CooldownSeconds                   AS [ResendAfterSeconds];
END
GO

-- Stored Procedures/identity/usp_Otp_Verify.sql
-- Verifies an OTP and consumes it on success.
-- Returns a status instead of THROW so that a wrong attempt is counted (THROW would roll the count back).
--   Result: 0 = Ok, 1 = Wrong code, 2 = Expired, 3 = Too many attempts, 4 = Not found / already used / replaced
-- @MobileE164 is optional (admin login verifies by request id only); when given it must match.
CREATE OR ALTER PROCEDURE [identity].[usp_Otp_Verify]
    @RequestId  UNIQUEIDENTIFIER,
    @MobileE164 VARCHAR (16) = NULL,
    @Purpose    TINYINT,
    @OtpHash    CHAR (64)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Result TINYINT, @AttemptsLeft INT = 0;
    DECLARE @StoredHash CHAR (64), @ExpiresAt DATETIME2 (3), @Attempts TINYINT, @MaxAttempts TINYINT,
            @ConsumedAt DATETIME2 (3), @SupersededAt DATETIME2 (3), @Mobile VARCHAR (16), @UserId BIGINT;

    BEGIN TRAN;

    SELECT
        @StoredHash   = [OtpHash],
        @ExpiresAt    = [ExpiresAt],
        @Attempts     = [Attempts],
        @MaxAttempts  = [MaxAttempts],
        @ConsumedAt   = [ConsumedAt],
        @SupersededAt = [SupersededAt],
        @Mobile       = [MobileE164],
        @UserId       = [UserId]
    FROM [identity].[OtpRequests] WITH (UPDLOCK, ROWLOCK)
    WHERE [Id] = @RequestId
      AND [Purpose] = @Purpose
      AND (@MobileE164 IS NULL OR [MobileE164] = @MobileE164);

    IF @StoredHash IS NULL OR @ConsumedAt IS NOT NULL OR @SupersededAt IS NOT NULL
        SET @Result = 4;
    ELSE IF @ExpiresAt <= @Now
        SET @Result = 2;
    ELSE IF @Attempts >= @MaxAttempts
        SET @Result = 3;
    ELSE IF @StoredHash <> @OtpHash
    BEGIN
        UPDATE [identity].[OtpRequests] SET [Attempts] = [Attempts] + 1 WHERE [Id] = @RequestId;
        SET @AttemptsLeft = @MaxAttempts - @Attempts - 1;
        SET @Result = CASE WHEN @AttemptsLeft <= 0 THEN 3 ELSE 1 END;
    END
    ELSE
    BEGIN
        UPDATE [identity].[OtpRequests] SET [ConsumedAt] = @Now, [Attempts] = [Attempts] + 1 WHERE [Id] = @RequestId;
        SET @Result = 0;
    END

    COMMIT;

    SELECT
        @Result       AS [Result],
        @AttemptsLeft AS [AttemptsLeft],
        CASE WHEN @Result = 0 THEN @Mobile END AS [MobileE164],
        CASE WHEN @Result = 0 THEN @UserId END AS [UserId];
END
GO

-- Stored Procedures/identity/usp_User_GetAuth.sql
-- Loads everything needed to sign a user in, by exactly one of @UserId, @MobileE164 or @Email.
-- Result sets: 1) user row (0 or 1), 2) role names, 3) permission codes.
-- PasswordHash is returned for the admin login check only; the API never sends it to clients.
CREATE OR ALTER PROCEDURE [identity].[usp_User_GetAuth]
    @UserId     BIGINT         = NULL,
    @MobileE164 VARCHAR (16)   = NULL,
    @Email      NVARCHAR (256) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id BIGINT =
    (
        SELECT [Id]
        FROM [identity].[Users]
        WHERE (@UserId IS NOT NULL AND [Id] = @UserId)
           OR (@UserId IS NULL AND @MobileE164 IS NOT NULL AND [MobileE164] = @MobileE164)
           OR (@UserId IS NULL AND @MobileE164 IS NULL AND @Email IS NOT NULL AND [Email] = @Email)
    );

    SELECT
        [Id], [PersonId], [MobileE164], [MobileVerifiedAt], [Email], [PasswordHash],
        [Status], [SecurityStamp], [FailedLoginCount], [LockoutEndAt], [LastLoginAt], [CreatedAt]
    FROM [identity].[Users]
    WHERE [Id] = @Id;

    SELECT r.[Name]
    FROM [identity].[UserRoles] ur
    JOIN [identity].[Roles] r ON r.[Id] = ur.[RoleId]
    WHERE ur.[UserId] = @Id
    ORDER BY r.[Id];

    SELECT DISTINCT p.[Code]
    FROM [identity].[UserRoles] ur
    JOIN [identity].[RolePermissions] rp ON rp.[RoleId] = ur.[RoleId]
    JOIN [identity].[Permissions] p ON p.[Id] = rp.[PermissionId]
    WHERE ur.[UserId] = @Id;
END
GO

-- Stored Procedures/identity/usp_User_RegisterByMobile.sql
-- Called after a successful mobile OTP. Creates the user if the mobile is new, otherwise marks the
-- mobile verified. In both cases the user gets @RoleName (e.g. Customer) if they do not have it yet.
-- @PersonId is used only when the user is created or has no person yet.
CREATE OR ALTER PROCEDURE [identity].[usp_User_RegisterByMobile]
    @MobileE164 VARCHAR (16),
    @PersonId   BIGINT      = NULL,
    @RoleName   VARCHAR (50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @UserId BIGINT, @IsNew BIT = 0;
    DECLARE @RoleId TINYINT = (SELECT [Id] FROM [identity].[Roles] WHERE [Name] = @RoleName);

    IF @RoleId IS NULL
        THROW 51400, N'Identity.UnknownRole|Unknown role.', 1;

    BEGIN TRAN;

    SELECT @UserId = [Id]
    FROM [identity].[Users] WITH (UPDLOCK, HOLDLOCK)
    WHERE [MobileE164] = @MobileE164;

    IF @UserId IS NULL
    BEGIN
        INSERT INTO [identity].[Users] ([PersonId], [MobileE164], [MobileVerifiedAt], [Status], [CreatedAt])
        VALUES (@PersonId, @MobileE164, @Now, 1, @Now);

        SET @UserId = SCOPE_IDENTITY();
        SET @IsNew = 1;
    END
    ELSE
    BEGIN
        UPDATE [identity].[Users]
        SET [MobileVerifiedAt] = ISNULL([MobileVerifiedAt], @Now),
            [PersonId]         = ISNULL([PersonId], @PersonId),
            [UpdatedAt]        = @Now
        WHERE [Id] = @UserId;
    END

    IF NOT EXISTS (SELECT 1 FROM [identity].[UserRoles] WHERE [UserId] = @UserId AND [RoleId] = @RoleId)
        INSERT INTO [identity].[UserRoles] ([UserId], [RoleId], [CreatedAt]) VALUES (@UserId, @RoleId, @Now);

    COMMIT;

    SELECT @UserId AS [UserId], @IsNew AS [IsNew];
END
GO

-- Stored Procedures/identity/usp_User_SetPerson.sql
-- Links a person record to a user that has none yet (e.g. an admin created before having a profile).
CREATE OR ALTER PROCEDURE [identity].[usp_User_SetPerson]
    @UserId   BIGINT,
    @PersonId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [identity].[Users]
    SET [PersonId] = @PersonId, [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId
    WHERE [Id] = @UserId AND [PersonId] IS NULL;

    IF @@ROWCOUNT = 0 AND NOT EXISTS (SELECT 1 FROM [identity].[Users] WHERE [Id] = @UserId)
        THROW 51404, N'Identity.UserNotFound|User not found.', 1;
END
GO

-- Stored Procedures/identity/usp_User_RecordLogin.sql
-- Successful sign-in: updates LastLoginAt, clears failed-attempt counters and writes the audit row.
-- @Method: 1 = Otp, 2 = Password, 3 = Refresh.
CREATE OR ALTER PROCEDURE [identity].[usp_User_RecordLogin]
    @UserId     BIGINT,
    @Method     TINYINT,
    @Identifier NVARCHAR (256) = NULL,
    @IpHash     CHAR (64)      = NULL,
    @UserAgent  NVARCHAR (256) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    IF @Method IN (1, 2)
        UPDATE [identity].[Users]
        SET [LastLoginAt] = @Now, [FailedLoginCount] = 0, [LockoutEndAt] = NULL
        WHERE [Id] = @UserId;

    INSERT INTO [identity].[LoginAudit] ([UserId], [Identifier], [Method], [Success], [IpHash], [UserAgent], [At])
    VALUES (@UserId, @Identifier, @Method, 1, @IpHash, LEFT(@UserAgent, 256), @Now);

    COMMIT;
END
GO

-- Stored Procedures/identity/usp_User_RecordLoginFailure.sql
-- Failed sign-in: writes the audit row and, for a known user, counts the failure.
-- After @MaxFailures failures in a row the account is locked for @LockoutMinutes.
-- Returns the lockout end time (NULL if not locked).
CREATE OR ALTER PROCEDURE [identity].[usp_User_RecordLoginFailure]
    @UserId         BIGINT         = NULL,
    @Identifier     NVARCHAR (256) = NULL,
    @Method         TINYINT,
    @Reason         VARCHAR (50),
    @IpHash         CHAR (64)      = NULL,
    @UserAgent      NVARCHAR (256) = NULL,
    @MaxFailures    TINYINT        = 5,
    @LockoutMinutes INT            = 15
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @LockoutEndAt DATETIME2 (3);

    BEGIN TRAN;

    IF @UserId IS NOT NULL
    BEGIN
        UPDATE [identity].[Users]
        SET [FailedLoginCount] = CASE WHEN [FailedLoginCount] + 1 >= @MaxFailures THEN 0 ELSE [FailedLoginCount] + 1 END,
            [LockoutEndAt]     = CASE WHEN [FailedLoginCount] + 1 >= @MaxFailures THEN DATEADD(MINUTE, @LockoutMinutes, @Now) ELSE [LockoutEndAt] END,
            @LockoutEndAt      = CASE WHEN [FailedLoginCount] + 1 >= @MaxFailures THEN DATEADD(MINUTE, @LockoutMinutes, @Now) ELSE [LockoutEndAt] END
        WHERE [Id] = @UserId;
    END

    INSERT INTO [identity].[LoginAudit] ([UserId], [Identifier], [Method], [Success], [FailureReason], [IpHash], [UserAgent], [At])
    VALUES (@UserId, @Identifier, @Method, 0, @Reason, @IpHash, LEFT(@UserAgent, 256), @Now);

    COMMIT;

    SELECT CASE WHEN @LockoutEndAt > @Now THEN @LockoutEndAt END AS [LockoutEndAt];
END
GO

-- Stored Procedures/identity/usp_User_CreateAdmin.sql
-- Creates an admin account (email + password + mobile for the login OTP). Used by the first-run
-- SuperAdmin bootstrap and by SuperAdmins creating other admins.
CREATE OR ALTER PROCEDURE [identity].[usp_User_CreateAdmin]
    @Email        NVARCHAR (256),
    @MobileE164   VARCHAR (16),
    @PasswordHash VARCHAR (100),
    @PersonId     BIGINT       = NULL,
    @RoleName     VARCHAR (50) = 'Admin',
    @CreatedBy    BIGINT       = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @RoleId TINYINT = (SELECT [Id] FROM [identity].[Roles] WHERE [Name] = @RoleName);

    IF @RoleName NOT IN ('Admin', 'SuperAdmin') OR @RoleId IS NULL
        THROW 51400, N'Identity.InvalidAdminRole|Role must be Admin or SuperAdmin.', 1;

    BEGIN TRAN;

    IF EXISTS (SELECT 1 FROM [identity].[Users] WITH (UPDLOCK, HOLDLOCK) WHERE [Email] = @Email)
        THROW 51409, N'Identity.EmailTaken|An account with this email already exists.', 1;

    IF EXISTS (SELECT 1 FROM [identity].[Users] WITH (UPDLOCK, HOLDLOCK) WHERE [MobileE164] = @MobileE164)
        THROW 51409, N'Identity.MobileTaken|This mobile number is already registered to another account.', 1;

    INSERT INTO [identity].[Users]
        ([PersonId], [MobileE164], [MobileVerifiedAt], [Email], [EmailVerifiedAt], [PasswordHash], [Status], [CreatedAt], [CreatedBy])
    VALUES
        (@PersonId, @MobileE164, @Now, @Email, @Now, @PasswordHash, 1, @Now, @CreatedBy);

    DECLARE @UserId BIGINT = SCOPE_IDENTITY();

    INSERT INTO [identity].[UserRoles] ([UserId], [RoleId], [CreatedAt], [CreatedBy])
    VALUES (@UserId, @RoleId, @Now, @CreatedBy);

    COMMIT;

    SELECT @UserId AS [UserId];
END
GO

-- Stored Procedures/identity/usp_User_ExistsAnyAdmin.sql
-- Returns 1 if at least one Admin or SuperAdmin exists. Used by the first-run SuperAdmin bootstrap.
CREATE OR ALTER PROCEDURE [identity].[usp_User_ExistsAnyAdmin]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT CAST(CASE WHEN EXISTS
    (
        SELECT 1
        FROM [identity].[UserRoles] ur
        JOIN [identity].[Roles] r ON r.[Id] = ur.[RoleId]
        WHERE r.[Name] IN ('Admin', 'SuperAdmin')
    ) THEN 1 ELSE 0 END AS BIT) AS [AnyAdmin];
END
GO

-- Stored Procedures/identity/usp_RefreshToken_Create.sql
CREATE OR ALTER PROCEDURE [identity].[usp_RefreshToken_Create]
    @UserId     BIGINT,
    @TokenHash  CHAR (64),
    @ExpiresAt  DATETIME2 (3),
    @DeviceInfo NVARCHAR (256) = NULL,
    @IpHash     CHAR (64)      = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO [identity].[RefreshTokens] ([UserId], [TokenHash], [ExpiresAt], [DeviceInfo], [IpHash])
    VALUES (@UserId, @TokenHash, @ExpiresAt, LEFT(@DeviceInfo, 256), @IpHash);
END
GO

-- Stored Procedures/identity/usp_RefreshToken_Rotate.sql
-- Exchanges a refresh token for a new one (rotation).
--   Result: 0 = Ok, 1 = Not found, 2 = Expired, 3 = Re-used after rotation (all of the user's sessions are revoked),
--           4 = Revoked (signed out, or already revoked after a detected re-use)
-- Grace window: if the token was rotated less than @GraceSeconds ago (two browser tabs refreshing at the
-- same moment), a new token is issued instead of treating it as theft.
-- Returns a status instead of THROW so the "revoke all" on re-use is not rolled back.
CREATE OR ALTER PROCEDURE [identity].[usp_RefreshToken_Rotate]
    @TokenHash    CHAR (64),
    @NewTokenHash CHAR (64),
    @NewExpiresAt DATETIME2 (3),
    @DeviceInfo   NVARCHAR (256) = NULL,
    @IpHash       CHAR (64)      = NULL,
    @GraceSeconds INT            = 20
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Id BIGINT, @UserId BIGINT, @ExpiresAt DATETIME2 (3), @RevokedAt DATETIME2 (3), @RevokedReason VARCHAR (30);
    DECLARE @Result TINYINT;

    BEGIN TRAN;

    SELECT @Id = [Id], @UserId = [UserId], @ExpiresAt = [ExpiresAt], @RevokedAt = [RevokedAt], @RevokedReason = [RevokedReason]
    FROM [identity].[RefreshTokens] WITH (UPDLOCK, ROWLOCK)
    WHERE [TokenHash] = @TokenHash;

    IF @Id IS NULL
        SET @Result = 1;
    ELSE IF @ExpiresAt <= @Now
        SET @Result = 2;
    ELSE IF @RevokedAt IS NOT NULL
    BEGIN
        IF @RevokedReason = 'Rotated' AND DATEDIFF(SECOND, @RevokedAt, @Now) <= @GraceSeconds
        BEGIN
            INSERT INTO [identity].[RefreshTokens] ([UserId], [TokenHash], [ExpiresAt], [DeviceInfo], [IpHash])
            VALUES (@UserId, @NewTokenHash, @NewExpiresAt, LEFT(@DeviceInfo, 256), @IpHash);
            SET @Result = 0;
        END
        ELSE
        BEGIN
            -- A token that was already used is being used again: assume it was stolen.
            IF @RevokedReason = 'Rotated'
            BEGIN
                UPDATE [identity].[RefreshTokens]
                SET [RevokedAt] = @Now, [RevokedReason] = 'ReuseDetected'
                WHERE [UserId] = @UserId AND [RevokedAt] IS NULL;
                SET @Result = 3;
            END
            ELSE
                SET @Result = 4;
        END
    END
    ELSE
    BEGIN
        UPDATE [identity].[RefreshTokens]
        SET [RevokedAt] = @Now, [RevokedReason] = 'Rotated', [ReplacedByHash] = @NewTokenHash
        WHERE [Id] = @Id;

        INSERT INTO [identity].[RefreshTokens] ([UserId], [TokenHash], [ExpiresAt], [DeviceInfo], [IpHash])
        VALUES (@UserId, @NewTokenHash, @NewExpiresAt, LEFT(@DeviceInfo, 256), @IpHash);

        SET @Result = 0;
    END

    COMMIT;

    SELECT @Result AS [Result], CASE WHEN @Result = 0 THEN @UserId END AS [UserId];
END
GO

-- Stored Procedures/identity/usp_RefreshToken_Revoke.sql
-- Sign out: revokes one refresh token (this device), or all active tokens of the user when @AllForUser = 1.
CREATE OR ALTER PROCEDURE [identity].[usp_RefreshToken_Revoke]
    @TokenHash  CHAR (64),
    @AllForUser BIT         = 0,
    @Reason     VARCHAR (30) = 'Logout'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @UserId BIGINT = (SELECT [UserId] FROM [identity].[RefreshTokens] WHERE [TokenHash] = @TokenHash);

    IF @UserId IS NULL RETURN;

    BEGIN TRAN;

    UPDATE [identity].[RefreshTokens]
    SET [RevokedAt] = @Now, [RevokedReason] = @Reason
    WHERE [RevokedAt] IS NULL
      AND ([TokenHash] = @TokenHash OR (@AllForUser = 1 AND [UserId] = @UserId));

    INSERT INTO [identity].[LoginAudit] ([UserId], [Method], [Success], [At])
    VALUES (@UserId, 4, 1, @Now);

    COMMIT;
END
GO

PRINT N'--- Seed data ---';
GO

-- Seed/people.Countries_States.sql
-- Seed: India and its 28 states + 8 union territories, with GST state codes. Safe to re-run.
IF NOT EXISTS (SELECT 1 FROM [people].[Countries] WHERE [IsoCode] = 'IN')
    INSERT INTO [people].[Countries] ([IsoCode], [Name], [PhoneCode]) VALUES ('IN', N'India', '+91');
GO

DECLARE @IN SMALLINT = (SELECT [Id] FROM [people].[Countries] WHERE [IsoCode] = 'IN');

MERGE [people].[States] AS t
USING (VALUES
    ('AN', N'Andaman and Nicobar Islands', '35', 1),
    ('AP', N'Andhra Pradesh',              '37', 0),
    ('AR', N'Arunachal Pradesh',           '12', 0),
    ('AS', N'Assam',                       '18', 0),
    ('BR', N'Bihar',                       '10', 0),
    ('CH', N'Chandigarh',                  '04', 1),
    ('CG', N'Chhattisgarh',                '22', 0),
    ('DH', N'Dadra and Nagar Haveli and Daman and Diu', '26', 1),
    ('DL', N'Delhi',                       '07', 1),
    ('GA', N'Goa',                         '30', 0),
    ('GJ', N'Gujarat',                     '24', 0),
    ('HR', N'Haryana',                     '06', 0),
    ('HP', N'Himachal Pradesh',            '02', 0),
    ('JK', N'Jammu and Kashmir',           '01', 1),
    ('JH', N'Jharkhand',                   '20', 0),
    ('KA', N'Karnataka',                   '29', 0),
    ('KL', N'Kerala',                      '32', 0),
    ('LA', N'Ladakh',                      '38', 1),
    ('LD', N'Lakshadweep',                 '31', 1),
    ('MP', N'Madhya Pradesh',              '23', 0),
    ('MH', N'Maharashtra',                 '27', 0),
    ('MN', N'Manipur',                     '14', 0),
    ('ML', N'Meghalaya',                   '17', 0),
    ('MZ', N'Mizoram',                     '15', 0),
    ('NL', N'Nagaland',                    '13', 0),
    ('OD', N'Odisha',                      '21', 0),
    ('PY', N'Puducherry',                  '34', 1),
    ('PB', N'Punjab',                      '03', 0),
    ('RJ', N'Rajasthan',                   '08', 0),
    ('SK', N'Sikkim',                      '11', 0),
    ('TN', N'Tamil Nadu',                  '33', 0),
    ('TG', N'Telangana',                   '36', 0),
    ('TR', N'Tripura',                     '16', 0),
    ('UP', N'Uttar Pradesh',               '09', 0),
    ('UK', N'Uttarakhand',                 '05', 0),
    ('WB', N'West Bengal',                 '19', 0)
) AS s ([Code], [Name], [GstStateCode], [IsUnionTerritory])
ON t.[CountryId] = @IN AND t.[Code] = s.[Code]
WHEN MATCHED THEN
    UPDATE SET [Name] = s.[Name], [GstStateCode] = s.[GstStateCode], [IsUnionTerritory] = s.[IsUnionTerritory]
WHEN NOT MATCHED THEN
    INSERT ([CountryId], [Code], [Name], [GstStateCode], [IsUnionTerritory])
    VALUES (@IN, s.[Code], s.[Name], s.[GstStateCode], s.[IsUnionTerritory]);
GO

-- Seed/people.Pincodes.sql
-- Seed: a sample of PIN codes (major cities) so address auto-fill can be tested.
-- For production, import the full list from the India Post "All India Pincode Directory" (data.gov.in)
-- into people.Pincodes with the same columns. Safe to re-run.
DECLARE @IN SMALLINT = (SELECT [Id] FROM [people].[Countries] WHERE [IsoCode] = 'IN');

MERGE [people].[Pincodes] AS t
USING
(
    SELECT v.[Pincode], v.[City], v.[District], st.[Id] AS [StateId]
    FROM (VALUES
        ('110001', N'New Delhi',          N'New Delhi',              'DL'),
        ('110092', N'Delhi',              N'East Delhi',             'DL'),
        ('400001', N'Mumbai',             N'Mumbai',                 'MH'),
        ('400070', N'Mumbai',             N'Mumbai Suburban',        'MH'),
        ('411001', N'Pune',               N'Pune',                   'MH'),
        ('560001', N'Bengaluru',          N'Bengaluru Urban',        'KA'),
        ('560066', N'Bengaluru',          N'Bengaluru Urban',        'KA'),
        ('600001', N'Chennai',            N'Chennai',                'TN'),
        ('641001', N'Coimbatore',         N'Coimbatore',             'TN'),
        ('500001', N'Hyderabad',          N'Hyderabad',              'TG'),
        ('500081', N'Hyderabad',          N'Rangareddy',             'TG'),
        ('700001', N'Kolkata',            N'Kolkata',                'WB'),
        ('380001', N'Ahmedabad',          N'Ahmedabad',              'GJ'),
        ('395003', N'Surat',              N'Surat',                  'GJ'),
        ('302001', N'Jaipur',             N'Jaipur',                 'RJ'),
        ('226001', N'Lucknow',            N'Lucknow',                'UP'),
        ('201301', N'Noida',              N'Gautam Buddha Nagar',    'UP'),
        ('122001', N'Gurugram',           N'Gurugram',               'HR'),
        ('160017', N'Chandigarh',         N'Chandigarh',             'CH'),
        ('682001', N'Kochi',              N'Ernakulam',              'KL'),
        ('695001', N'Thiruvananthapuram', N'Thiruvananthapuram',     'KL'),
        ('452001', N'Indore',             N'Indore',                 'MP'),
        ('462001', N'Bhopal',             N'Bhopal',                 'MP'),
        ('800001', N'Patna',              N'Patna',                  'BR'),
        ('751001', N'Bhubaneswar',        N'Khordha',                'OD'),
        ('781001', N'Guwahati',           N'Kamrup Metropolitan',    'AS'),
        ('403001', N'Panaji',             N'North Goa',              'GA'),
        ('530001', N'Visakhapatnam',      N'Visakhapatnam',          'AP'),
        ('144001', N'Jalandhar',          N'Jalandhar',              'PB'),
        ('248001', N'Dehradun',           N'Dehradun',               'UK'),
        ('834001', N'Ranchi',             N'Ranchi',                 'JH'),
        ('492001', N'Raipur',             N'Raipur',                 'CG'),
        ('190001', N'Srinagar',           N'Srinagar',               'JK'),
        ('171001', N'Shimla',             N'Shimla',                 'HP')
    ) AS v ([Pincode], [City], [District], [StateCode])
    JOIN [people].[States] st ON st.[CountryId] = @IN AND st.[Code] = v.[StateCode]
) AS s
ON t.[Pincode] = s.[Pincode]
WHEN MATCHED THEN
    UPDATE SET [City] = s.[City], [District] = s.[District], [StateId] = s.[StateId], [UpdatedAt] = SYSUTCDATETIME()
WHEN NOT MATCHED THEN
    INSERT ([Pincode], [City], [District], [StateId]) VALUES (s.[Pincode], s.[City], s.[District], s.[StateId]);
GO

-- Seed/identity.Roles_Permissions.sql
-- Seed: roles, admin permissions and which role grants what. Safe to re-run.
-- Role names must match Viento.Auth.Authorization.Roles.
MERGE [identity].[Roles] AS t
USING (VALUES
    (1, 'Customer',   N'Buys on the marketplace'),
    (2, 'Seller',     N'Sells on the marketplace (after KYC approval)'),
    (3, 'Admin',      N'Runs the marketplace'),
    (4, 'SuperAdmin', N'Admin who can also manage other admins')
) AS s ([Id], [Name], [Description])
ON t.[Id] = s.[Id]
WHEN MATCHED THEN UPDATE SET [Name] = s.[Name], [Description] = s.[Description]
WHEN NOT MATCHED THEN INSERT ([Id], [Name], [Description]) VALUES (s.[Id], s.[Name], s.[Description]);
GO

MERGE [identity].[Permissions] AS t
USING (VALUES
    ('users.manage',     N'View and block customers'),
    ('admins.manage',    N'Create and manage admin accounts'),
    ('sellers.review',   N'Review, approve, reject and suspend sellers'),
    ('catalog.manage',   N'Manage categories, brands and attributes'),
    ('catalog.approve',  N'Approve or reject seller products'),
    ('orders.manage',    N'View and manage all orders'),
    ('returns.manage',   N'Handle returns and refunds'),
    ('finance.view',     N'View commission, ledger and settlements'),
    ('finance.payout',   N'Generate settlements and mark payouts paid'),
    ('content.manage',   N'Manage banners, home sections and pages'),
    ('support.manage',   N'Handle support tickets'),
    ('reports.view',     N'View dashboards and reports'),
    ('settings.manage',  N'Change platform settings')
) AS s ([Code], [Description])
ON t.[Code] = s.[Code]
WHEN MATCHED THEN UPDATE SET [Description] = s.[Description]
WHEN NOT MATCHED THEN INSERT ([Code], [Description]) VALUES (s.[Code], s.[Description]);
GO

-- SuperAdmin: everything. Admin: everything except managing admins, payouts and settings.
MERGE [identity].[RolePermissions] AS t
USING
(
    SELECT 4 AS [RoleId], p.[Id] AS [PermissionId] FROM [identity].[Permissions] p
    UNION ALL
    SELECT 3, p.[Id] FROM [identity].[Permissions] p WHERE p.[Code] NOT IN ('admins.manage', 'finance.payout', 'settings.manage')
) AS s
ON t.[RoleId] = s.[RoleId] AND t.[PermissionId] = s.[PermissionId]
WHEN NOT MATCHED BY TARGET THEN INSERT ([RoleId], [PermissionId]) VALUES (s.[RoleId], s.[PermissionId])
WHEN NOT MATCHED BY SOURCE AND t.[RoleId] IN (3, 4) THEN DELETE;
GO

PRINT N'Phase 1 deployment complete.';
GO
