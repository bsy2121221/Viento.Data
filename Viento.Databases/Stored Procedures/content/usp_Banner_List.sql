-- Banners in display order. Storefront: @ActiveAt = now (UTC) returns only active banners inside their schedule.
-- Admin: @ActiveAt NULL returns every banner. @Placement filters one placement ('home.hero' ...).
CREATE OR ALTER PROCEDURE [content].[usp_Banner_List]
    @Placement VARCHAR (40)  = NULL,
    @ActiveAt  DATETIME2 (3) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT b.[Id], b.[Placement], b.[Name], b.[Eyebrow], b.[Title], b.[AltTitle], b.[Subtitle], b.[ImageUrl], b.[MobileImageUrl],
           b.[ImageAlt], b.[LinkUrl], b.[CtaText], b.[SecondaryLinkUrl], b.[SecondaryCtaText], b.[Theme], b.[AccentColour],
           b.[PriceSource], b.[SortOrder], b.[StartsAt], b.[EndsAt], b.[IsActive], b.[CreatedAt], b.[UpdatedAt], b.[RowVer]
    FROM [content].[Banners] b
    WHERE (@Placement IS NULL OR b.[Placement] = @Placement)
      AND (@ActiveAt IS NULL OR (b.[IsActive] = 1
                                 AND (b.[StartsAt] IS NULL OR b.[StartsAt] <= @ActiveAt)
                                 AND (b.[EndsAt] IS NULL OR b.[EndsAt] > @ActiveAt)))
    ORDER BY b.[Placement], b.[SortOrder], b.[Id];
END
GO
