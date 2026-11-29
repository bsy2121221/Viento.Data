-- Stock per variant (one stock location per seller in Release 1). Available = OnHand - Reserved.
-- Reserved is raised by checkout reservations (Phase 4). SellerId is copied from the variant so a seller's
-- stock can be read and updated without touching the catalog.
CREATE TABLE [inventory].[Stock]
(
    [VariantId]         BIGINT        NOT NULL,
    [SellerId]          BIGINT        NOT NULL,
    [OnHand]            INT           NOT NULL CONSTRAINT [DF_Stock_OnHand] DEFAULT (0),
    [Reserved]          INT           NOT NULL CONSTRAINT [DF_Stock_Reserved] DEFAULT (0),
    [Available]         AS ([OnHand] - [Reserved]) PERSISTED,
    [LowStockThreshold] INT           NOT NULL CONSTRAINT [DF_Stock_LowStockThreshold] DEFAULT (5),
    [UpdatedAt]         DATETIME2 (3) NOT NULL CONSTRAINT [DF_Stock_UpdatedAt] DEFAULT (SYSUTCDATETIME()),
    [UpdatedBy]         BIGINT        NULL,
    [RowVer]            ROWVERSION    NOT NULL,
    CONSTRAINT [PK_Stock] PRIMARY KEY CLUSTERED ([VariantId] ASC),
    CONSTRAINT [FK_Stock_Variants] FOREIGN KEY ([VariantId]) REFERENCES [catalog].[ProductVariants] ([Id]),
    CONSTRAINT [FK_Stock_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
    CONSTRAINT [CK_Stock_OnHand] CHECK ([OnHand] >= 0 AND [OnHand] <= 1000000),
    CONSTRAINT [CK_Stock_Reserved] CHECK ([Reserved] >= 0 AND [Reserved] <= [OnHand]),
    CONSTRAINT [CK_Stock_LowStockThreshold] CHECK ([LowStockThreshold] BETWEEN 0 AND 100000)
);
GO

CREATE NONCLUSTERED INDEX [IX_Stock_Seller]
    ON [inventory].[Stock] ([SellerId] ASC)
    INCLUDE ([OnHand], [Reserved], [LowStockThreshold]);
GO
