# Method: locale_sort()

[Turkce Dokumantasyon](TR-Method-locale_sort) | [English Documentation](Method-locale_sort)

> **Category:** Locale & Multilingual Methods  
> **Submodule:** `AmberDB::Locale`  
> **Entry Type:** Unicode Collation Sorting

---

## 1. Definition and Overview

`locale_sort()` sorts an array of strings according to the active language's Unicode Collation Algorithm (UCA) collation rules.

---

## 2. Syntax and Signature

```perl
my @sorted_strings = $adb->sort(\@unsorted_strings);
```

---

## 3. Practical Code Example

```perl
# German (umlauts sorted per DIN/UCA rules)
my $adb_de = AmberDB->new(cfg => { language => "de" });
my @sorted_de = $adb_de->sort(["Österreich", "Apfel", "Über", "Bär", "Zebra"]);
# Returns: ("Apfel", "Bär", "Österreich", "Über", "Zebra")

# Spanish (ñ sorted after n)
my $adb_es = AmberDB->new(cfg => { language => "es" });
my @sorted_es = $adb_es->sort(["niño", "nube", "ñandú", "árbol", "casa"]);
# Returns: ("árbol", "casa", "niño", "nube", "ñandú")

# Turkish
my $adb_tr = AmberDB->new(cfg => { language => "tr" });
my @sorted_tr = $adb_tr->sort(["çilek", "armut", "şeftali", "muz", "ıspanak", "incir"]);
# Returns: ("armut", "çilek", "ıspanak", "incir", "muz", "şeftali")
```

---

## 4. See Also

- [Method: array_sort](Method-array_sort)
- [Flag: language](Flag-language)
