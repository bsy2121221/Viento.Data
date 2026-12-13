-- Active admins (Admin or SuperAdmin role) for admin alerts in the notification bell (new tickets, contact messages).
CREATE OR ALTER PROCEDURE [identity].[usp_User_ListAdmins]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT DISTINCT u.[Id]
    FROM [identity].[Users] u
    JOIN [identity].[UserRoles] ur ON ur.[UserId] = u.[Id]
    JOIN [identity].[Roles] r ON r.[Id] = ur.[RoleId]
    WHERE r.[Name] IN ('Admin', 'SuperAdmin') AND u.[Status] = 1;
END
GO
