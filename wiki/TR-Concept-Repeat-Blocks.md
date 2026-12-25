# Kavram: Tekrarli Genisleyen Bloklar (Repeat Blocks)

[Turkce Dokumantasyon](TR-Concept-Repeat-Blocks) | [English Documentation](Concept-Repeat-Blocks)

> **Kategori:** Mimari Kavramlar ve Prensipler  
> **Alt Sistem:** Veri Modeli ve Dinamik Tablolar (`AmberDB::Base` & `AmberDB::Index`)  
> **Madde Turu:** Ileri Seviye Veri Modeli Rehberi

---

## 1. Tanim ve Amac

**Tekrarli Genisleyen Bloklar (Repeat Blocks)**, iliskisel veritabanlarinda (RDBMS) `1-to-N` (Bire-Cok) iliskiler icin ayri alt tablolar (`order_items`, `invoice_lines`, `product_attributes`) acma ve sorgularda pahali `JOIN` islemleri yapma zorunlulugunu ortadan kaldiran AmberDB ozelligidir.

AmberDB'de bir ana kayit (ornegin bir Siparis), baslik bilgilerinin ardindan istedigi kadar dinamik alt satiri (siparis kalemleri) tek bir kayit icinde yatay olarak tasiyabilir. Motor; semada tanimlanan `repeat_start`, `repeat_ids`, `repeat_field` ve `repeat_search` kurallarina gore bu alt satirlardaki alanlari **otomatik olarak toplar, tekillestirir, sanitize eder ve hedef ozet bloklara yazar**.

```text
Tekrarli Blok Dizi Anatomisi (@record)

 [0..15] Sabit Ust Alanlar             [16] 1. Alt Satir                   [17] 2. Alt Satir
 ┌───────────────────────────────────┐ ┌─────────────────────────────────┐ ┌─────────────────────────────────┐
 │ ID, Musteri, Tarih, Tutar, ...    │ │ ["101", "F10", "MacBook Pro"]   │ │ ["102", "F10", "Magic Mouse"]   │
 └───────────────────────────────────┘ └─────────────────────────────────┘ └─────────────────────────────────┘
                  │                                      │                                   │
                  │                                      └─────────────────┬─────────────────┘
                  v                                                        v
  [12] repeat_ids    (Ana ID'ler, virgullu)     ──────────> "101,102"              (match_block)
  [13] repeat_field  (Tekil alt alan [13, 1])   ──────────> "F10"                  (match_block)
  [14] repeat_search (Sanitize kelimeler [14,2])──────────> "macbook magic mouse pro" (search_block)
```

---

## 2. Sema Yapilandirmasi (`repeat_start`, `repeat_ids`, `repeat_field`, `repeat_search`)

Tablo semasinda (`schema/*.table`) su anahtarlar yapilandirilir:

