-- Seed: India and its 28 states + 8 union territories, with GST state codes. Safe to re-run.
IF NOT EXISTS (SELECT 1 FROM [people].[Countries] WHERE [IsoCode] = 'IN')
    INSERT INTO [people].[Countries] ([IsoCode], [Name], [PhoneCode]) VALUES ('IN', N'India', '+91');
GO

DECLARE @IN SMALLINT = (SELECT [Id] FROM [people].[Countries] WHERE [IsoCode] = 'IN');

MERGE [people].[States] AS t
USING (VALUES
    ('AN', N'Andaman and Nicobar Islands', '35', 1),
    ('AP', N'Andhra Pradesh',              '37', 0),
    ('AR', N'Arunachal Pradesh',           '12', 0),
    ('AS', N'Assam',                       '18', 0),
    ('BR', N'Bihar',                       '10', 0),
    ('CH', N'Chandigarh',                  '04', 1),
    ('CG', N'Chhattisgarh',                '22', 0),
    ('DH', N'Dadra and Nagar Haveli and Daman and Diu', '26', 1),
    ('DL', N'Delhi',                       '07', 1),
    ('GA', N'Goa',                         '30', 0),
    ('GJ', N'Gujarat',                     '24', 0),
    ('HR', N'Haryana',                     '06', 0),
    ('HP', N'Himachal Pradesh',            '02', 0),
    ('JK', N'Jammu and Kashmir',           '01', 1),
    ('JH', N'Jharkhand',                   '20', 0),
    ('KA', N'Karnataka',                   '29', 0),
    ('KL', N'Kerala',                      '32', 0),
    ('LA', N'Ladakh',                      '38', 1),
    ('LD', N'Lakshadweep',                 '31', 1),
    ('MP', N'Madhya Pradesh',              '23', 0),
    ('MH', N'Maharashtra',                 '27', 0),
    ('MN', N'Manipur',                     '14', 0),
    ('ML', N'Meghalaya',                   '17', 0),
    ('MZ', N'Mizoram',                     '15', 0),
    ('NL', N'Nagaland',                    '13', 0),
    ('OD', N'Odisha',                      '21', 0),
    ('PY', N'Puducherry',                  '34', 1),
    ('PB', N'Punjab',                      '03', 0),
    ('RJ', N'Rajasthan',                   '08', 0),
    ('SK', N'Sikkim',                      '11', 0),
    ('TN', N'Tamil Nadu',                  '33', 0),
    ('TG', N'Telangana',                   '36', 0),
    ('TR', N'Tripura',                     '16', 0),
    ('UP', N'Uttar Pradesh',               '09', 0),
    ('UK', N'Uttarakhand',                 '05', 0),
    ('WB', N'West Bengal',                 '19', 0)
) AS s ([Code], [Name], [GstStateCode], [IsUnionTerritory])
ON t.[CountryId] = @IN AND t.[Code] = s.[Code]
WHEN MATCHED THEN
    UPDATE SET [Name] = s.[Name], [GstStateCode] = s.[GstStateCode], [IsUnionTerritory] = s.[IsUnionTerritory]
WHEN NOT MATCHED THEN
    INSERT ([CountryId], [Code], [Name], [GstStateCode], [IsUnionTerritory])
    VALUES (@IN, s.[Code], s.[Name], s.[GstStateCode], s.[IsUnionTerritory]);
GO
