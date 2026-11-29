-- Product attributes with a fixed list of values (Colour, Size, Material ...). Free-text specs are ProductSpecs.
-- InputType: 1 = Text (chips), 2 = Colour (swatches; values carry ColourHex).
-- IsVariantAxis: the values tell variants apart (Colour, Size). Otherwise the values describe the whole product.
-- IsFilterable: shown as a filter on the storefront.
CREATE TABLE [catalog].[Attributes]
(
    [Id]            INT           IDENTITY (1, 1) NOT NULL,
    [Code]          VARCHAR (40)  NOT NULL,
    [Name]          NVARCHAR (60) NOT NULL,
    [InputType]     TINYINT       NOT NULL CONSTRAINT [DF_Attributes_InputType] DEFAULT (1),
    [IsVariantAxis] BIT           NOT NULL CONSTRAINT [DF_Attributes_IsVariantAxis] DEFAULT (0),
    [IsFilterable]  BIT           NOT NULL CONSTRAINT [DF_Attributes_IsFilterable] DEFAULT (1),
    [SortOrder]     INT           NOT NULL CONSTRAINT [DF_Attributes_SortOrder] DEFAULT (0),
    [IsActive]      BIT           NOT NULL CONSTRAINT [DF_Attributes_IsActive] DEFAULT (1),
    [CreatedAt]     DATETIME2 (3) NOT NULL CONSTRAINT [DF_Attributes_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]     BIGINT        NULL,
    [UpdatedAt]     DATETIME2 (3) NULL,
    [UpdatedBy]     BIGINT        NULL,
    [RowVer]        ROWVERSION    NOT NULL,
    CONSTRAINT [PK_Attributes] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UQ_Attributes_Code] UNIQUE NONCLUSTERED ([Code] ASC),
    CONSTRAINT [CK_Attributes_Code] CHECK ([Code] NOT LIKE '%[^a-z0-9-]%'),
    CONSTRAINT [CK_Attributes_InputType] CHECK ([InputType] IN (1, 2))
);
GO
