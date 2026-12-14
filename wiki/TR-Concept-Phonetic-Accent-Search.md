# Kavram: Fonetik Aksan Arama ve Dil Normalizasyonu

[Turkce Dokumantasyon](TR-Concept-Phonetic-Accent-Search) | [English Documentation](Concept-Phonetic-Accent-Search)

> **Kategori:** Mimari Kavramlar ve Prensipler  
> **Alt Sistem:** Arama ve Cok Dilli Motor (`AmberDB::Locale`, `AmberDB::Index`)  
> **Madde Turu:** Mimari Kavram

---

## 1. Tanim ve Genel Bakis

**Fonetik Aksan Arama ve Dil Normalizasyonu**, AmberDB'nin tam metin kelime indeksleme ve arama alt sistemidir (`.src` dosyalari).

Harici agir arama sunucularina (Elasticsearch veya Solr gibi) bagimli kalmaksizin, AmberDB veritabani cekirdegine gomulu olarak `gb` ve `en` dışında desteklenen 8 dilde (`tr`, `de`, `fr`, `es`, `ja`, `ru`, `ar`, `az`) akilli dilbilimsel normalizasyon uygular.

```text
AmberDB Kelime Token Normalizasyon Boru Hatti
Giris Metni: "Murad'ın Âlâ Kitabı & Dağcı Çadırı"
                      
1. Kesme Isareti ve Ek Ayirma      > "Murad Muradin Âlâ Kitabı Dağcı Çadırı"
                      
2. Sapka ve Aksan Acilimi (â->a)   > "murad muradin ala kitabi dagci cadiri"
                      
3. Kelime Sonu Sertlesme (b/d/g$)  > "murat muradin ala kitabi dagci cadiri"
                      
4. Ters Kelime Indeksleme (.src)   > Aninda coklu eslesme kabiliyeti
```

---

## 2. Temel Dil Yetenekleri

1. **Sapka ve Aksan Acilimi:** Sapkalı ve aksanlı harfleri yerel kurallara gore acar (`â/î/û` -> `a/i/u`, `é/è/ê` -> `e`). Kullanici `"ala"` arattiginda `"Âlâ"` baslikli urun eslesir.
2. **Fonetik Son-Unsuz Sertlesmesi (Final Devoicing):** Kelime sonundaki tonlu unsuzleri sert karsiliklarina normalize eder (`b$/d$/g$` -> `p/t/k`). Ornegin `"Murad"` (ve ek ayrildiktan sonra `"Murad'ın"`) `"murat"` olarak, `"Kitab"` `"kitap"` olarak eslesir (kelime basindaki veya ortasindaki sesler degismez: `"Dağcı"` -> `"dagci"` olarak kalir).
3. **Turkce Karakter Uyumu:** Noktali/noktasiz `ı/I` ve `i/İ` donusumunu hatasiz yonetir; standart ASCII kucultme hatalarini onler.
4. **Kesme Isareti (Apostrof) Temizligi:** Govdesi en az 2 harfli kelimelerde kesme isaretinden sonraki ekleri ayirir (`"Ahmet'in"`, `"İstanbul'da"` -> yazmada `"ahmet ahmetin"`, `"istanbul istanbulda"`; aramada `"ahmet"`, `"istanbul"`).
5. **Joker Karakter (Wildcard):** Kelime onek aramalarinda `*` sembolu ile eslestirme (orn: `"kulak*"`).

---

## 3. Pratik Kod Ornegi

```perl
# Turkce dil destegi ile baslatma
my $adb = AmberDB->new(
    cfg  => { language => "tr" },
    path => { dbase_dir => "./dbstore" }
);

# Veritabanina eklenen kayit: "Murad'ın Âlâ Kitap Kafe"
$adb->insert_id("shops", 0, "Murad'ın Âlâ Kitap Kafe", "İstanbul");

# 1. Duz ASCII ve sapkasiz arama:
my @sonuc1 = $adb->search_table("shops", "istanbul ala");
# Basariyla eslesir!

# 2. Kelime sonu fonetik sertlesme + kesme isareti eslesmesi:
my @sonuc2 = $adb->search_table("shops", "murat");
# "Murad'ın" kaydiyla basariyla eslesir!
```

---

## 4. Iliskili Maddeler ve Bakiniz

- [Metot: search_table](TR-Method-search_table)
- [Metot: locale_to_ascii](TR-Method-locale_to_ascii)
- [Bayrak: language](TR-Flag-language)
- [Dosya: .src (Arama Indeksi)](TR-File-src)
