-- Creates (@Id NULL) or updates an attribute. Returns the attribute id.
-- IsVariantAxis cannot change once products use the attribute (it would change what a variant means).
CREATE OR ALTER PROCEDURE [catalog].[usp_Attribute_Save]
    @Id            INT           = NULL,
    @Code          VARCHAR (40),
    @Name          NVARCHAR (60),
    @InputType     TINYINT       = 1,
    @IsVariantAxis BIT           = 0,
    @IsFilterable  BIT           = 1,
    @SortOrder     INT           = 0,
    @IsActive      BIT           = 1,
    @RowVer        BINARY (8)    = NULL,
    @UserId        BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @Code = LOWER(LTRIM(RTRIM(@Code)));
    SET @Name = LTRIM(RTRIM(@Name));

    IF LEN(@Name) < 2
        THROW 53400, N'Catalog.AttributeNameRequired|Enter an attribute name.', 1;
    IF LEN(@Code) < 2 OR @Code LIKE '%[^a-z0-9-]%'
        THROW 53400, N'Catalog.InvalidAttributeCode|The code can use lower-case letters, numbers and hyphens.', 1;
    IF @InputType NOT IN (1, 2)
        THROW 53400, N'Catalog.InvalidInputType|Choose text or colour.', 1;

    BEGIN TRAN;

    IF @Id IS NOT NULL
    BEGIN
        DECLARE @OldAxis BIT;
        SELECT @OldAxis = [IsVariantAxis] FROM [catalog].[Attributes] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id;
        IF @OldAxis IS NULL
            THROW 53404, N'Catalog.AttributeNotFound|Attribute not found.', 1;
        IF @RowVer IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Attributes] WHERE [Id] = @Id AND [RowVer] = @RowVer)
            THROW 53409, N'Catalog.AttributeChanged|Someone else changed this attribute. Reload and try again.', 1;
        IF @OldAxis <> @IsVariantAxis
           AND (EXISTS (SELECT 1 FROM [catalog].[VariantAttributeValues] WHERE [AttributeId] = @Id)
                OR EXISTS (SELECT 1 FROM [catalog].[ProductAttributeValues] WHERE [AttributeId] = @Id))
            THROW 53409, N'Catalog.AttributeInUse|Products already use this attribute, so "used for variants" cannot be changed.', 1;
    END

    IF EXISTS (SELECT 1 FROM [catalog].[Attributes] WHERE [Code] = @Code AND (@Id IS NULL OR [Id] <> @Id))
        THROW 53409, N'Catalog.AttributeCodeTaken|Another attribute already uses this code.', 1;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [catalog].[Attributes] ([Code], [Name], [InputType], [IsVariantAxis], [IsFilterable], [SortOrder], [IsActive], [CreatedBy])
        VALUES (@Code, @Name, @InputType, @IsVariantAxis, @IsFilterable, @SortOrder, @IsActive, @UserId);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE [catalog].[Attributes]
        SET [Code] = @Code, [Name] = @Name, [InputType] = @InputType, [IsVariantAxis] = @IsVariantAxis,
            [IsFilterable] = @IsFilterable, [SortOrder] = @SortOrder, [IsActive] = @IsActive,
            [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId
        WHERE [Id] = @Id;

    COMMIT;

    SELECT @Id AS [Id];
END
GO
