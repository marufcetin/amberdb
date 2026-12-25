# Kavram: Tablo Sema Bayraklari

[Turkce Dokumantasyon](TR-Concept-Schema-Flags) | [English Documentation](Concept-Schema-Flags)

> **Kategori:** Yapilandirma ve Bayraklar  
> **Alt Sistem:** Sema Katmani (`AmberDB::Base`)  
> **Madde Turu:** Tablo Duzeyi Bayrak Referansi

---

## 1. Tanim ve Genel Bakis

**Tablo Sema Bayraklari**, bir tabloya ozgu `schema/${tablo_adi}.table` tanim dosyasi icerisinde yer alan; o tablonun birincil anahtar turunu, onbellek politikasini, indeksleme stratejilerini, silme davranisini ve yasam dongusu kurallarini belirleyen konfigurasyon nitelikleridir.

Global bayraklar tum veritabani oturumunu etkilerken, tablo sema bayraklari **tablo bazinda ozel davranislar** tanimlamaniza olanak tanir.

---

## 2. Tablo Sema Bayraklari Tam Listesi

| Bayrak Adi | Veri Tipi | Varsayilan | Aciklama |
| :--- | :--- | :--- | :--- |
| **`use_simple`** | `boolean` | `0` | `1`: 255 bayta kadar serbest metin anahtarlara (UUID, slug vb.) izin veren basit anahtar-değer modunu açar; `.inx` ikili indeksi üretilmez. |
| **`auto_id`** | `boolean` | `1` | `1`: `insert_id` sirasinda otomatik artan ID tahsis edilir. `0`: ID uygulama tarafindan acikca saglanmalidir. |
| **`keep_deleted`**| `boolean` | `0` | `1`: Silinen kayitlar fiziksel olarak yok edilmek yerine `.del` cop kutusu tablosuna tasinir. |
| **`log_owner`** | `boolean` | `0` | `1`: Kayit ekleme ve degisikliklerinde kullanici, zaman ve eski deger `.aut` denetim gunlugune yazilir. |
| **`use_counter`**| `boolean` | `0` | `1`: Hit/goruntulenme sayaclari icin yuksek eszamanli atomik `.cnt` dosyasini aktiflestirir. |
| **`use_ramdisk`** | `integer` | `0` | RAM-Disk seviyesi: `0` (Disk), `1` (RAM'de sadece indeksler), `2` (Tam RAM-Disk aynası), `3` (Uçucu RAM-disk, salt .db, indexesiz basit KV modu). |
| **`ramdisk_ttl`** | `integer` | `300` | Yalnızca `use_ramdisk => 3` modunda geçerli olan zaman aşımı süresi (saniye). |
| **`table_dir`**   | `string`  | `undef` | Özel depolama alt dizini (örn: `'siparis'` $\rightarrow$ `dbstore/siparis/`, `''` $\rightarrow$ `dbstore/`). Boş bırakılırsa varsayılan `tables/`. |
| **`use_junk`** | `boolean` | `0` | `1`: Sicak/Soguk cift katmanli indekslemeyi aktiflestirir. Pasif kayitlar `.jnk` katmanina ayrilir. |
| **`junk_rule`** | `string` | `""` | Bir kaydin ne zaman soguk katmana gececegini belirleyen kosul kurali (orn: `status eq 0`). |
| **`match_block`**| `ARRAY-ref`| `[]` | Birebir eslesme ikincil indeksinin (`.fld`) olusturulacagi 1-tabanli blok numaralari listesi. |
| **`search_block`**| `ARRAY-ref`| `[]` | Tam metin kelime indeksinin (`.src`) olusturulacagi 1-tabanli blok numaralari listesi. |
| **`facet_block`**| `ARRAY-ref`| `[]` | Cok boyutlu facet filtre bitset indeksinin (`.fac`) olusturulacagi blok numaralari. |
| **`sort_block`** | `ARRAY-ref`| `[]` | Tablo icin on-siralanmis binary indekslerin (`.inx` icinde `s:`) olusturulacagi blok numaralari listesi (orn: `[ 3, 1 ]`). |
| **`slug_block`** | `ARRAY-ref`| `[]` | Cift yonlu SEO URL haritasinin (`.slg`) cikarilacagi bloklar dizisi (orn: `[1, 4, 2]` $\rightarrow$ `1/4/2`). |
| **`repeat_start`**| `integer` | `undef`| Dinamik genisleyen tekrarlayan alt satirlarin (siparis kalemleri) basladigi blok indeksi. |
| **`repeat_ids`** | `integer` | `undef`| Tekrarlayan alt satirlardaki birincil ID'lerin (`$_->[0]`) virgulle birlestirilip yazilacagi hedef blok. |
| **`repeat_field`**| `ARRAY-ref`| `undef`| Alt alanlari (`[hedef_blok, alt_indeks]` veya `[ [hedef_blok, alt_indeks], ... ]`) tekil, sirali ve virgullu olarak hedef bloklara yazar. |
| **`repeat_search`**| `ARRAY-ref`| `undef`| Alt metin alanlarini (`[hedef_blok, alt_indeks]` veya `[ [hedef_blok, alt_indeks], ... ]`) `get_words()` ile sanitize edip sirali olarak hedef bloklara yazar. |

---

## 3. Sema Bayraklari Arasindaki Etkilesimler

```text
Sema Bayraklarinin Dosya Uretim Haritasi

 auto_id            ───────────────> .inx (8-Byte Paketli Birincil Indeks - Q>*)
 match_block        ───────────────> .fld (Birebir Eslesme Indeksi)
 search_block       ───────────────> .src (Tam Metin Arama Indeksi)
 facet_block        ───────────────> .fac & .unq (Facet Bitset & Sozluk Indeksi)
 sort_block         ───────────────> .inx (s: Onceden Siralanmis Binary Indeks)
 slug_block         ───────────────> .slg (URL Slug Haritasi)
 keep_deleted       ───────────────> .del (Cop Kutusu Tablosu)
 log_owner          ───────────────> .aut (Kullanici Denetim Gunlugu)
 use_counter        ───────────────> .cnt (Goruntulenme Sayac Deposu)
 use_ramdisk        ───────────────> RAM-Disk (Fiziksel RAM-Disk Depolama: .db, .inx vb.)
```

---

## 4. Iliskili Maddeler ve Bakiniz

- [Kavram: AmberDB Tablo Semasi](TR-Concept-Table-Schema)
- [Kavram: Global Bayraklar](TR-Concept-Global-Flags)
- [Bayrak: use_ramdisk](TR-Flag-use_ramdisk)
- [Bayrak: ramdisk_ttl](TR-Flag-ramdisk_ttl)
- [Bayrak: table_dir](TR-Flag-table_dir)
- [Bayrak: auto_id](TR-Flag-auto_id)
- [Bayrak: keep_deleted](TR-Flag-keep_deleted)
- [Bayrak: log_owner](TR-Flag-log_owner)
- [Bayrak: use_counter](TR-Flag-use_counter)
- [Bayrak: use_junk](TR-Flag-use_junk)
