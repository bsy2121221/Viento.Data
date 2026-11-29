-- (link) Which attributes apply to a category. A category also inherits the attributes of its parents.
CREATE TABLE [catalog].[CategoryAttributes]
(
    [CategoryId]  INT NOT NULL,
    [AttributeId] INT NOT NULL,
    [IsRequired]  BIT NOT NULL CONSTRAINT [DF_CategoryAttributes_IsRequired] DEFAULT (0),
    [SortOrder]   INT NOT NULL CONSTRAINT [DF_CategoryAttributes_SortOrder] DEFAULT (0),
    CONSTRAINT [PK_CategoryAttributes] PRIMARY KEY CLUSTERED ([CategoryId] ASC, [AttributeId] ASC),
    CONSTRAINT [FK_CategoryAttributes_Categories] FOREIGN KEY ([CategoryId]) REFERENCES [catalog].[Categories] ([Id]),
    CONSTRAINT [FK_CategoryAttributes_Attributes] FOREIGN KEY ([AttributeId]) REFERENCES [catalog].[Attributes] ([Id])
);
GO
