# Guide: What is AmberDB?

[Turkce Dokumantasyon](TR-Guide-AmberDB-Nedir) | [English Documentation](Guide-What-is-AmberDB)

> **Category:** Getting Started & Fundamental Guides  
> **Subsystem:** Core Architecture (`AmberDB`)  
> **Entry Type:** Overview & Architectural Guide

---

## 1. Definition and Overview

**AmberDB** is a **high-performance, complete, all-in-one database platform built in Perl**.

First engineered in 2005 and modernized in 2026 for CPAN distribution, AmberDB is designed to fulfill every data-layer requirement of an application in a single embedded package—eliminating external SQL servers, separate search engines, session stores, and cache daemons.

Under the hood, AmberDB implements its own forward and reverse indexes, prefix/infix trees, sorting structures, facets, hot/cold priority streams, ACID transaction manager (Strict 2PL + undo journaling), and query engine directly in pure Perl. `DB_File` is used minimally for fast key-value reads and writes; instead of relying on B-Tree, AmberDB builds its own indexing system.

Whether used schemaless for compact array-first records and TTL caches or with schemas for typed fields, `inflate`/`deflate` hash mapping, `rdbm` cross-table search, 1-to-N `repeat_start`/`repeat_ids` repeat blocks (handling master-detail child rows cleanly via a small schema setting instead of separate tables and complex SQL `JOIN`s), AJAX autocomplete, faceted filtering, and CLI management, AmberDB fits everything from lightweight embedded stores to high-traffic web applications and e-commerce backends.

```text
AmberDB All-in-One Database Platform Architecture

 Application Layer (Web / REST API / Worker / CLI)
                     |
                     v
 ┌─────────────────────────────────────────────────────────────┐
 │                         AmberDB                             │
 │  ┌─────────────────┐ ┌─────────────────┐ ┌────────────────┐ │
 │  │ AmberDB::Base   │ │ AmberDB::Index  │ │AmberDB::Transact│ │
 │  │ Schema & CRUD   │ │ Binary Indexes  │ │ ACID & 2PL     │ │
 │  └─────────────────┘ └─────────────────┘ └────────────────┘ │
 │  ┌─────────────────┐ ┌─────────────────┐ ┌────────────────┐ │
 │  │ AmberDB::Cache  │ │ AmberDB::Locale │ │AmberDB::Tools  │ │
 │  │ RAM-Disk (tmpfs)│ │10 Locales & UCA │ │ Reindex/Vacuum │ │
 │  └─────────────────┘ └─────────────────┘ └────────────────┘ │
 └─────────────────────────────────────────────────────────────┘
                     |
                     v
 Operating System Layer (DB_File Hash + POSIX flock + Page Cache)
                     |
                     v
 Physical Storage (dbstore/table/*.db, .inx, .fld, .src, .fac, .slg)
```

---

## 2. Internal Modular Architecture

AmberDB provides a lightweight, dependency-free internal component ecosystem:

| Module | Core Responsibility |
| :--- | :--- |
| **`AmberDB::Base`** | Schema loading (`.table`, `.dbase`), path routing, data serialization, 0-index primary key enforcement, and core CRUD dispatching. |
| **`AmberDB::Index`** | 8-byte packed binary indexes (`.inx`), inverted field matching (`.fld`), full-text search (`.src`), columnar facet navigation (`.fac`), and pre-sorted indexes (`.inx`). |
| **`AmberDB::Transact`** | ACID transaction lifecycle, disk-backed undo journaling (`dbstore/journal/txn_*`), Strict 2PL multi-process locks, and automatic orphaned journal crash recovery (`transact_recover`). |
| **`AmberDB::Ramdisk`** | OS-level RAM-Disk (Linux `tmpfs`, macOS `APFS`, Windows `ImDisk`) shared memory acceleration, TTL expiration, and in-memory table mirroring. |
| **`AmberDB::Locale`** | Regional language engine supporting 10 locales (`gb` [default Global Base], `en`, `tr`, `de`, `fr`, `es`, `ja`, `ru`, `ar`, `az`) with case folding, phonetic softening, accent expansion, and Unicode Collation (UCA). |
| **`AmberDB::Date`** | High-precision date/time calculations, epoch conversions, and localized date formatting. |
| **`AmberDB::Tools`** | Database maintenance, `.amberdb` native backup and restore, reindexing, vacuuming, and integrity verification. |

