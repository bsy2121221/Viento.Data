# Viento.Databases

SQL source for the VIENTO database. Scripts are **run manually in SSMS**; nothing here connects to a database by itself.

## How to deploy a phase

1. Open `Scripts/PhaseN_Deploy.sql` in SSMS.
2. Connect to the `Viento` database and execute.
3. The script is safe to run again: schemas, tables and indexes are created only if missing, and procedures use `CREATE OR ALTER`.

`PhaseN_Deploy.sql` is generated from the individual files below; edit the individual files, not the deploy script.

| Phase | Script | Contents |
|---|---|---|
| 0 | `Scripts/Phase0_Deploy.sql` | 16 module schemas, `dbo.OutboxMessages`, system and outbox procedures |
| 1 | `Scripts/Phase1_Deploy.sql` | `people` (countries, states, PIN codes, persons, addresses, address book) and `identity` (users, roles, permissions, OTPs, refresh tokens, login audit) tables, 23 procedures, seed data |
| 2 | `Scripts/Phase2_Deploy.sql` | `sellers` (sellers, business details, addresses, contacts, bank accounts, KYC documents, onboarding steps, categories, status history, agreements) tables, 23 seller procedures, 2 new `people` procedures (`usp_Address_Save`, `usp_Person_UpdateBasic`). No seed data |
| 2 (fix) | `Scripts/Phase2_LoginRoleCleanup.sql` | One-time data fix after the "one login by role" change: removes the Customer role that the customer page wrongly added to admin and seller users, and signs admins out. Run once after `Phase2_Deploy.sql` |
| 3 | `Scripts/Phase3_Deploy.sql` | `catalog` (categories, brands, attributes and values, category attributes, products, variants, variant and product attribute values, specs, highlights, images, status history) and `inventory` (stock, stock movements) tables, 6 table types, 27 catalog/inventory procedures, 2 new seller procedures, `sellers.SellerCategories.CategoryId`. Seed: category tree (12 + 31 sub-categories), Colour/Size/Shoe size/Material/Occasion, the VIENTo brand, the **VIENTo Official Store** seller and its 17 products |

| 4 | `Scripts/Phase4_Deploy.sql` | `cart` (carts, cart items, wishlists, recently viewed), `promotions` (coupons, coupon categories/products/sellers, coupon usage), `ordering` (checkout sessions, orders, order addresses, seller orders, order items, status history, order number counters), `payments` (payment intents, payment transactions, webhook events) and `inventory.StockReservations` tables, 3 table types, 41 procedures. Seed: the `promotions.manage` admin permission and 3 sample coupons (WELCOME100, SAVE10, FREESHIP) |
| 5 | `Scripts/Phase5_Deploy.sql` | `shipping` (courier partners, shipments, shipment items, tracking events), `payments.Refunds` / `CodCollections`, `ordering` (cancellations, returns/exchanges, return photos, GST invoice/credit-note series and documents) tables; 3 table types; fulfilment, shipping, returns, refunds, invoice and credit-note procedures; extends Phase 4 order tables with delivery/refund/parcel fields. Seed: courier partners and the VIENTo Official Store pickup/registered address. |
| 6 | `Scripts/Phase6_Deploy.sql` | `reviews` (reviews, review images, helpful votes, seller ratings, questions, answers), `notifications` (templates, in-app notifications, SMS/email logs, user preferences), `content` (banners, home sections and items, CMS pages, platform settings) and `support` (tickets, messages, attachments) tables; 3 table types; review/Q&A, notification, content and ticket procedures plus the rating writers `catalog.usp_Product_SetRating` / `sellers.usp_Seller_SetRating`. Seed: `reviews.manage`, `content.manage`, `settings.manage` (SuperAdmin only) and `support.manage` permissions; all notification templates (SMS, email and in-app for every order, return, seller, review and ticket event); platform settings; About/Shipping/Returns/Privacy/Terms/FAQ pages; the home page layout (13 sections). |
| 7 | `Scripts/Phase7_Deploy.sql` | New `audit` schema. `finance` (commission rules, seller ledger, settlements, per-order postings) and `audit.AuditLog` tables; `finance.LedgerEntryTvp`; commission, posting, ledger, adjustment, settlement, statement and overview procedures; `ordering.usp_SellerOrder_ListForPosting` / `usp_SellerOrder_SetFinance`; COD remittance procedures; audit procedures; `reporting` procedures (admin dashboard, sales, top products/sellers, returns, payments reconciliation, seller payables/TCS, seller dashboard). Five reporting indexes on existing tables (`Upgrade/Phase7_ExistingTables.sql`). Seed: a default 10% commission rule and the seller payout notification templates. |
| WA | `Scripts/WhatsAppNotifications_Deploy.sql` | WhatsApp delivery for notifications (run after `SocialLogin_Deploy.sql`). `NotificationTemplates.Channel` allows 4 = WhatsApp (no subject); `UserNotificationPreferences.WhatsAppEnabled`; new `notifications.WhatsAppLogs`; delivery log / preference / template procedures updated (`Upgrade/WhatsAppNotifications_ExistingTables.sql`). Seed: a WhatsApp preview template for every code that has an SMS template (36; none for `admin.*`). |

