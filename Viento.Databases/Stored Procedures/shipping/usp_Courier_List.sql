-- Active courier companies, for the self-ship form.
CREATE OR ALTER PROCEDURE [shipping].[usp_Courier_List]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Id], [Code], [Name], [TrackingUrlTemplate]
    FROM [shipping].[CourierPartners]
    WHERE [IsActive] = 1
    ORDER BY [SortOrder], [Name];
END
GO
