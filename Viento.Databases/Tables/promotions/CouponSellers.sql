-- (link) Limits a platform coupon to items sold by these sellers.
CREATE TABLE [promotions].[CouponSellers]
(
    [CouponId] INT    NOT NULL,
    [SellerId] BIGINT NOT NULL,
    CONSTRAINT [PK_CouponSellers] PRIMARY KEY CLUSTERED ([CouponId] ASC, [SellerId] ASC),
    CONSTRAINT [FK_CouponSellers_Coupons] FOREIGN KEY ([CouponId]) REFERENCES [promotions].[Coupons] ([Id]) ON DELETE CASCADE,
    CONSTRAINT [FK_CouponSellers_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id])
);
GO
