-- One return request by number (or id). @UserId (buyer) or @SellerId restricts it to that owner.
-- Results: 1 return + order info, 2 lines (with the sold product snapshot), 3 photos.
-- Reads sellers.Sellers for the store name (display).
CREATE OR ALTER PROCEDURE [ordering].[usp_Return_Get]
    @ReturnNumber VARCHAR (24) = NULL,
    @ReturnId     BIGINT       = NULL,
    @UserId       BIGINT       = NULL,
    @SellerId     BIGINT       = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id BIGINT =
        (SELECT rr.[Id] FROM [ordering].[ReturnRequests] rr
         WHERE (@ReturnId IS NULL OR rr.[Id] = @ReturnId)
           AND (@ReturnNumber IS NULL OR rr.[ReturnNumber] = @ReturnNumber)
           AND (@ReturnId IS NOT NULL OR @ReturnNumber IS NOT NULL)
           AND (@UserId IS NULL OR rr.[UserId] = @UserId)
           AND (@SellerId IS NULL OR rr.[SellerId] = @SellerId));

    SELECT rr.[Id], rr.[ReturnNumber], rr.[OrderId], o.[OrderNumber], rr.[SellerOrderId], so.[SubOrderNumber], rr.[SellerId],
           s.[StoreName] AS [SellerName], rr.[UserId], o.[BuyerName], o.[BuyerMobile], o.[BuyerEmail], o.[PaymentMethod],
           rr.[Type], rr.[ReasonCode], rr.[Comment], rr.[Status], rr.[RefundMethod], rr.[RefundAmount], rr.[SellerNote],
           rr.[BankHolderName], rr.[BankAccountEncrypted], rr.[BankAccountLast4], rr.[BankIfsc],
           rr.[ContactName], rr.[ContactMobile], rr.[Line1], rr.[Line2], rr.[Landmark], rr.[City], rr.[StateName], rr.[StateCode],
           rr.[Pincode], rr.[RequestedAt], rr.[ApprovedAt], rr.[PickedUpAt], rr.[ReceivedAt], rr.[ClosedAt], so.[DeliveredAt]
    FROM [ordering].[ReturnRequests] rr
    JOIN [ordering].[Orders] o ON o.[Id] = rr.[OrderId]
    JOIN [ordering].[SellerOrders] so ON so.[Id] = rr.[SellerOrderId]
    JOIN [sellers].[Sellers] s ON s.[Id] = rr.[SellerId]
    WHERE rr.[Id] = @Id;

    SELECT ri.[Id], ri.[OrderItemId], ri.[Qty], ri.[RefundAmount], ri.[ExchangeVariantId], ri.[ExchangeVariantText],
           oi.[VariantId], oi.[ProductId], oi.[ProductName], oi.[ProductSlug], oi.[VariantText], oi.[Sku], oi.[ImageUrl],
           oi.[UnitPrice], oi.[Qty] AS [LineQty], oi.[LineTotal], oi.[HsnCode], oi.[GstRate]
    FROM [ordering].[ReturnItems] ri
    JOIN [ordering].[OrderItems] oi ON oi.[Id] = ri.[OrderItemId]
    WHERE ri.[ReturnRequestId] = @Id
    ORDER BY ri.[Id];

    SELECT [Id], [FileKey], [ContentType], [SortOrder]
    FROM [ordering].[ReturnImages]
    WHERE [ReturnRequestId] = @Id
    ORDER BY [SortOrder];
END
GO
