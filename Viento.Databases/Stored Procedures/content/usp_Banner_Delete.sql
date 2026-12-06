-- Deletes a banner. Uploaded pictures stay in storage (the same picture may be used by another banner or section).
CREATE OR ALTER PROCEDURE [content].[usp_Banner_Delete]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM [content].[Banners] WHERE [Id] = @Id;

    IF @@ROWCOUNT = 0
        THROW 64404, N'Content.BannerNotFound|Banner not found.', 1;
END
GO
