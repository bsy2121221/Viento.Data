-- (link) Limits a coupon to products in these categories (including their sub-categories).
CREATE TABLE [promotions].[CouponCategories]
(
    [CouponId]   INT NOT NULL,
    [CategoryId] INT NOT NULL,
    CONSTRAINT [PK_CouponCategories] PRIMARY KEY CLUSTERED ([CouponId] ASC, [CategoryId] ASC),
    CONSTRAINT [FK_CouponCategories_Coupons] FOREIGN KEY ([CouponId]) REFERENCES [promotions].[Coupons] ([Id]) ON DELETE CASCADE,
    CONSTRAINT [FK_CouponCategories_Categories] FOREIGN KEY ([CategoryId]) REFERENCES [catalog].[Categories] ([Id])
);
GO
