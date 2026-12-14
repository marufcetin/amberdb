# Method: locale_format_currency()

[Turkce Dokumantasyon](TR-Method-locale_format_currency) | [English Documentation](Method-locale_format_currency)

> **Category:** Locale & Multilingual Methods  
> **Submodule:** `AmberDB::Locale`  
> **Entry Type:** Currency Formatting

---

## 1. Definition and Overview

`locale_format_currency()` formats monetary amounts using locale-appropriate thousands separators, decimal delimiters, and ISO currency symbols.

---

## 2. Syntax and Signature

```perl
my $formatted = $adb->format_currency($amount, [$currency_code]);
```

---

## 3. Practical Code Example

```perl
# English (US)
my $adb_en = AmberDB->new(cfg => { language => "en" });
my $usd = $adb_en->format_currency(1499.90, "USD");
# Returns: "$1,499.90"

# German (EUR)
my $adb_de = AmberDB->new(cfg => { language => "de" });
my $eur_de = $adb_de->format_currency(1499.90, "EUR");
# Returns: "1.499,90 €"

# French (EUR)
my $adb_fr = AmberDB->new(cfg => { language => "fr" });
my $eur_fr = $adb_fr->format_currency(1499.90, "EUR");
# Returns: "1 499,90 €"

# Turkish (TRY)
my $adb_tr = AmberDB->new(cfg => { language => "tr" });
my $try_tr = $adb_tr->format_currency(1499.90, "TRY");
# Returns: "1.499,90 ₺"
```

---

## 4. See Also

- [Method: locale_num2text](Method-locale_num2text)
- [Method: locale_format_date](Method-locale_format_date)
