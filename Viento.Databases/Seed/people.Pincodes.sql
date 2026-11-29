-- Seed: a sample of PIN codes (major cities) so address auto-fill can be tested.
-- For production, import the full list from the India Post "All India Pincode Directory" (data.gov.in)
-- into people.Pincodes with the same columns. Safe to re-run.
DECLARE @IN SMALLINT = (SELECT [Id] FROM [people].[Countries] WHERE [IsoCode] = 'IN');

MERGE [people].[Pincodes] AS t
USING
(
    SELECT v.[Pincode], v.[City], v.[District], st.[Id] AS [StateId]
    FROM (VALUES
        ('110001', N'New Delhi',          N'New Delhi',              'DL'),
        ('110092', N'Delhi',              N'East Delhi',             'DL'),
        ('400001', N'Mumbai',             N'Mumbai',                 'MH'),
        ('400070', N'Mumbai',             N'Mumbai Suburban',        'MH'),
        ('411001', N'Pune',               N'Pune',                   'MH'),
        ('560001', N'Bengaluru',          N'Bengaluru Urban',        'KA'),
        ('560066', N'Bengaluru',          N'Bengaluru Urban',        'KA'),
        ('600001', N'Chennai',            N'Chennai',                'TN'),
        ('641001', N'Coimbatore',         N'Coimbatore',             'TN'),
        ('500001', N'Hyderabad',          N'Hyderabad',              'TG'),
        ('500081', N'Hyderabad',          N'Rangareddy',             'TG'),
        ('700001', N'Kolkata',            N'Kolkata',                'WB'),
        ('380001', N'Ahmedabad',          N'Ahmedabad',              'GJ'),
        ('395003', N'Surat',              N'Surat',                  'GJ'),
        ('302001', N'Jaipur',             N'Jaipur',                 'RJ'),
        ('226001', N'Lucknow',            N'Lucknow',                'UP'),
        ('201301', N'Noida',              N'Gautam Buddha Nagar',    'UP'),
        ('122001', N'Gurugram',           N'Gurugram',               'HR'),
        ('160017', N'Chandigarh',         N'Chandigarh',             'CH'),
        ('682001', N'Kochi',              N'Ernakulam',              'KL'),
        ('695001', N'Thiruvananthapuram', N'Thiruvananthapuram',     'KL'),
        ('452001', N'Indore',             N'Indore',                 'MP'),
        ('462001', N'Bhopal',             N'Bhopal',                 'MP'),
        ('800001', N'Patna',              N'Patna',                  'BR'),
        ('751001', N'Bhubaneswar',        N'Khordha',                'OD'),
        ('781001', N'Guwahati',           N'Kamrup Metropolitan',    'AS'),
        ('403001', N'Panaji',             N'North Goa',              'GA'),
        ('530001', N'Visakhapatnam',      N'Visakhapatnam',          'AP'),
        ('144001', N'Jalandhar',          N'Jalandhar',              'PB'),
        ('248001', N'Dehradun',           N'Dehradun',               'UK'),
        ('834001', N'Ranchi',             N'Ranchi',                 'JH'),
        ('492001', N'Raipur',             N'Raipur',                 'CG'),
        ('190001', N'Srinagar',           N'Srinagar',               'JK'),
        ('171001', N'Shimla',             N'Shimla',                 'HP')
    ) AS v ([Pincode], [City], [District], [StateCode])
    JOIN [people].[States] st ON st.[CountryId] = @IN AND st.[Code] = v.[StateCode]
) AS s
ON t.[Pincode] = s.[Pincode]
WHEN MATCHED THEN
    UPDATE SET [City] = s.[City], [District] = s.[District], [StateId] = s.[StateId], [UpdatedAt] = SYSUTCDATETIME()
WHEN NOT MATCHED THEN
    INSERT ([Pincode], [City], [District], [StateId]) VALUES (s.[Pincode], s.[City], s.[District], s.[StateId]);
GO
