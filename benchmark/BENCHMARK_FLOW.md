# AmberDB Benchmark Akış Rehberi

Bu belge, `benchmark/` altındaki testlerin baştan sona nasıl bir yol izlediğini, hangi şartlar altında adil/gerçekçi ölçüm yapıldığını ve hangi çıktıların üretildiğini özetler.

---

## Sağlanan Şartlar ve Ölçüm İlkeleri

Testlerin önbellek (cache) yanlılığından ve ertelenmiş disk yazma etkisinden arındırılması için aşağıdaki şartlar uygulanır:

1. **Ön Süreçte Rastgele Sorgu Üretimi ([prepare_queries.pl](file:///c:/Apache24/htdocs/my-cpan/amberdb/benchmark/prepare_queries.pl))**
   - Testler başlamadan önce kaynak TSV dosyası (`imdb_movies_master.tsv` veya `imdb_movies.tsv`) taranır.
   - 1.000 rastgele `point_read` ID'si, rastgele `read_all` offset'i (%70–%80 aralığı), rastgele yönetmen/tür/yıl aralığı, multi-word ve 3 adet omnibox sorgusu tek bir `results/queries_<total>.json` dosyasına yazılır.
   - **Aynı sorgu seti** hem AmberDB hem SQLite koşularına birebir uygulanır; sorgu seçimi test süresinin dışında tutulur.
2. **Süreç İzolasyonu ve Çift Turlu Dengeleme ([run_benchmark.pl](file:///c:/Apache24/htdocs/my-cpan/amberdb/benchmark/run_benchmark.pl))**
   - Her motor tamamen ayrı bir OS sürecinde çalıştırılır; motorlar arasında varsayılan `cooldown=10` saniye beklenir.
   - `-counterbalance` bayrağıyla `A -> B` ve `B -> A` şeklinde iki tur çalıştırılıp tüm metriklerin ortalaması alınabilir.
3. **Doğrudan Fiziksel Diskten Okuma (Varsayılan Soğuk Okuma / Opsiyonel `-warmup`)**
   - Ne AmberDB ne SQLite için Ramdisk kullanılmaz.
   - Okuma ve arama testleri varsayılan olarak soğuk (cold) başlar; istenirse `-warmup` bayrağıyla `paginated_read_all(0, 1)` ve `fulltext_search("movie")` ön ısıtması etkinleştirilebilir.
4. **SQLite Cache ve Fiziksel Senkronizasyon Ayarları ([SQLite.pm](file:///c:/Apache24/htdocs/my-cpan/amberdb/benchmark/lib/Drivers/SQLite.pm))**
   - Yazma sırasında `PRAGMA synchronous = FULL;` kullanılır; işletim sistemine ertelenmiş (deferred) yazma devredilmez, fiziksel `fsync` zorlanır.
   - `PRAGMA wal_checkpoint(TRUNCATE);` işlemi `ingest()` bitmeden **önce** (ölçüm penceresi içinde) çalıştırılır; böylece WAL dosyasının ana `.db` dosyasına aktarılması ingest süresine dahil edilir.
   - Okuma oturumunda (`open_for_read()`) `PRAGMA cache_size = 0;` ve `PRAGMA temp_store = FILE;` ayarlanarak SQLite'ın kendi bellek içi sayfa önbelleği devre dışı bırakılır.

---

## Genel Akış Diyagramı

```mermaid
flowchart TD
    A["run_benchmark.pl (Orkestratör)"] -->|"0. Ön Süreç"| P["prepare_queries.pl<br/>(TSV -> results/queries_total.json)"]
    P -->|"Her motor için ayrı OS süreci<br/>(aynı queries_total.json)"| B["test.pl (Tek Motor Koşusu)"]
    B -->|"1. Adım"| C["DataNormalizer::normalize_file<br/>(TSV -> movies, directors, actors, genres, languages)"]
    C -->|"action=read ise atlanır"| D["2. Adım: driver->init<br/>(Şema / Dizin / İndeks / sync=FULL)"]
    D --> E["3. Adım: driver->ingest + BenchmarkMetrics<br/>(WAL checkpoint dahil süre, RAM, CPU, Disk)"]
    E --> F["driver->finish_write<br/>(Yazma oturumunu kapat)"]
    F -->|"action=write ise çıkış"| G["Çıkış"]
    F -->|"action=all"| H["driver->open_for_read<br/>(cache_size=0, temp_store=FILE)"]
    C -->|"action=read"| H
    H --> I["4. Adım: Random Point Read<br/>(queries.json içindeki 1.000 ID)"]
    I --> J["5. Adım: Soğuk Okuma & Arama Testleri<br/>(Warmup yok: read_all, field_fetch, complex, director_year, multiword, omnibox)"]
    J --> K["6. Adım: Çıktılar<br/>results/*_audit.txt & results/*.json"]
    K -->|"3 sn soğuma (cooldown)"| A
    A -->|"Tüm motorlar bitince"| L["report.pl<br/>(BENCHMARK_REPORT.md üretimi)"]
```

---

## 1. Ön Süreç: `prepare_queries.pl`

[prepare_queries.pl](file:///c:/Apache24/htdocs/my-cpan/amberdb/benchmark/prepare_queries.pl) test motorları çalıştırılmadan önce çağrılır:

- `imdb_movies_master.tsv` (yoksa `imdb_movies.tsv`) dosyasından ilk `total` kaydı `DataNormalizer` ile okur.
- Verilen `seed` ile tekrarlanabilir ancak her koşuda değişen rastgele sorgu hedefleri üretir ve `benchmark/results/queries_<total>.json` dosyasına kaydeder.
- `test.pl` doğrudan çalıştırıldığında belirtilen `queries` dosyası yoksa otomatik olarak `prepare_queries.pl` çağrılır.

---

## 2. Orkestrasyon: `run_benchmark.pl`

[run_benchmark.pl](file:///c:/Apache24/htdocs/my-cpan/amberdb/benchmark/run_benchmark.pl) çoklu motor testlerini yönetir:

1. CLI parametrelerini ayrıştırır (`total`, `motors`/`engines`, `-with-index`/`-indexed`, `action`, `seed`).
2. Önce `prepare_queries.pl` ile ortak `queries_<total>.json` dosyasını oluşturur.
3. `motors` listesindeki **her motor için ayrı bir OS süreci** başlatır ve aynı `queries=<dosya>` yolunu iletir:
   ```text
   perl -Ilib benchmark/test.pl motor=<motor> total=<total> [-with-index] [action=...] queries=".../results/queries_<total>.json"
   ```
4. Her motor koşusundan sonra **3 saniye** bekler (`sleep(3)`).
5. Tüm motorlar tamamlandığında [report.pl](file:///c:/Apache24/htdocs/my-cpan/amberdb/benchmark/report.pl) ile karşılaştırmalı Markdown raporunu üretir.

---

## 3. Tek Motor Test Koşusu: `test.pl`

[test.pl](file:///c:/Apache24/htdocs/my-cpan/amberdb/benchmark/test.pl) tek bir veritabanı/arama motoru (`amberdb` veya `sqlite`) üzerinde şu adımları çalıştırır:

### Adım 1/5 - Veri Yükleme ve Normalizasyon
- [DataNormalizer.pm](file:///c:/Apache24/htdocs/my-cpan/amberdb/benchmark/lib/DataNormalizer.pm) (`normalize_file`) ilk `total` satırı okur; `director`, `actor`, `genre` ve `language` alanlarını sayısal ID'lere dönüştürür.

### Adım 2/5 ve 3/5 - Şema Kurulumu ve Bulk Ingest (`action != 'read'`)
1. **`$driver->init($total, $with_index)`**: Motorun şemasını ve `-with-index` durumuna göre indekslerini hazırlar (`SQLite.pm`: `journal_mode=WAL`, `synchronous=FULL`).
2. **[BenchmarkMetrics.pm](file:///c:/Apache24/htdocs/my-cpan/amberdb/benchmark/lib/BenchmarkMetrics.pm)**: `start()` ile başlangıç zamanı, RAM ve CPU sayaçlarını alır.
3. **`$driver->ingest($norm_data)`**: Toplu veriyi yazar. `SQLite.pm` commit sonrasında `PRAGMA wal_checkpoint(TRUNCATE);` işlemini ölçüm bitmeden tamamlar.
4. **`stop()` + `get_disk_size_mb()`**: Süre, hız (`records/sec`), tepe RAM, RAM artışı, CPU süresi ve disk boyutunu hesaplar.
5. **`$driver->finish_write()`**: Yazma bağlantısını kapatır ve 1 saniye bekler (`action=write` ise burada çıkılır).

### Okuma Oturumu Açılışı
- **`$driver->open_for_read()`**: Diske yazılmış veriler üzerinde temiz bir okuma oturumu açar (`SQLite.pm`: `synchronous=FULL`, `cache_size=0`, `temp_store=FILE`).

### Adım 4/5 - Rastgele Point Read (Nokta Okuma)
- `queries_<total>.json` içindeki `point_read_ids` listesi (en fazla 1.000 ID) sırayla `$driver->point_read($id)` ile sorgulanır.
- Hesaplanan metrikler: `QPS`, `Avg`, `Min`, `P95`, `Max` gecikme (`us`).

### Adım 5/5 - Sorgular ve Full-Text Arama (Warmup Yok)
Ön ısıtma (warmup) yapılmadan, doğrudan `queries_<total>.json` içindeki hedeflerle şu 6 sorgu grubu çalıştırılır:

| Sıra | Test | Sürücü Metodu | Açıklama |
| :--- | :--- | :--- | :--- |
| **A** | Paginated Scan (`read_all`) | `paginated_read_all($offset, 20)` | Ön süreçte seçilen %70–%80 arası offset'ten 20 tam kayıt çeker. |
| **B** | Single-Block Fetch (`field_fetch`) | `single_block_fetch(3, $dir_id, 0, 20)` | Seçilen yönetmene ait ilk 20 tam film kaydını getirir. |
| **C** | Multi-Field Filter | `complex_query({ director_id, genre_id, language_id })` | Yönetmen + Tür + Dil (`English`) kesişimini sorgular. |
| **D** | Multi-Block Range | `query_director_year($dir_id, $ymin, $ymax)` | Yönetmen + 26 yıllık tarih aralığı sorgusu yapar. |
| **E** | Multi-Word Across Blocks | `query_multiword_blocks($mw_query)` | Film adından bir kelime + yönetmen soyadı ile bloklar arası arama yapar. |
| **F** | Omnibox Search | `fulltext_search($q)` | Ön süreçte seçilen 3 adet çok kelimeli tam metin sorgusu çalıştırır. |

### Adım 6 - Audit ve JSON Çıktıları
1. **`benchmark/results/<motor>_<total>_audit.txt`**: Her sorgu grubundan dönen ilk en fazla 20 kaydı denetim dosyasına yazar.
2. **`benchmark/results/<motor>_<total>_<indexed|unindexed>.json`** (ve `<motor>_<total>.json`): Tüm metrikleri JSON olarak kaydeder.
3. **`$driver->cleanup()`**: Sürücü handle'larını temizler.

---

## 4. Raporlama: `report.pl`

[report.pl](file:///c:/Apache24/htdocs/my-cpan/amberdb/benchmark/report.pl) `benchmark/results/*.json` dosyalarını tarar (`queries_*.json` dosyalarını motor alanı olmadığı için otomatik atlar) ve `BENCHMARK_REPORT.md` çıktısını üretir.

---

## Sık Kullanılan Komut Örnekleri

```powershell
# Tam karşılaştırmalı koşu (ön süreç + AmberDB + SQLite, indeksli)
C:\msys64\usr\bin\perl.exe -Ilib benchmark/run_benchmark.pl total=5000 motors=amberdb,sqlite -with-index

# Sadece ortak rastgele sorgu setini önceden üretmek
C:\msys64\usr\bin\perl.exe -Ilib benchmark/prepare_queries.pl total=5000

# Sadece tek motor çalıştırma (indekssiz)
C:\msys64\usr\bin\perl.exe -Ilib benchmark/test.pl motor=amberdb total=5000

# Önceden yazılmış disk verisi üzerinden sadece okuma/sorgu testi
C:\msys64\usr\bin\perl.exe -Ilib benchmark/test.pl motor=amberdb total=5000 -with-index action=read

# Sadece rapor üretme
C:\msys64\htdocs\my-cpan\amberdb\benchmark\report.pl total=5000 -with-index
```
