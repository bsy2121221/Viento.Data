-- Allowed values of an attribute (Red, Blue / S, M, L / Cotton ...). ColourHex is used when InputType = 2.
-- Values are never deleted (variants and orders refer to them); set IsActive = 0 to retire one.
CREATE TABLE [catalog].[AttributeValues]
(
    [Id]          INT           IDENTITY (1, 1) NOT NULL,
    [AttributeId] INT           NOT NULL,
    [Value]       NVARCHAR (60) NOT NULL,
    [Slug]        VARCHAR (60)  NOT NULL,
    [ColourHex]   CHAR (7)      NULL,
    [SortOrder]   INT           NOT NULL CONSTRAINT [DF_AttributeValues_SortOrder] DEFAULT (0),
    [IsActive]    BIT           NOT NULL CONSTRAINT [DF_AttributeValues_IsActive] DEFAULT (1),
    [CreatedAt]   DATETIME2 (3) NOT NULL CONSTRAINT [DF_AttributeValues_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_AttributeValues] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_AttributeValues_Attributes] FOREIGN KEY ([AttributeId]) REFERENCES [catalog].[Attributes] ([Id]),
    CONSTRAINT [UQ_AttributeValues_Slug] UNIQUE NONCLUSTERED ([AttributeId] ASC, [Slug] ASC),
    CONSTRAINT [CK_AttributeValues_Slug] CHECK ([Slug] NOT LIKE '%[^a-z0-9-]%'),
    CONSTRAINT [CK_AttributeValues_ColourHex] CHECK ([ColourHex] IS NULL OR [ColourHex] LIKE '#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]')
);
GO
