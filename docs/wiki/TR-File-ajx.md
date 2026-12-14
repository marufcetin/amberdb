# Dosya Uzantisi: .ajx (Birlesik Ajax Arama Onerisi Indeksi)

[Turkce Dokumantasyon](TR-File-ajx) | [English Documentation](File-ajx)

> **Kategori:** Dosya Formatlari ve Depolama  
> **Konum:** `dbstore/table/${table_name}.ajx`  
> **Format:** Prefix Ad Alanli Frekans Hash Tablosu (`DB_File`)  
> **Turetilmis Indeks:** Evet (`set_index` veya `reindex_suggest` ile yeniden uretilir)

---

## 1. Tanim ve Amac

`.ajx` (Ajax Query Suggestion Index), hem **kelime on ek tamamlama** (`w:*` anahtarlari) hem de **ardisik kelime gecis frekansi** (`n:*` anahtarlari) verilerini tek bir Berkeley DB (`DB_File`) hash dosyasinda birlestiren turetilmis ikincil indeks dosyasidir.

Iki mantiksal ad alaninin tek fiziksel `.ajx` dosyasinda toplanmasi; tablo basina acik dosya tanimlayici (FD), kilit (`flock`) ve RAM-disk yansitma yukunu yariya indirir, ayrica yeniden indeksleme sirasinda tek `rename` islemiyle tam atomiklik saglar.

---

## 2. Anahtar Ad Alanlari ve Depolama Yapisi

### A. `w:<onek>` (Kelime On Ek Kayitlari)
- 2 ila 12 karakter arasi kelime oneklerini (hem yerel Unicode hem 7-bit ASCII-folded) veritabanindaki en sik gecen **ilk 10 kelimeye** esler.

```text
Anahtar: "w:crim"
Deger:   [ "crime" (skor: 55), "criminal" (skor: 24), "crimson" (skor: 12) ]
```

### B. `n:<token>` (Ardisik Kelime Gecis Kayitlari)
- Ardisik token'lar arasi 2-gram gecis sikliklarini (token basina **300** adede kadar ardil kelime) ve `suggest_join` ile uretilen capraz blok cumlelerini saklar.

```text
Anahtar: "n:george"
Deger:   [ "orwell" (skor: 95), "eliot" (skor: 30), "bernard" (skor: 18) ]
```

- `insert_id`, `insert_list` ve guncelleme islemlerinde `suggest_add` uzerinden otomatik guncellenir.

---

## 3. Iliskili Maddeler ve Bakiniz

- [Kavram: Ajax Arama Onerisi ve Otomatik Tamamlama](TR-Concept-Query-Suggestion-Ajax)
- [Metot: suggest_table](TR-Method-suggest_table)
- [Dosya: .src (Tam Metin Arama Indeksi)](TR-File-src)
- [Dosya: .slg (URL Slug Haritasi)](TR-File-slg)
- [Metot: set_index](TR-Method-set_index)
