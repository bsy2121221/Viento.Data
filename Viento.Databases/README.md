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
