-- Creates (@Id NULL) or updates one value of an attribute. Returns the value id. Values are retired, never deleted.
CREATE OR ALTER PROCEDURE [catalog].[usp_AttributeValue_Save]
    @Id          INT           = NULL,
    @AttributeId INT,
    @Value       NVARCHAR (60),
    @Slug        VARCHAR (60),
    @ColourHex   CHAR (7)      = NULL,
    @SortOrder   INT           = 0,
    @IsActive    BIT           = 1,
    @UserId      BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @InputType TINYINT;

    SET @Value = LTRIM(RTRIM(@Value));
    SET @Slug = LOWER(LTRIM(RTRIM(@Slug)));
    SET @ColourHex = NULLIF(LTRIM(RTRIM(@ColourHex)), '');

    SELECT @InputType = [InputType] FROM [catalog].[Attributes] WHERE [Id] = @AttributeId;
    IF @InputType IS NULL
        THROW 53404, N'Catalog.AttributeNotFound|Attribute not found.', 1;
    IF LEN(@Value) < 1
        THROW 53400, N'Catalog.ValueRequired|Enter a value.', 1;
    IF LEN(@Slug) < 1 OR @Slug LIKE '%[^a-z0-9-]%'
        THROW 53400, N'Catalog.InvalidSlug|The link can use lower-case letters, numbers and hyphens.', 1;
    IF @InputType = 2 AND @ColourHex IS NULL
        THROW 53400, N'Catalog.ColourRequired|Pick a colour for this value.', 1;
    IF @ColourHex IS NOT NULL AND @ColourHex NOT LIKE '#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]'
        THROW 53400, N'Catalog.InvalidColour|Enter the colour as #RRGGBB.', 1;

    BEGIN TRAN;

    IF @Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[AttributeValues] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id AND [AttributeId] = @AttributeId)
        THROW 53404, N'Catalog.ValueNotFound|Value not found.', 1;
    IF EXISTS (SELECT 1 FROM [catalog].[AttributeValues]
               WHERE [AttributeId] = @AttributeId AND ([Slug] = @Slug OR [Value] = @Value) AND (@Id IS NULL OR [Id] <> @Id))
        THROW 53409, N'Catalog.ValueTaken|This attribute already has this value.', 1;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [catalog].[AttributeValues] ([AttributeId], [Value], [Slug], [ColourHex], [SortOrder], [IsActive])
        VALUES (@AttributeId, @Value, @Slug, @ColourHex, @SortOrder, @IsActive);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE [catalog].[AttributeValues]
        SET [Value] = @Value, [Slug] = @Slug, [ColourHex] = @ColourHex, [SortOrder] = @SortOrder, [IsActive] = @IsActive
        WHERE [Id] = @Id;

    UPDATE [catalog].[Attributes] SET [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId WHERE [Id] = @AttributeId;

    COMMIT;

    SELECT @Id AS [Id];
END
GO
