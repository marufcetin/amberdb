# Method: locale_uc()

[Turkce Dokumantasyon](TR-Method-locale_uc) | [English Documentation](Method-locale_uc)

> **Category:** Locale & Multilingual Methods  
> **Submodule:** `AmberDB::Locale`  
> **Entry Type:** Linguistic Uppercase Conversion

---

## 1. Definition and Overview

`locale_uc()` converts strings to uppercase adhering strictly to the active language's orthographic rules (e.g. converting Turkish `i` -> `İ` and `ı` -> `I`, German `ß` -> `SS`).

---

## 2. Syntax and Signature

```perl
my $upper = $adb->uc($text);
# or via AmberDB::Locale instance:
my $upper = $locale->uc($text);
```

---

## 3. Practical Code Example

```perl
# German (ß -> SS)
my $adb_de = AmberDB->new(cfg => { language => "de" });
my $res_de = $adb_de->uc("straße münchen");
# Returns: "STRASSE MÜNCHEN"

# Spanish
my $adb_es = AmberDB->new(cfg => { language => "es" });
my $res_es = $adb_es->uc("españa año niño");
# Returns: "ESPAÑA AÑO NIÑO"

# Turkish (special dotted/dotless I handling)
my $adb_tr = AmberDB->new(cfg => { language => "tr" });
my $res_tr = $adb_tr->uc("istanbul ve ığdır");
# Returns: "İSTANBUL VE IĞDIR"
```

---

## 4. See Also

- [Method: locale_lc](Method-locale_lc)
- [Method: locale_to_ascii](Method-locale_to_ascii)
- [Flag: language](Flag-language)
