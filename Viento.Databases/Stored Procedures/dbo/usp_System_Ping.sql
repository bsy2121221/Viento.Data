-- Phase 0 smoke test: proves API → Dapper → stored procedure works. Called by GET /api/v1/system/ping-db.
CREATE OR ALTER PROCEDURE [dbo].[usp_System_Ping]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        SYSUTCDATETIME()                                   AS [ServerTimeUtc],
        DB_NAME()                                          AS [DatabaseName],
        CAST(@@SERVERNAME AS NVARCHAR (128))               AS [ServerName],
        CAST(SERVERPROPERTY('ProductVersion') AS NVARCHAR (128)) AS [SqlVersion];
END
GO
