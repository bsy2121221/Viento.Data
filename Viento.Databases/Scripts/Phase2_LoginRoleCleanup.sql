/* =====================================================================
   VIENTO - Phase 2 data fix: one login routed by role
   Run once in SSMS against the Viento database (safe to run again; it only removes what is wrong).

   Before this fix, signing in on the customer page (mobile + OTP) with an admin's or a seller's number
   added the Customer role to that existing user. No new user was created, so do NOT delete rows from
   identity.Users: that is the admin / seller account itself. This script removes only the extra role.

   1) Admins and SuperAdmins lose the Customer role.
   2) Sellers lose the Customer role when it was added AFTER they became a seller (i.e. by the customer
      page). A customer who later registered as a seller keeps it.
   3) Active refresh tokens of admins are revoked, because a session started from the customer OTP page
      could carry admin rights. Admins simply sign in again from /admin/login.
   ===================================================================== */
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
DECLARE @Customer TINYINT = (SELECT [Id] FROM [identity].[Roles] WHERE [Name] = 'Customer');
DECLARE @Seller TINYINT = (SELECT [Id] FROM [identity].[Roles] WHERE [Name] = 'Seller');

BEGIN TRAN;

-- 1) Admins
DELETE ur
FROM [identity].[UserRoles] ur
WHERE ur.[RoleId] = @Customer
  AND EXISTS (SELECT 1
              FROM [identity].[UserRoles] a
              JOIN [identity].[Roles] r ON r.[Id] = a.[RoleId]
              WHERE a.[UserId] = ur.[UserId] AND r.[Name] IN ('Admin', 'SuperAdmin'));
PRINT CONCAT(N'Customer role removed from admins: ', @@ROWCOUNT);

-- 2) Sellers whose Customer role came after the Seller role
DELETE ur
FROM [identity].[UserRoles] ur
JOIN [identity].[UserRoles] s ON s.[UserId] = ur.[UserId] AND s.[RoleId] = @Seller
WHERE ur.[RoleId] = @Customer
  AND ur.[CreatedAt] > s.[CreatedAt];
PRINT CONCAT(N'Customer role removed from sellers: ', @@ROWCOUNT);

-- 3) Sign admins out everywhere
UPDATE rt
SET [RevokedAt] = @Now, [RevokedReason] = 'RoleCleanup'
FROM [identity].[RefreshTokens] rt
WHERE rt.[RevokedAt] IS NULL
  AND EXISTS (SELECT 1
              FROM [identity].[UserRoles] a
              JOIN [identity].[Roles] r ON r.[Id] = a.[RoleId]
              WHERE a.[UserId] = rt.[UserId] AND r.[Name] IN ('Admin', 'SuperAdmin'));
PRINT CONCAT(N'Admin sessions revoked: ', @@ROWCOUNT);

COMMIT;
PRINT N'Login role cleanup complete.';
GO
