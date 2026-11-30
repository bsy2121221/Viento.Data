-- Daily running number for OrderNumber (VN + yyMMdd + 0001). Updated under a lock by usp_Order_Place.
CREATE TABLE [ordering].[OrderNumberCounters]
(
    [Day]        DATE NOT NULL,
    [LastNumber] INT  NOT NULL,
    CONSTRAINT [PK_OrderNumberCounters] PRIMARY KEY CLUSTERED ([Day] ASC)
);
GO
