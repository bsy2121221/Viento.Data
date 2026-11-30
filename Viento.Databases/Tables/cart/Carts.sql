-- A shopping cart. A signed-in customer has one cart (UserId); a visitor has a guest cart found by GuestToken
-- (a random id the browser keeps and sends in the X-Cart-Token header). On sign-in the guest cart is merged into the
-- user's cart and deleted (usp_Cart_MergeGuest). CouponCode is the coupon the shopper applied; it is re-validated
-- every time the cart is priced.
CREATE TABLE [cart].[Carts]
(
    [Id]         BIGINT           IDENTITY (1, 1) NOT NULL,
    [UserId]     BIGINT           NULL,
    [GuestToken] UNIQUEIDENTIFIER NULL,
    [CouponCode] VARCHAR (30)     NULL,
    [CreatedAt]  DATETIME2 (3)    NOT NULL CONSTRAINT [DF_Carts_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [UpdatedAt]  DATETIME2 (3)    NOT NULL CONSTRAINT [DF_Carts_UpdatedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_Carts] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_Carts_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [CK_Carts_Owner] CHECK (([UserId] IS NULL AND [GuestToken] IS NOT NULL) OR ([UserId] IS NOT NULL AND [GuestToken] IS NULL))
);
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_Carts_User]
    ON [cart].[Carts] ([UserId] ASC)
    WHERE ([UserId] IS NOT NULL);
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_Carts_GuestToken]
    ON [cart].[Carts] ([GuestToken] ASC)
    WHERE ([GuestToken] IS NOT NULL);
GO
