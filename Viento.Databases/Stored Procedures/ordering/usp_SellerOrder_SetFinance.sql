-- Stores the finance result on a delivered seller order (Commission incl. its GST, TCS and the amount payable to the
-- seller). Called in the same unit of work as finance.usp_Ledger_PostSellerOrder. NetPayable set = posted: a second
-- call for the same seller order fails with 57409 so the ledger can never be posted twice.
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_SetFinance]
    @SellerOrderId BIGINT,
    @Commission    DECIMAL (12, 2),
    @Tcs           DECIMAL (12, 2),
    @NetPayable    DECIMAL (12, 2)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [ordering].[SellerOrders]
    SET [Commission] = @Commission, [Tcs] = @Tcs, [NetPayable] = @NetPayable, [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Id] = @SellerOrderId AND [Status] = 7 AND [NetPayable] IS NULL;

    IF @@ROWCOUNT = 0
    BEGIN
        IF EXISTS (SELECT 1 FROM [ordering].[SellerOrders] WHERE [Id] = @SellerOrderId AND [NetPayable] IS NOT NULL)
            THROW 57409, N'Ordering.AlreadyPosted|This seller order has already been posted to the seller ledger.', 1;
        THROW 57409, N'Ordering.NotDelivered|Only a delivered seller order can be posted to the seller ledger.', 1;
    END
END
GO
