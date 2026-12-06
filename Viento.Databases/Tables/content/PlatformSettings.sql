-- Platform settings edited by admins (settings.manage): support contact details, announcement bar, social links,
-- WhatsApp chat and so on. Keys are seeded; admins change values only.
-- ValueType: 'text', 'multiline' (one entry per line), 'bool' ('true'/'false'), 'int', 'url', 'email', 'phone'.
-- IsPublic = 1: sent to the storefront (GET /settings). Private settings are visible to admins only.
CREATE TABLE [content].[PlatformSettings]
(
    [Key]         VARCHAR (80)    NOT NULL,
    [Value]       NVARCHAR (2000) NOT NULL CONSTRAINT [DF_PlatformSettings_Value] DEFAULT (N''),
    [ValueType]   VARCHAR (10)    NOT NULL CONSTRAINT [DF_PlatformSettings_ValueType] DEFAULT ('text'),
    [GroupName]   VARCHAR (30)    NOT NULL,
    [Label]       NVARCHAR (100)  NOT NULL,
    [Description] NVARCHAR (300)  NULL,
    [IsPublic]    BIT             NOT NULL CONSTRAINT [DF_PlatformSettings_IsPublic] DEFAULT (0),
    [SortOrder]   INT             NOT NULL CONSTRAINT [DF_PlatformSettings_SortOrder] DEFAULT (0),
    [UpdatedAt]   DATETIME2 (3)   NULL,
    [UpdatedBy]   BIGINT          NULL,
    [RowVer]      ROWVERSION      NOT NULL,
    CONSTRAINT [PK_PlatformSettings] PRIMARY KEY CLUSTERED ([Key] ASC),
    CONSTRAINT [CK_PlatformSettings_ValueType] CHECK ([ValueType] IN ('text', 'multiline', 'bool', 'int', 'url', 'email', 'phone')),
    CONSTRAINT [CK_PlatformSettings_Key] CHECK ([Key] NOT LIKE '%[^a-zA-Z0-9._]%')
);
GO
