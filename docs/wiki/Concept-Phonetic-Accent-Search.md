# Concept: Phonetic Accent Search and Linguistic Normalization

[Turkce Dokumantasyon](TR-Concept-Phonetic-Accent-Search) | [English Documentation](Concept-Phonetic-Accent-Search)

> **Category:** Core Concepts & Architecture  
> **Subsystem:** Search & Localization Engine (`AmberDB::Locale`, `AmberDB::Index`)  
> **Entry Type:** Architectural Concept

---

## 1. Definition and Overview

**Phonetic Accent Search and Linguistic Normalization** is AmberDB's integrated full-text keyword indexing and querying subsystem (`.src` files).

Unlike standard search engines that require heavy external search daemons (like Elasticsearch or Solr), AmberDB embeds full-text search directly into the database engine, augmented with deep linguistic intelligence across 8 supported languages beyond `gb` and `en` (`tr`, `de`, `fr`, `es`, `ja`, `ru`, `ar`, `az`).

```text
AmberDB Token Normalization Pipeline
Raw Input: "Müller's Café & Bücher"        (or TR: "Murad'ın Âlâ Kitabı & Dağcı")
                      
1. Apostrophe Suffix Splitting     > "Muller Mullers Cafe Bucher" / "Murad Muradin Âlâ Kitabı Dağcı"
                      
2. Accent & Umlaut Unfolding       > "mueller muellers cafe buecher" / "murad muradin ala kitabi dagci"
                      
3. Final Devoicing (b/d/g->p/t/k$) > "mueller muellers cafe buecher" / "murat muradin ala kitabi dagci"
                      
4. Inverted Token Indexing (.src)  > Instant multi-variant matching
```

---

## 2. Core Linguistic Capabilities

1. **Circumflex & Accent Unfolding:** Automatically normalizes diacritical characters (e.g. `é/è/ê` -> `e`, `ñ` -> `n`, `â/î/û` -> `a/i/u`, German `ä/ö/ü/ß` -> `ae/oe/ue/ss`). Searching `"cafe"` matches `"Café"`, `"espana"` matches `"España"`, and `"muenchen"` matches `"München"`.
2. **Final Devoicing (Word-Final Consonants):** Normalizes voiced consonants at the end of a token (`b$/d$/g$` -> `p/t/k`, plus `v$` -> `f` in German) in supported locales. For example, in Turkish `"Murad"` (or `"Murad'ın"` after suffix stripping) matches `"murat"` and `"Kitab"` matches `"kitap"`; in German `"Hund"` matches `"hunt"` and `"Tag"` matches `"tak"`; in Spanish `"ciudad"` matches `"ciudat"`. Word-initial or medial consonants are left intact (e.g. `"Dağcı"` remains `"dagci"`).
3. **Language-Specific Case Folding:** Correctly handles challenging locale boundaries, such as Turkish dotless/dotted `ı/I` and `i/İ`, and German `ß` -> `SS`, preventing standard ASCII lowercase corruption.
4. **Apostrophe Suffix Splitting:** Automatically separates trailing suffixes after an apostrophe when the stem is 2+ characters (e.g. `"John's"` -> `"john"`, `"Müller's"` -> `"mueller"`, `"İstanbul'da"` -> `"istanbul"`).
5. **Prefix Wildcard Matching:** Supports wildcard searches (e.g. `"comput*"` matching `"computer"`, `"computing"`).

---

## 3. Practical Code Example

```perl
# Example 1: German locale with umlaut & eszett normalization
my $adb_de = AmberDB->new(
    cfg  => { language => "de" },
    path => { dbase_dir => "./dbstore" }
);

$adb_de->insert_id("shops", 0, "Café Müller & Bücher", "Große Straße, München");
my @de_hits = $adb_de->search_table("shops", "mueller buecher muenchen");
# Matches successfully!

# Example 2: Turkish locale with apostrophe stripping, accent unfolding & final devoicing
my $adb_tr = AmberDB->new(
    cfg  => { language => "tr" },
    path => { dbase_dir => "./dbstore" }
);

$adb_tr->insert_id("shops", 0, "Murad'ın Âlâ Kitap Kafe", "İstanbul");
my @tr_hits = $adb_tr->search_table("shops", "murat ala istanbul");
# Matches successfully!
```


## 4. See Also

- [Method: search_table](Method-search_table)
- [Method: locale_to_ascii](Method-locale_to_ascii)
- [Flag: language](Flag-language)
- [File: .src (Search Index)](File-src)