**WhatsApp notification notes:**
- What is sent comes from the **API configuration**, not the DB text. Each code needs an approved Meta template of category **Utility** in `WhatsApp:Meta:NotificationTemplates`. A code with no entry (or no `name`) is not sent on WhatsApp, and SMS / email / in-app go out as before. The DB WhatsApp row is only the preview shown at `/admin/notifications` and in the WhatsApp log, so editing it does not change the Meta message. Switching it off stops WhatsApp for that code.
- Shape (in `appsettings.Production.json`, or environment variables / Key Vault). `bodyParameters` fill `{{1}}`, `{{2}}`, ... in order. Each item is a notification data key (the same names as the SMS placeholders, plus `name` and `link`) or a text with `{{placeholders}}`. `buttonUrlParameter` (optional) fills a dynamic URL button; `linkPath` is the event's page without the leading slash. `language` defaults to `Meta:TemplateLanguage`.
  ```json
  "WhatsApp": { "Provider": "Meta", "Meta": { "PhoneNumberId": "...", "AccessToken": "...", "OtpTemplateName": "...",
    "NotificationTemplates": {
      "order.placed":  { "name": "viento_order_placed", "language": "en", "bodyParameters": [ "name", "orderNumber", "itemsText", "total" ], "buttonUrlParameter": "linkPath" },
      "order.shipped": { "name": "viento_order_shipped", "bodyParameters": [ "subOrderNumber", "courier", "awb" ] } } } }
  ```
- The number and order of `bodyParameters` must match the variables of the approved template. Meta rejects variables that are empty or contain new lines, so values are flattened to one line and an empty value is sent as `-`. Changing names, languages or parameters needs only a config change and an app restart (the dispatcher reads it on each send), not a code change.
- Create and get templates approved in Meta first, then add the mapping. Only then does `Provider` = `Meta` send them. With `Provider` = `Console` (development) the template and its parameters are written to the API log (`[DEV WHATSAPP]`).
- Preferences: users get a WhatsApp switch per category (default on). Essential templates are always sent. Deliveries are deduplicated by `{outbox message id}:whatsapp`.
- OTP on WhatsApp is unchanged: it still uses `OtpTemplateName` (an Authentication template) and does not touch these tables.