---

## 3. Key Architectural Pillars

### 1. JOIN-Free Document Model
Replaces expensive relational SQL `JOIN` operations with extensible document blocks. Child rows (e.g., order line items, attribute matrices) are stored horizontally within the parent record and automatically indexed for fast retrieval.

### 2. 8-Byte Packed Binary Indexing
Primary (`.inx`) and secondary indexes are formatted as 8-byte packed binary arrays (`(Q>)*`). This minimizes memory consumption and enables $O(1)$ sub-millisecond pagination (`LIMIT / OFFSET`) using raw zero-copy `substr` slicing (with `use_simple => 1` mode available for arbitrary string keys).

### 3. Strict 2PL ACID Transactions & Undo-Journal
Multi-table operations are guarded by disk-backed undo journals (`dbstore/journal/txn_*`) and Strict Two-Phase Locking (Strict 2PL). In the event of a process crash or power loss, orphaned journals are automatically rolled back in LIFO order upon the next access.

### 4. 2-Pillar Continuous Disaster Recovery
- **Pillar 1 (Continuous WAL Stream):** Every `insert`, `modify`, and `delete` is instantly appended to a daily audit trail at `backup/YYYY/YYYY-MM-DD.csv`.
- **Pillar 2 (Portable .amberdb Archives):** Compressed, SHA-256 verified database snapshots. Derived indexes are omitted to save storage and reconstructed deterministically on restore.

### 5. Intelligent Accent & Phonetic Search
Advanced language handling with word-final phonetic devoicing (`b$/d$/g$ -> p/t/k`), circumflex unfolding (`â/î/û -> a/i/u`), apostrophe suffix splitting, and locale-aware casing provides search-engine quality querying out of the box.

### 6. RAM-Disk Sub-Microsecond Acceleration
High-frequency tables can be mirrored directly into an OS-level shared memory RAM-disk (`tmpfs` on Linux, `APFS RAM-Disk` on macOS, or `ImDisk` on Windows), delivering sub-microsecond $O(1)$ read latencies across all concurrent worker processes.

---

## 4. Comparison with SQL, SQLite, and NoSQL Engines

| Criteria | AmberDB | SQLite | Traditional SQL (MySQL / Pg) | External NoSQL (MongoDB, etc.) |
| :--- | :--- | :--- | :--- | :--- |
| **Architecture** | **Embedded (Zero Daemon)** | Embedded | External Service / TCP Socket | External Service / TCP Socket |
| **Perl Integration** | **Native Perl (Zero Overhead)** | DBI / DBD Layer | DBI / DBD Layer | JSON / BSON Driver |
| **JOIN Overhead** | **Zero (JOIN-Free Blocks)** | High (B-Tree Scans) | High (Disk/Memory JOINs) | Application-Level Stitching |
| **Full-Text Search**| **Built-in (Locale & Accent)**| Extension (FTS5) | External Engine / Fulltext | Built-in / External |
| **Multi-Process Concurrency**| **High (flock + Page Cache)**| Limited (Coarse File Lock) | Very High (MVCC) | Very High |
| **Pagination Speed** | **$O(1)$ (Binary Substring)** | $O(N)$ (Offset Scan) | $O(N)$ (Offset Scan) | $O(N)$ (Cursor Scan) |
| **Memory Footprint** | **Minimal (~2-5 MB)** | Low (~5-10 MB) | High (>100-500 MB) | Very High (>500 MB - 1 GB) |

---

## 5. Related Guides & Concepts

- [Guide: How to Install AmberDB](Guide-Installation)
- [Guide: How to Use AmberDB](Guide-Usage-Quickstart)
- [Guide: Core CRUD Operations](Guide-CRUD-Operations)
- [Concept: Berkeley DB Engine](Concept-Berkeley-DB)
- [Concept: JOIN-Free Architecture](Concept-JOIN-Free-Architecture)
- [Concept: Record Anatomy](Concept-Record-Anatomy)
