-- A line in a cart: a variant and a quantity. IsSavedForLater = 1 moves the line to "Saved for later" (not priced,
-- not checked out). Prices are never stored here: the cart is always priced from the live catalogue.
CREATE TABLE [cart].[CartItems]
(
    [Id]              BIGINT        IDENTITY (1, 1) NOT NULL,
    [CartId]          BIGINT        NOT NULL,
    [VariantId]       BIGINT        NOT NULL,
    [Qty]             INT           NOT NULL,
    [IsSavedForLater] BIT           NOT NULL CONSTRAINT [DF_CartItems_IsSavedForLater] DEFAULT (0),
    [AddedAt]         DATETIME2 (3) NOT NULL CONSTRAINT [DF_CartItems_AddedAt] DEFAULT (SYSUTCDATETIME()),
    [UpdatedAt]       DATETIME2 (3) NOT NULL CONSTRAINT [DF_CartItems_UpdatedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_CartItems] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_CartItems_Carts] FOREIGN KEY ([CartId]) REFERENCES [cart].[Carts] ([Id]) ON DELETE CASCADE,
    CONSTRAINT [FK_CartItems_Variants] FOREIGN KEY ([VariantId]) REFERENCES [catalog].[ProductVariants] ([Id]),
    CONSTRAINT [UQ_CartItems_CartVariant] UNIQUE NONCLUSTERED ([CartId] ASC, [VariantId] ASC),
    CONSTRAINT [CK_CartItems_Qty] CHECK ([Qty] BETWEEN 1 AND 100)
);
GO