**Phase 7 notes:**
- Run `Phase7_Deploy.sql` after Phase 6. It is safe to rerun: the default commission rule is only added if none exists, templates are insert-only, and indexes are created only when missing. **Admins must sign in again** to receive `finance.view`, `finance.payout` (SuperAdmin only) and `reports.view`.
- **Posting.** A seller order is posted once to the ledger when it is Delivered, its longest return window plus `Finance:PostingGraceHours` (24 h) has passed and it has no open return. Entries: Sale (line value + VIENTO-funded coupon share), Refund (returned units at the value credited for them), Commission, GST on commission (18%), TCS (0.5% of the net taxable value) and, for self-shipped orders, the buyer's delivery fee. `SellerOrders.Commission` (commission + GST), `Tcs` and `NetPayable` are filled in at the same time; `NetPayable IS NULL` means "not yet posted". The API job runs every hour (`FinanceMaintenanceWorker`).
- **Commission** priority: seller + category rule, seller rule, category rule (nearest parent category), `catalog.Categories.CommissionPercent` (nearest parent), default rule, then `Finance:DefaultCommissionPercent`. Rules apply by the order's placed date. The seeded 10% default is a **placeholder**; set the real rates at `/admin/finance`.
- **Settlements.** Money is available `Finance:SettlementDelayDays` (7) after the return window closes. The weekly run (Monday 06:00 IST) creates one Pending settlement per approved seller with a bank account and at least `Finance:MinPayoutAmount` (Rs. 100); the Official Store is excluded unless `Finance:IncludeOfficialStore`. Mark paid with the bank UTR (unique) to post the Payout entry; cancelling a pending settlement releases its entries to the next run.
- **TCS / GST.** TCS is 0.5% under section 52 of the CGST Act (it was 1% before 10 July 2024). Confirm the rate, the taxable-value basis and the GSTR-8 treatment with the tax adviser before go-live.
- **Audit log.** The API records every admin POST/PUT/PATCH/DELETE (route, ids, result, hashed IP; request bodies are never stored), and finance actions also write a detailed entry. View it at `/admin/audit` (SuperAdmin).
- **Cross-schema reads for reporting:** `finance` and `reporting` procedures read `ordering`, `payments`, `shipping`, `sellers`, `catalog`, `reviews`, `support` and `identity` tables. They never write outside their own schema except `ordering.usp_SellerOrder_SetFinance` (ordering) and `payments.usp_CodCollection_MarkRemitted` (payments).
- Report days use India time (`Finance:UtcOffsetMinutes` = 330); from/to dates are inclusive.

**Phase 6 notes:**
- Run `Phase6_Deploy.sql` after Phase 5. It is safe to rerun: seeds insert only missing rows, so admin edits to templates, pages, settings and home sections are kept.
- **Admins must sign in again** after deploying to receive `reviews.manage`, `content.manage` and `support.manage`. `settings.manage` is granted to SuperAdmin only.
- **SMS DLT template ids are empty.** Fill them in at `/admin/notifications` (Templates) before going live with a real SMS gateway; the SMS text must match the DLT-approved wording exactly.
- All customer messages are sent from templates by the outbox (`Notifications.Send`): one message per event, deduplicated, with in-app always written and SMS/email logged with masked recipients. Templates marked essential (IsTransactional: order placed/cancelled/RTO, refunds, seller account decisions, new seller orders/returns, ticket created) are sent even if the user has switched that category off; the rest follow the user's SMS/email preferences.
- Reviews are verified-purchase only (one per delivered order line) and start **Pending** (`Reviews:AutoPublish` = false). Product and seller ratings are recalculated whenever the published set changes.
- Known gaps: review photos are stored in public storage, so they are reachable by URL before moderation; uploaded images that are never attached to a saved review/banner are not cleaned up; the `whatsapp.chatEnabled` setting is not used yet; there is no admin alert when a new ticket arrives (check `/admin/tickets`); storefront content is cached for `Content:CacheSeconds` (60 s) on other servers, and saves clear the cache on the server that made them.
- Resolved tickets close automatically after `Support:AutoCloseDays` (7) without a reply (`SupportMaintenanceWorker`).
- The SSDT project lists all Phase 6 files. SSDT reports SQL70001 on every `CREATE OR ALTER` procedure (all phases use it); deploy with the PhaseN scripts, not by publishing the project.

