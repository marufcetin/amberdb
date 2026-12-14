# Method: locale_format_date()

[Turkce Dokumantasyon](TR-Method-locale_format_date) | [English Documentation](Method-locale_format_date)

> **Category:** Locale & Multilingual Methods  
> **Submodule:** `AmberDB::Locale`  
> **Entry Type:** Date & Time Formatting

---

## 1. Definition and Overview

`locale_format_date()` formats timestamps and ISO date strings according to localized language conventions (month and weekday names, date ordering).

---

## 2. Syntax and Signature

```perl
my $formatted = $adb->format_date($timestamp_or_date, [$format_preset]);
```

---

## 3. Practical Code Example

```perl
# English
my $adb_en = AmberDB->new(cfg => { language => "en" });
my $date_en = $adb_en->format_date(time(), "full");
# Returns e.g.: "Tuesday, September 1, 2026"

# German
my $adb_de = AmberDB->new(cfg => { language => "de" });
my $date_de = $adb_de->format_date(time(), "full");
# Returns e.g.: "Dienstag, 1. September 2026"

# Spanish
my $adb_es = AmberDB->new(cfg => { language => "es" });
my $date_es = $adb_es->format_date(time(), "full");
# Returns e.g.: "Martes, 1 Septiembre 2026"

# Turkish
my $adb_tr = AmberDB->new(cfg => { language => "tr" });
my $date_tr = $adb_tr->format_date(time(), "full");
# Returns e.g.: "1 Eylül 2026 Salı"
```

---

## 4. See Also

- [Method: locale_format_currency](Method-locale_format_currency)
- [Flag: language](Flag-language)
