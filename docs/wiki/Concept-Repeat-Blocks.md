# Concept: Repeating Extensible Blocks (Repeat Blocks)

[Turkce Dokumantasyon](TR-Concept-Repeat-Blocks) | [English Documentation](Concept-Repeat-Blocks)

> **Category:** Core Concepts & Architecture  
> **Subsystem:** Data Model & Dynamic Tables (`AmberDB::Base` & `AmberDB::Index`)  
> **Entry Type:** Advanced Data Modeling Guide

---

## 1. Definition and Purpose

**Repeating Extensible Blocks (Repeat Blocks)** is an AmberDB architecture feature designed to eliminate separate relational child tables (e.g. `order_items`, `invoice_lines`, `product_variants`) and the expensive SQL `JOIN` bottlenecks associated with `1-to-N` relationships.

In AmberDB, a parent document (such as an Order) carries arbitrary dynamic sub-rows horizontally across its record array. Based on schema-defined `repeat_start`, `repeat_ids`, `repeat_field`, and `repeat_search` configurations, the engine **automatically aggregates, deduplicates, sanitizes, and projects summary blocks** on every write.

```text
Repeating Block Array Architecture (@record)

 [0..15] Fixed Header Fields           [16] Sub-Row 1                      [17] Sub-Row 2
 ┌───────────────────────────────────┐ ┌─────────────────────────────────┐ ┌─────────────────────────────────┐
 │ ID, Customer, Date, Total, ...    │ │ ["101", "F10", "MacBook Pro"]   │ │ ["102", "F10", "Magic Mouse"]   │
 └───────────────────────────────────┘ └─────────────────────────────────┘ └─────────────────────────────────┘
                  │                                      │                                   │
                  │                                      └─────────────────┬─────────────────┘
                  v                                                        v
  [12] repeat_ids    (Primary IDs, comma-joined)  ──────────> "101,102"              (match_block)
  [13] repeat_field  (Unique sub-field [13, 1])   ──────────> "F10"                  (match_block)
  [14] repeat_search (Sanitized words [14, 2])    ──────────> "macbook magic mouse pro" (search_block)
```

---

## 2. Schema Configuration (`repeat_start`, `repeat_ids`, `repeat_field`, `repeat_search`)

Configured within the table schema file (`schema/*.table`):

- **`repeat_start`:** The 1-based block index where dynamic repeating rows begin (e.g. `repeat_start => 16`).
- **`repeat_ids`:** Target block index where the engine joins each child row's primary ID (`$_->[0]`) with commas (e.g. `repeat_ids => 12`).
- **`repeat_field`:** Maps one or more child sub-fields (`[ target_blk, sub_idx ]` or `[ [target_blk, sub_idx], ... ]`) into target blocks as **unique, sorted, comma-separated** values (e.g. vendor, author, category IDs). Add those target blocks to `match_block` for `.fld` indexing.
- **`repeat_search`:** Maps one or more child text sub-fields (`[ target_blk, sub_idx ]` or `[ [target_blk, sub_idx], ... ]`) into target blocks by joining them with spaces and sanitizing via `get_words($joined, "write", $tableid)`. Add those target blocks to `search_block` for `.src` full-text indexing.

```perl
# dbstore/schema/order_master.table
{
    name          => "Orders",
    repeat_ids    => 12,                   # Target block for child primary IDs ("101,102,103")
    repeat_field  => [ [ 13, 1 ] ],        # Target block 13 <- unique values of repeat[1] (vendor IDs)
    repeat_search => [ 14, 2 ],            # Target block 14 <- sanitized words of repeat[2] (titles)
    repeat_start  => 16,                   # Starting block index for dynamic repeating child rows

    match_block   => [ 1, 12, 13 ],        # Index customer, product IDs, and vendor IDs (.fld)
    search_block  => [ 14 ],               # Index repeating item search words (.src)

    fields => [
        { id => "id",            name => "Order ID",       type => "num" },
        { id => "customer_id",   name => "Customer ID",    type => "num" },     # 1
        { id => "order_date",    name => "Order Date",     type => "date" },    # 2
        # ... (Fixed header fields 3..11) ...
        { id => "product_ids",   name => "Product IDs",    type => "text" },    # 12 (repeat_ids target)
        { id => "vendor_ids",    name => "Vendor IDs",     type => "text" },    # 13 (repeat_field target)
        { id => "item_search",   name => "Item Search",    type => "text" },    # 14 (repeat_search target)
        { id => "order_total",   name => "Total Amount",   type => "num" },     # 15
        { id => "items",         name => "Order Items",    type => "repeat" },  # 16 (repeat_start template)
    ],
}
```

---

## 3. Automated Engine Pipeline (`repeat_fields`)

During every `add`, `add_list`, `modify`, `modify_list`, `update_field`, `insert_field`, `delete_field`, and `deflate` call, the engine runs `repeat_fields($table_info, $tableid, @record)`:

