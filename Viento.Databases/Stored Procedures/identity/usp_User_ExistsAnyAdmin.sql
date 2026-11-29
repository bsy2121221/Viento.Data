-- Returns 1 if at least one Admin or SuperAdmin exists. Used by the first-run SuperAdmin bootstrap.
CREATE OR ALTER PROCEDURE [identity].[usp_User_ExistsAnyAdmin]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT CAST(CASE WHEN EXISTS
    (
        SELECT 1
        FROM [identity].[UserRoles] ur
        JOIN [identity].[Roles] r ON r.[Id] = ur.[RoleId]
        WHERE r.[Name] IN ('Admin', 'SuperAdmin')
    ) THEN 1 ELSE 0 END AS BIT) AS [AnyAdmin];
END
GO
