-- Seed (Phase 5): courier companies for self-shipped parcels and tracking links. Safe to re-run (inserted when missing).
-- Edit the names, tracking links or IsActive later in the table; codes must stay the same.
INSERT INTO [shipping].[CourierPartners] ([Code], [Name], [TrackingUrlTemplate], [SortOrder])
SELECT s.[Code], s.[Name], s.[TrackingUrlTemplate], s.[SortOrder]
FROM (VALUES
    ('delhivery',  N'Delhivery',      N'https://www.delhivery.com/track/package/{awb}', 10),
    ('bluedart',   N'Blue Dart',      N'https://www.bluedart.com/web/guest/trackdartresult?trackFor=0&trackNo={awb}', 20),
    ('dtdc',       N'DTDC',           N'https://www.dtdc.in/tracking.asp?strCnno={awb}', 30),
    ('xpressbees', N'Xpressbees',     N'https://www.xpressbees.com/shipment/tracking?awbNo={awb}', 40),
    ('ekart',      N'Ekart',          N'https://ekartlogistics.com/shipmenttrack/{awb}', 50),
    ('ecom',       N'Ecom Express',   N'https://ecomexpress.in/tracking/?awb_field={awb}', 60),
    ('shadowfax',  N'Shadowfax',      N'https://tracker.shadowfax.in/#/track/{awb}', 70),
    ('indiapost',  N'India Post',     N'https://www.indiapost.gov.in/_layouts/15/dop.portal.tracking/trackconsignment.aspx', 80),
    ('other',      N'Other courier',  NULL, 999)
) AS s ([Code], [Name], [TrackingUrlTemplate], [SortOrder])
WHERE NOT EXISTS (SELECT 1 FROM [shipping].[CourierPartners] c WHERE c.[Code] = s.[Code]);
GO