- **`repeat_start`:** Tekrarlayan alt satirlarin basladigi blok indeksini belirtir (Ornegin `repeat_start => 16`).
- **`repeat_ids`:** Motorun alt satirlardaki birincil ID'leri (`$_->[0]`) otomatik toplayip virgulle birlestirecegi hedef blok numarasidir (Ornegin `repeat_ids => 12`).
- **`repeat_field`:** Alt satirlardaki bir veya birden fazla alani (`[ hedef_blok, alt_indeks ]` veya `[ [hedef_blok, alt_indeks], ... ]`) **tekil (unique), sirali ve virgulle ayrilmis** olarak hedef bloklara yazar (orn: firma, yazar, kategori ID'leri). `.fld` indekslemesi icin hedef bloklar `match_block` listesine eklenir.
- **`repeat_search`:** Alt satirlardaki bir veya birden fazla metin alanini (`[ hedef_blok, alt_indeks ]` veya `[ [hedef_blok, alt_indeks], ... ]`) boslukla birlestirip `get_words($joined, "write", $tableid)` ile sanitize eder ve sirali olarak hedef bloga yazar. `.src` tam metin aramasi icin hedef blok `search_block` listesine eklenir.

```perl
# dbstore/schema/order_master.table
{
    name          => "Siparisler",
    repeat_ids    => 12,                   # Alt urun ID'lerinin toplanacagi blok (Orn: "101,102,103")
    repeat_field  => [ [ 13, 1 ] ],        # 13. blok <- repeat[1] (firma ID'leri, tekil)
    repeat_search => [ 14, 2 ],            # 14. blok <- repeat[2] (urun basliklari, sanitize kelimeler)
    repeat_start  => 16,                   # 16. bloktan itibaren baslayan tekrarlayan satirlar

    match_block   => [ 1, 12, 13 ],        # Musteri, urun ID ve firma ID indeksleri (.fld)
    search_block  => [ 14 ],               # Tekrarlayan satir arama kelimeleri (.src)

    fields => [
        { id => "id",            name => "Siparis ID",     type => "num" },
        { id => "customer_id",   name => "Musteri ID",     type => "num" },     # 1
        { id => "order_date",    name => "Siparis Tarihi", type => "date" },    # 2
        # ... (Diger sabit alanlar 3..11) ...
        { id => "product_ids",   name => "Urun Kayit ID'leri", type => "text" }, # 12 (repeat_ids hedefi)
        { id => "vendor_ids",    name => "Firma ID'leri",  type => "text" },    # 13 (repeat_field hedefi)
        { id => "item_search",   name => "Urun Arama",     type => "text" },    # 14 (repeat_search hedefi)
        { id => "order_total",   name => "Toplam Tutar",   type => "num" },     # 15
        { id => "items",         name => "Urun Kalemleri", type => "repeat" },  # 16 (repeat_start sablonu)
    ],
}
```

---

## 3. Otomatik Calisma Mantigi (`repeat_fields`)

Her `add`, `add_list`, `modify`, `modify_list`, `update_field`, `insert_field`, `delete_field` ve `deflate` cagrisinda motor `repeat_fields($table_info, $tableid, @record)` fonksiyonunu calistirir:

1. `@record[$repeat_start..$#record]` dilimindeki tum alt satirlari tarar.
2. **`repeat_ids`:** Her bir alt satirin `0.` elemanini (urun ID'si) alir ve `,` ile birlestirip hedef bloga yazar.
3. **`repeat_field`:** Her `[hedef_blok, alt_indeks]` cifti icin `$_->[$alt_indeks]` degerlerini tekillestirir, siralar ve `,` ile birlestirir.
4. **`repeat_search`:** Her `[hedef_blok, alt_indeks]` cifti icin `$_->[$alt_indeks]` metinlerini `" "` ile birlestirir, `get_words($joined, "write", $tableid)` ile sanitize eder ve `join(" ", sort keys %words)` olarak yazar.
5. Tekrarlayan satir kalmamissa tanimli ozet bloklari temizler.

Uc mekanizma birbirinden bagimsizdir; tek basina veya birlikte kullanilabilir.

---

## 4. Pratik Kod Ornegi

```perl
use AmberDB;

my $adb = AmberDB->new(path => { dbase_dir => "./dbstore" });

# order_master sema ozeti:
#   repeat_ids    => 12,                   # $_->[0] (Urun ID'leri)
#   repeat_field  => [ [13, 1], [14, 2] ], # 13: Firma ID'leri (tekil), 14: Kategori ID'leri (tekil)
#   repeat_search => [ 15, 3 ],            # 15: Urun basliklari (sanitize kelimeler)
#   repeat_start  => 16,
#   match_block   => [ 1, 12, 13, 14 ],    # Musteri, Urun, Firma, Kategori (.fld)
#   search_block  => [ 15 ],               # Urun arama kelimeleri (.src)

my @siparis = (
    0,                      # [0] Otomatik Siparis ID
    1001,                   # [1] Musteri ID
    "2026-09-01",           # [2] Tarih
    "", "", "", "", "", "", "", "", "", # [3..11] Sabit ust alanlar
    "",                     # [12] repeat_ids    (otomatik: "101,102")
    "",                     # [13] repeat_field  (otomatik: "F10")
    "",                     # [14] repeat_field  (otomatik: "C5,C8")
    "",                     # [15] repeat_search (otomatik: "m3 macbook magic mouse pro")

    # 16. Blok ve sonrasi: Tekrarlayan Urun Kalemleri ([UrunID, FirmaID, KategoriID, Baslik, Adet, Fiyat])
    [ 101, "F10", "C5", "MacBook Pro M3", 1, 64999.00 ], # [16] 1. Kalem
    [ 102, "F10", "C8", "Magic Mouse 3",  1, 9999.00  ], # [17] 2. Kalem
);

# 2. Kaydi ekle
my $siparis_id = $adb->insert_id("order_master", @siparis);

my @okunan = $adb->read_id("order_master", $siparis_id);
print "Urun ID'leri    : $okunan[12]\n"; # "101,102"
print "Firma ID'leri   : $okunan[13]\n"; # "F10"      (tekillestirildi)
print "Kategori ID'leri: $okunan[14]\n"; # "C5,C8"    (tekil ve sirali)
print "Arama Kelimeleri: $okunan[15]\n"; # "m3 macbook magic mouse pro"
```

---

## 5. JOIN'suz Capraz Arama ve Eslestirme Ornekleri

`repeat_ids`, `repeat_field` ve `repeat_search` yazma sirasinda alt satir ozelliklerini ana kaydin `.fld` ve `.src` indekslerine tasidigi icin, farkli varliklar arasindaki capraz sorgular SQL `JOIN` olmadan dogrudan `order_master` uzerinde calisir:

```perl
# 1. 101 nolu urunu hangi siparisler (ve hangi musteriler) iceriyor?
my ($toplam, @siparisler) = $adb->fetch_field("order_master", 12, 101, { offset => 0, limit => 20 });

# 2. F10 firmasinin urunlerini iceren tum siparisler
($toplam, @siparisler) = $adb->fetch_field("order_master", 13, "F10", { offset => 0, limit => 20 });

# 3. Tekrarlayan urun basliklari icinde tam metin arama (repeat_search -> .src)
($toplam, @siparisler) = $adb->search_table("order_master", "macbook pro", { offset => 0, limit => 20 });

# 4. Capraz filtre: 1001 nolu musterinin F10 firmasindan aldigi ve "magic mouse" iceren siparisleri (.src + .fld kesisimi)
($toplam, @siparisler) = $adb->search_table(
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

# 5. Capraz filtre: Hem F10 firmasindan hem C8 kategorisinden urun iceren siparisler
($toplam, @siparisler) = $adb->search_table(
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

> **Ipucu:** Firma ID veya kategori ID gibi degerleri siparis anindaki haliyle (snapshot) tekrarlayan satirin icinde tutmak, urunun firmasi sonradan degisse bile gecmis siparisleri bozmaz ve yazma sirasinda ek yabanci tablo okumasini ortadan kaldirir.

---

## 6. Avantajlari

1. **Sifir SQL JOIN Maliyeti:** Siparis ve kalemleri tek bir BDB kaydinda tutulur; tek bir $O(1)$ disk okumasiyla siparis tum satirlariyla birlikte belleğe gelir.
2. **Cift Yonlu Hizli Arama:** `match_block => [12]` sayesinde "Hangi siparislerde 101 nolu urun satildi?" sorusu milisaniyeden kisa surede yanitlanir.
3. **Atomik Butunluk:** Siparis guncellendiginde veya silindiginde alt kalemler de ayni transaction icinde tek hamlede guncellenir/silinir; yetim (orphan) satir riski yoktur.

---

## 7. Iliskili Maddeler ve Bakiniz

- [Kavram: JOIN-Free Mimari](TR-Concept-JOIN-Free-Architecture)
- [Kavram: AmberDB Tablo Semasi](TR-Concept-Table-Schema)
- [Metot: fetch_field](TR-Method-field_fetch)
- [Metot: search_table](TR-Method-search_table)
- [Metot: insert_id](TR-Method-insert_id)
