-- One banner by id (admin). No row when it does not exist.
CREATE OR ALTER PROCEDURE [content].[usp_Banner_Get]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT b.[Id], b.[Placement], b.[Name], b.[Eyebrow], b.[Title], b.[AltTitle], b.[Subtitle], b.[ImageUrl], b.[MobileImageUrl],
           b.[ImageAlt], b.[LinkUrl], b.[CtaText], b.[SecondaryLinkUrl], b.[SecondaryCtaText], b.[Theme], b.[AccentColour],
           b.[PriceSource], b.[SortOrder], b.[StartsAt], b.[EndsAt], b.[IsActive], b.[CreatedAt], b.[UpdatedAt], b.[RowVer]
    FROM [content].[Banners] b
    WHERE b.[Id] = @Id;
END
GO