1. Slices the variable array tail `@record[$repeat_start..$#record]`.
2. **`repeat_ids`:** Extracts element `0` from each child row and joins non-empty values with `,`.
3. **`repeat_field`:** For each `[target_blk, sub_idx]` pair, collects unique non-empty values from `$_->[$sub_idx]`, sorts them, and joins with `,`.
4. **`repeat_search`:** For each `[target_blk, sub_idx]` pair, joins non-empty values from `$_->[$sub_idx]` with `" "`, sanitizes with `get_words($joined, "write", $tableid)`, and stores `join(" ", sort keys %words)`.
5. If no repeat rows exist, clears any configured summary target blocks within record bounds.

Each mechanism is independent: `repeat_ids`, `repeat_field`, and `repeat_search` can be used alone or together.

---

## 4. Practical Code Example

```perl
use AmberDB;

my $adb = AmberDB->new(path => { dbase_dir => "./dbstore" });

# Schema summary for order_master:
#   repeat_ids    => 12,                   # $_->[0] (Product IDs)
#   repeat_field  => [ [13, 1], [14, 2] ], # 13: Vendor IDs (unique), 14: Category IDs (unique)
#   repeat_search => [ 15, 3 ],            # 15: Item titles (sanitized words)
#   repeat_start  => 16,
#   match_block   => [ 1, 12, 13, 14 ],    # Customer, Product, Vendor, Category (.fld)
#   search_block  => [ 15 ],               # Item search words (.src)

my @order = (
    0,                      # [0] Auto-increment Order ID
    1001,                   # [1] Customer ID
    "2026-09-01",           # [2] Date
    "", "", "", "", "", "", "", "", "", # [3..11] Fixed header placeholders
    "",                     # [12] repeat_ids    (auto: "101,102")
    "",                     # [13] repeat_field  (auto: "F10")
    "",                     # [14] repeat_field  (auto: "C5,C8")
    "",                     # [15] repeat_search (auto: "m3 macbook magic mouse pro")

    # Block 16+: Repeating Order Line Items ([ ItemID, VendorID, CategoryID, Title, Qty, UnitPrice ])
    [ 101, "F10", "C5", "MacBook Pro M3", 1, 2399.00 ], # [16] Item 1
    [ 102, "F10", "C8", "Magic Mouse 3",  1, 200.00  ], # [17] Item 2
);

# 2. Insert order
my $order_id = $adb->insert_id("order_master", @order);

my @fetched = $adb->read_id("order_master", $order_id);
print "Product IDs   : $fetched[12]\n"; # "101,102"
print "Vendor IDs    : $fetched[13]\n"; # "F10"      (deduplicated)
print "Category IDs  : $fetched[14]\n"; # "C5,C8"    (unique, sorted)
print "Search Words  : $fetched[15]\n"; # "m3 macbook magic mouse pro"
```

---

## 5. JOIN-Free Cross-Search & Matching Examples

Because `repeat_ids`, `repeat_field`, and `repeat_search` project child attributes into parent `.fld` and `.src` indexes at write time, cross-entity questions run directly against `order_master` with zero SQL `JOIN`s:

```perl
# 1. Which orders (and customers) contain Product #101?
my ($total, @orders) = $adb->fetch_field("order_master", 12, 101, { offset => 0, limit => 20 });

# 2. Which orders include any product from Vendor F10?
($total, @orders) = $adb->fetch_field("order_master", 13, "F10", { offset => 0, limit => 20 });

# 3. Full-text search inside repeating order item titles (via repeat_search -> .src)
($total, @orders) = $adb->search_table("order_master", "macbook pro", { offset => 0, limit => 20 });

# 4. Cross-filter: Customer #1001's orders containing "magic mouse" from Vendor F10 (.src AND .fld intersection)
($total, @orders) = $adb->search_table(
    "order_master",
    "magic mouse",
    {
        offset => 0,
        limit  => 20,
        filter => {
            1  => 1001,   # customer_id
            13 => "F10",  # vendor_ids (repeat_field)
        },
    }
);

# 5. Cross-filter: Orders containing Vendor F10 AND Category C8
($total, @orders) = $adb->search_table(
    "order_master",
    "macbook pro",
    {
        filter => {
            13 => "F10",
            14 => "C8",
        },
    }
);
```

> **Tip:** Store snapshot values (such as vendor ID or category ID at the time of sale) inside each repeating row. This keeps historical orders accurate even if a product changes vendor later, and avoids extra foreign-table reads on write.

---

## 6. Architectural Benefits

1. **Zero SQL JOIN Bottlenecks:** The parent document and all child lines are retrieved in a single $O(1)$ disk read.
2. **Instant Inverted Queries:** Querying orders containing a specific product executes via fast inverted field index (`.fld`) lookups.
3. **Atomic Consistency:** Parent and child data are committed or rolled back atomically within the same record payload, preventing orphan records.

---

## 7. See Also & Related Topics

- [Concept: JOIN-Free Architecture](Concept-JOIN-Free-Architecture)
- [Concept: Table Schema](Concept-Table-Schema)
- [Method: fetch_field](Method-field_fetch)
- [Method: search_table](Method-search_table)
- [Method: insert_id](Method-insert_id)