**Phase 5 notes:**
- `Phase5_Deploy.sql` starts by adding the new columns to existing Phase 4 tables. It is safe to rerun against a Phase 4 database.
- Fulfilment is per seller order; the parent order status is recalculated from all its seller orders.
- Shipping: `Shipping:Provider` = `Simulated` (default: no real courier; generated AWB, label and tracking through `/shipping/simulated/{awb}/events`), `Shiprocket` (API credentials in user secrets/Key Vault; webhook URL `/api/v1/webhooks/shipping/shiprocket`, set the webhook token), or `None` (self-ship only). Sellers can self-ship in all modes.
- The Phase 5 seed adds a **placeholder** Official Store pickup address (`CHANGE ME`). Replace it with the real warehouse address before testing or production. GSTIN and PAN are NULL until the business has provided the real values; do not run real customer invoices with placeholder business data.
- Online refunds go through the original payment gateway. COD refunds are recorded as pending; the admin must transfer the money and enter the UTR at `/admin/refunds`.
- Invoices and credit notes are generated as private PDFs by the API. Tax is GST-inclusive, split into CGST+SGST or IGST. Validate all legal/tax fields and rate / composite-supply treatment with the business's tax adviser before go-live.
- Return photos are private files; the API validates image magic bytes and checks the buyer-specific storage prefix. The ImageSharp re-encoding/EXIF stripping mentioned in the cross-cutting plan is still Phase 8.
- Seller acceptance SLA and refund/tracking retries run in `FulfilmentMaintenanceWorker`. Defaults: 48-hour acceptance SLA, gateway refund retries (5 attempts), tracking poll every 2 hours.
- Admin returns/refunds/paid-not-placed endpoints require the already seeded `returns.manage` permission. Admins may need to sign in again after deploying if their JWT does not include it.

**Phase 4 notes:**
- **Checkout across modules.** Each procedure still writes only its own schema. Creating a checkout session
  (`ordering.usp_CheckoutSession_Create` + `inventory.usp_Stock_Reserve`) and placing an order (`ordering.usp_Order_Place`
  → `inventory.usp_Reservation_Commit` → `promotions.usp_CouponUsage_Record` → `cart.usp_Cart_RemoveOrdered` → outbox →
  `payments.usp_PaymentIntent_Complete`) run in one unit of work in the API, the same pattern as seller onboarding.
- **Pricing is calculated in the API** (`PricingEngine`), not in a stored procedure, so the cart, the checkout session and the
  order always use the same rules. The priced result is stored as JSON in `CheckoutSessions.PricingSnapshot` and the order is
  placed from it. `usp_Order_Place` re-checks that every amount adds up and matches the session.
- **No overselling.** `usp_Stock_Reserve` uses `UPDATE … WHERE OnHand - Reserved >= Qty` under `UPDLOCK` and reserves all lines
  or none. Reservations last 15 minutes (30 once an online payment starts) and are released every minute by the API job
  (`usp_Reservation_ExpireStale`).
- **Idempotent.** One order per checkout session (`Orders.CheckoutSessionId` is unique), one payment intent per session, and
  one processed webhook per `(Gateway, EventId)`.
- **Order status** values 1-11 are defined now; Phase 4 only uses 1 (Placed). Phase 5 adds fulfilment, cancellations and returns.
- **Cross-schema reads for display:** `usp_Order_Get`, `usp_Coupon_List`, `usp_Coupon_Get` and `usp_Coupon_ListPublic` read
  `sellers.Sellers` (store names). `sellers.usp_Seller_GetContacts` reads `identity.Users` / `people.Persons` (new-order alerts).
  `catalog.usp_Product_GetCards` reads `sellers.Sellers` and `inventory.Stock` like the other storefront procedures.
- Admins must **sign in again** after running the script so their token carries `promotions.manage`.

**Phase 3, before you run it:** the official store needs an owner login. `Seed/sellers.OfficialStore.sql` creates a
seller user on `@OwnerMobile` (default `+919000000000`). Change it in `Phase3_Deploy.sql` (search for `@OwnerMobile`)
to a mobile the VIENTo team controls; it must not be an admin's number. Sign in on `/sell` with that number to manage
the official products. The script is saved as UTF-8 with a BOM so SSMS keeps characters such as "–" and "é".

**Catalogue reads across schemas (Phase 3):** catalog and inventory procedures only **write** their own schema. The
storefront and panel read procedures (`usp_Product_Search`, `usp_Product_Get`, `usp_Product_List`,
`usp_Category_List`, `usp_Variant_GetMany`, `inventory.usp_Stock_List`) also **read** `sellers.Sellers` (store name, only
approved sellers are shown) and `inventory.Stock` / `catalog` (availability, names) for display. `usp_SellerStore_Save`
reads `catalog.Categories` to resolve `CategoryId`. This is the same read-only exception as reporting procedures.

