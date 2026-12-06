-- Seed (Phase 6): the static pages that were hard-coded in the storefront (About, Shipping, Returns, Privacy, Terms)
-- plus a new FAQ page. Body is Markdown. Safe to re-run: a page is added only when its slug does not exist yet, so the
-- admin's edits are kept. These are system pages (linked from the footer): they cannot be deleted.
-- The text is sample wording prepared for the demo; the business must supply and approve the final legal text.
DECLARE @Pages TABLE ([Slug] VARCHAR (80), [Title] NVARCHAR (150), [MetaDescription] NVARCHAR (300), [PageGroup] VARCHAR (20),
                      [SortOrder] INT, [Body] NVARCHAR (MAX));

INSERT INTO @Pages VALUES
('about', N'About Us', N'VIENTo: packaging tools, handcrafted décor and a growing marketplace of trusted Indian sellers.', 'info', 10,
N'> Sample company text prepared for the demo. Final wording will be supplied by VIENTo.

## Packaging tools and handcrafted décor, made to last.

VIENTo started with one goal: give small businesses packaging equipment that is simple, reliable and fairly priced. Today our poly sealers, impulse sealers and band sealers are used by sweet shops, bakeries, spice packers and wholesalers across India.

We have since added a Home Décor & Gifts range of hand-beaded pieces for homes, festivals and corporate gifting, chosen with the same care for quality.

![VIENTo orange poly sealing machine](/images/products/sealer-orange-studio.jpeg)

## What we stand for

### Built for daily use
Our sealers are made for shop counters and packing lines that run all day, with genuine spare parts always in stock.

### Handcrafted décor
Our Home Décor & Gifts range brings hand-beaded cushions, placemats and runners made by skilled artisans.

### 1-year guarantee
Every VIENTo machine is backed by a one-year manufacturer guarantee and responsive after-sales support.

### Pan-India delivery
We ship across India, with free delivery on orders above ₹2,000 and tracking on every order.

[Shop products](/products) · [Contact us](/contact)'),

('shipping', N'Shipping Policy', N'Dispatch times, delivery timelines and shipping charges on VIENTo.', 'policy', 10,
N'> Sample policy text prepared for the demo. Final wording will be supplied by VIENTo.

## Dispatch time
Orders placed before 4 PM on a business day are packed and dispatched within 24 hours. Orders placed on Sundays and public holidays are dispatched the next business day.

## Delivery timelines
Metro cities usually receive orders in 2–4 business days and other locations in 4–7 business days. A tracking number is shared once the order is handed to the courier.

## Shipping charges
Shipping is free for orders of ₹2,000 and above. A flat charge of ₹99 applies to smaller orders.

## Damaged in transit
If the outer carton is visibly damaged, please record an unboxing video and contact support within 48 hours so we can arrange a replacement.'),

('returns', N'Returns & Warranty', N'Return window, warranty cover and how to raise a return on VIENTo.', 'policy', 20,
N'> Sample policy text prepared for the demo. Final wording will be supplied by VIENTo.

## 1-year guarantee
VIENTo sealing machines carry a one-year manufacturer guarantee against manufacturing defects from the date of delivery.

## What is covered
Electrical faults, defective timer circuits and body defects are covered. Heating elements and Teflon cloth are consumables and are not covered under warranty.

## Returns
Unused products in original packaging can be returned within 7 days of delivery. Spare parts that have been installed cannot be returned.

## How to raise a request
Open **My Orders**, choose the delivered order and select **Return or exchange**. You can also contact support with your order number, a short description and a photo or video of the issue. Our team responds within one business day.'),

('privacy', N'Privacy Policy', N'What personal information VIENTo collects and how it is used.', 'policy', 30,
N'> Sample policy text prepared for the demo. Final wording will be supplied by VIENTo.

## Information we collect
We collect the name, contact details and shipping address you provide at checkout so that we can deliver your order and keep you updated.

## How we use it
Your details are used only to process orders, provide support and send service updates. We do not sell personal information.

## Payments
Payments are handled by a certified payment gateway. VIENTo does not store card details on its servers.

## Messages
We send order, delivery, return and refund updates by SMS, email and in your account. You can choose which optional updates you receive in your account settings.'),

('terms', N'Terms of Use', N'The terms that apply when you use the VIENTo marketplace.', 'policy', 40,
N'> Sample policy text prepared for the demo. Final wording will be supplied by VIENTo.

## Demo website
This website is a client demonstration. Products, prices, stock levels, orders and testimonials are sample data and do not represent real offers.

## Orders
Orders placed in the test environment are simulated. No goods will be shipped and no payment will be collected.

## Product information
Specifications are provided for illustration and will be confirmed by VIENTo before the production launch.'),

('faq', N'Frequently asked questions', N'Answers to common questions about orders, payment, delivery, returns, refunds and selling on VIENTo.', 'help', 10,
N'## Orders

### How do I place an order?
Add products to your cart, sign in with your mobile number, choose a delivery address and pay online or choose cash on delivery. You will get an SMS with your order number.

### Can I change or cancel my order?
You can cancel items from **My Orders** until the seller packs them. Once an item is shipped it cannot be cancelled, but you can return it after delivery.

### Why was my order split into parts?
Products from different sellers are packed and shipped separately, so one order can arrive in more than one parcel. Each parcel has its own tracking.

## Payment

### Which payment methods are accepted?
UPI, debit and credit cards, net banking and wallets, plus cash on delivery for eligible PIN codes.

### Is cash on delivery available?
Cash on delivery is available on most PIN codes for orders up to ₹50,000. A small cash-handling fee of ₹49 applies and is shown before you place the order.

### My money was deducted but no order was placed. What now?
Payments that do not create an order are refunded automatically to the original payment method, usually within 5–7 working days.

## Delivery

### How long does delivery take?
Metro cities usually receive orders in 2–4 business days and other locations in 4–7 business days.

### How much does delivery cost?
Delivery is free for parcels of ₹2,000 and above. Smaller parcels have a delivery charge of ₹99 per seller.

### How do I track my order?
Open **My Orders** and select the order to see the tracking timeline. We also send an SMS when it ships and when it is out for delivery.

## Returns and refunds

### How do I return a product?
Open the delivered order in **My Orders** and choose **Return or exchange** within the return window shown on the product page (usually 7 days). Add photos if the item is damaged.

### When will I get my refund?
Online payments are refunded to the original payment method within 5–7 working days after the return is received. For cash on delivery orders we transfer the refund to the bank account you provide.

### Can I exchange for a different size or colour?
Yes, where the same product is available in the size or colour you want at the same price. Choose **Exchange** when you raise the request.

## Selling on VIENTo

### How do I become a seller?
Go to [Become a Seller](/sell), verify your mobile number and complete the onboarding steps: business details, GST or enrolment ID, pickup address, bank account and documents. Our team reviews applications within 2 working days.

### When do sellers get paid?
Earnings are settled to your bank account after the return window of each delivered order closes, on a regular settlement cycle shown in your seller dashboard.

## Still need help?
Write to us from the [Contact us](/contact) page and our team will get back to you.');

INSERT INTO [content].[CmsPages] ([Slug], [Title], [MetaDescription], [Body], [PageGroup], [SortOrder], [IsPublished], [IsSystem], [PublishedAt])
SELECT p.[Slug], p.[Title], p.[MetaDescription], p.[Body], p.[PageGroup], p.[SortOrder], 1, 1, SYSUTCDATETIME()
FROM @Pages p
WHERE NOT EXISTS (SELECT 1 FROM [content].[CmsPages] c WHERE c.[Slug] = p.[Slug]);

IF @@ROWCOUNT > 0 PRINT N'Seeded CMS pages';
GO
