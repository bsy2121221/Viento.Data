-- Platform settings. Storefront: @PublicOnly = 1. Admin: all, grouped for the settings screen.
CREATE OR ALTER PROCEDURE [content].[usp_Setting_List]
    @PublicOnly BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    SELECT s.[Key], s.[Value], s.[ValueType], s.[GroupName], s.[Label], s.[Description], s.[IsPublic], s.[SortOrder],
           s.[UpdatedAt], s.[UpdatedBy], s.[RowVer]
    FROM [content].[PlatformSettings] s
    WHERE (@PublicOnly = 0 OR s.[IsPublic] = 1)
    ORDER BY s.[GroupName], s.[SortOrder], s.[Key];
END
GO
