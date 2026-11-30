-- (link) Limits a coupon to these products.
CREATE TABLE [promotions].[CouponProducts]
(
    [CouponId]  INT    NOT NULL,
    [ProductId] BIGINT NOT NULL,
    CONSTRAINT [PK_CouponProducts] PRIMARY KEY CLUSTERED ([CouponId] ASC, [ProductId] ASC),
    CONSTRAINT [FK_CouponProducts_Coupons] FOREIGN KEY ([CouponId]) REFERENCES [promotions].[Coupons] ([Id]) ON DELETE CASCADE,
    CONSTRAINT [FK_CouponProducts_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id])
);
GO
