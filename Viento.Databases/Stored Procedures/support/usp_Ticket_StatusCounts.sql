-- Ticket counts for the admin queue tabs. Results: 1 one row per status (Status, Count); 2 open tickets (not resolved
-- or closed) nobody has picked up, and those assigned to @AssignedToUserId (the signed-in admin).
CREATE OR ALTER PROCEDURE [support].[usp_Ticket_StatusCounts]
    @AssignedToUserId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT t.[Status], COUNT(*) AS [Count]
    FROM [support].[Tickets] t
    GROUP BY t.[Status];

    SELECT ISNULL(SUM(CASE WHEN t.[AssignedToUserId] IS NULL THEN 1 ELSE 0 END), 0) AS [Unassigned],
           ISNULL(SUM(CASE WHEN t.[AssignedToUserId] = @AssignedToUserId THEN 1 ELSE 0 END), 0) AS [AssignedToMe]
    FROM [support].[Tickets] t
    WHERE t.[Status] < 4;
END
GO