**Search:** `usp_Product_Search` matches every search word against `Products.SearchText` (name, brand, categories,
options, product code, SKUs), kept up to date by `usp_Product_RefreshListing`. SQL Server Express/LocalDB may not include
Full-Text Search, so it is not required. Measured on LocalDB with 10,000 live products: about 60 to 170 ms per search page
including facets. A full-text index can replace the `LIKE` match later without changing the procedure's parameters or results.

**Product status:** 1 Draft, 2 Pending, 3 Live, 4 Rejected, 5 Disabled (admin), 6 Paused (seller). Editing a live
product's details sends it back to Pending (the official store is auto-approved). Price and stock changes from the
inventory screen do not need approval.

**Sellers and cross-schema reads:** seller procedures only **write** to `[sellers]`. Addresses and person names are
written through `people` procedures in the same unit of work. The admin queue and onboarding read procedures
(`usp_Seller_List`, `usp_Seller_GetOnboarding`, `usp_Seller_ChangeStatus` result) **read** `identity.Users`,
`people.Persons` and `people.Addresses` for display only, the same exception as reporting procedures.

**Seller categories:** `sellers.SellerCategories` stored the category **slug** in Phase 2. Phase 3 added a
`CategoryId` column (FK to `catalog.Categories`), back-filled from the slug; sellers choose top-level categories.

Run the phase scripts in order. Seed scripts live in `Seed/` and are included in the deploy script of their phase.

**PIN codes:** only a sample of city PIN codes is seeded. For production, import the India Post
"All India Pincode Directory" (data.gov.in) into `people.Pincodes`. Addresses can still be saved for
PIN codes that are not in the master; the user then picks the city and state.

## Folder layout

| Folder | One file per |
|---|---|
| `Schemas/` | schema (`identity`, `people`, `catalog` ...) |
| `Tables/<schema>/` | table, including its indexes |
| `Types/<schema>/` | table-valued parameter type |
| `Stored Procedures/<schema>/` | procedure |
| `Views/`, `Functions/` | view / function (rare; reporting only) |
| `Scripts/` | generated per-phase deploy scripts (not part of the SSDT build) |

## Conventions

- Always bracket names: `[identity].[usp_User_GetById]`. `identity` is a reserved word in T-SQL.
- Procedure names: `[schema].[usp_<Entity>_<Action>]`.
- A module's procedures read and write **only their own schema** (reporting procedures are the exception).
- Keys: `BIGINT IDENTITY` `Id`. Public codes (`OrderNumber`, `ProductCode`) for anything users see.
- Dates: `DATETIME2(3)` in **UTC** (`SYSUTCDATETIME()`).
- Money: `DECIMAL(12,2)`.
- Status: `TINYINT` + `CHECK` constraint + matching C# enum.
- Editable tables have `RowVer ROWVERSION`; update procedures take `@RowVer` and throw `5x409` on mismatch.
- Audit columns: `CreatedAt, CreatedBy, UpdatedAt, UpdatedBy`; soft delete: `IsDeleted, DeletedAt`.
- Lists take `@PageNumber, @PageSize, @SortBy, @SortDir` and return two result sets: rows, then `TotalCount`. Sort columns are white-listed with `CASE`, never dynamic SQL.
- Multi-step writes inside one procedure: `SET XACT_ABORT ON; BEGIN TRAN ... COMMIT`.

## Business errors

```sql
THROW 51404, N'Identity.UserNotFound|User not found.', 1;
```

- Number `5MSSS`: `5M` = module, `SSS` = HTTP status (400, 401, 403, 404, 409, 429; anything else is treated as 400).
- Message `Code|Text`: the API returns `Code` as `code` and `Text` as `detail` in the ProblemDetails response.

| Prefix | Module | Prefix | Module |
|---|---|---|---|
| 50 | Common | 59 | Shipping |
| 51 | Identity | 60 | Promotions |
| 52 | People | 61 | Reviews |
| 53 | Catalog | 62 | Finance |
| 54 | Sellers | 63 | Notifications |
| 55 | Inventory | 64 | Content |
| 56 | Cart | 65 | Support |
| 57 | Ordering | 66 | Reporting |
| 58 | Payments | | |

Keep this table in sync with `SqlErrorMapper.Modules` in `Viento.DataAccess`.
