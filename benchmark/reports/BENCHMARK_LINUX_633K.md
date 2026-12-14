# AmberDB Multi-Engine Benchmark Report

Comparative performance benchmarks across **Speed**, **Resource Cost (RAM/CPU/Disk)**, and **Search Quality**.

Generated at: Mon Dec 14 18:18:26 2026

## Dataset Size: 633,403 Movies | Mode: INDEXED

### 1. Ingestion (Batch Bulk Load)

| Engine | Ingest Time | Throughput | Peak RAM | RAM Growth | CPU Total | Disk Size |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **AmberDB** | 126.3915 s | **5,012 rec/s** | 3698.36 MB | +2844.85 MB | 126.2350 s | **560.79 MB** |
| **SQLite** | 14.3090 s | **44,316 rec/s** | 1009.23 MB | +168.79 MB | 14.1900 s | **257.96 MB** |

### 2. Point Read Latency (Random Primary Key Lookups)

| Engine | Queries | Throughput | Avg Latency | P95 Latency | Min Latency | Max Latency |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **AmberDB** | 1,000 | **488,095 ops/s** | **2.0 µs** | 3.1 µs | 1.0 µs | 20.9 µs |
| **SQLite** | 1,000 | **38,620 ops/s** | **25.9 µs** | 37.0 µs | 16.8 µs | 117.6 µs |

### 3. Paginated Scan (`read_all` - Offset: 459,353, Limit: 20)

| Engine | Total Records | Offset | Records Fetched | Duration |
| :--- | :---: | :---: | :---: | :---: |
| **AmberDB** | 633,403 | 459,353 | **20 records** | **17.46 ms** |
| **SQLite** | 633,403 | 459,353 | **20 records** | **36.25 ms** |

### 4. Single-Block Fetch (Tony Picciotti: All Scanned, First 20 Full Records Returned)

| Engine | Total Matched | Records Fetched | Duration |
| :--- | :---: | :---: | :---: |
| **AmberDB** | 5 | **5 full records** | **1.04 ms** |
| **SQLite** | 5 | **5 full records** | **0.22 ms** |

### 5. Multi-Field Filter (Director + Genre + Language: Full Records)

| Engine | Matched Full Records | Duration |
| :--- | :---: | :---: |
| **AmberDB** | 1 | **1.40 ms** |
| **SQLite** | 1 | **0.15 ms** |

### 6. Multi-Block Query (Tony Picciotti & Year: 2008-2034: Full Records)

| Engine | Matched Full Records | Duration |
| :--- | :---: | :---: |
| **AmberDB** | 4 | **1.57 ms** |
| **SQLite** | 4 | **0.08 ms** |

### 7. Multi-Word Across Blocks (`Honour Picciotti`: Full Records)

| Engine | Matched Full Records | Duration |
| :--- | :---: | :---: |
| **AmberDB** | 1 | **1.31 ms** |
| **SQLite** | 1 | **0.29 ms** |

### 8. Omnibox Multi-Word Cross-Block Search (Full 10-Column Records)

| Engine | Search Query | Matched Full Records | Duration |
| :--- | :--- | :---: | :---: |
| **AmberDB** | `igarashi 2000 ensoku` | **1 full records** | **1.71 ms** |
| **AmberDB** | `ilisuan 2022 mirciulica` | **1 full records** | **1.67 ms** |
| **AmberDB** | `masset-depasse 2018 mothers'` | **1 full records** | **1.70 ms** |
| **SQLite** | `igarashi 2000 ensoku` | **1 full records** | **0.30 ms** |
| **SQLite** | `ilisuan 2022 mirciulica` | **1 full records** | **0.31 ms** |
| **SQLite** | `masset-depasse 2018 mothers'` | **1 full records** | **0.43 ms** |

---

