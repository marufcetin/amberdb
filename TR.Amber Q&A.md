# Konferans Soruları

## AmberDB Soruları

### 1. Neden AmberDB kullanalım
- Perl gömülü olduğu için kullanımı diğer veritabanlarından daha kolay. Ek bir wrapper, driver yada sql komutları gibi şeyler gerekmez. 
- Başka bir veritabanı motoru, ORM, veya CPAN modülü bağımlılığı sıfır.
- AmberDB özellikle Web, API ve CLI kullanımı için diğer veritabanı motorlarında "hepsi bir arada" bulunmayan bir dizi özellik sunar: Slug, AJAX suggestion, facet filtreleri vs. 
- AmberDB hızlıdır. 600K kayıtlı testlerde dar aramalarda 1 ms'nin altında sonuç verdi; 400K gibi büyük offset değerlerinde bile B-tree darboğazına girmeden hızını korudu.
- AmberDB ayrıca Ram katmanı da kullanabilir. Ram ve fiziksel disk arasındaki senkronizasyonu otomatik yapar.
- Full Text Search deneyimi diğer motorlardan daha güçlüdür. Çeşitli dillerdeki aksanları ve apostrof (') eklerini otomatik tanır.
- Veri koruması çok katmanlıdır: Strict-2PL-Locking ile ACID transaction sağlar ve dosyaları dağıtık tutarak hasar riskini azaltır. Tüm yazma işlemlerini günlük journal dosyalarına eklediği için tamamlanmış hiçbir kayıt kaybolmaz. Ayrıca `keep_deleted` aktif edilen tablolarda silinen kayıtlar `.del` dosyalarında korunur ve tek komutla geri alınabilir.


### 2. AmberDB güvenilir mi? Daha önce kullanıldı mı?
2005'ten beri geliştiriyor ve kullanıyorum. Haber portalı, e-ticaret (B2B ve B2C), tedarik zinciri yazılımı ve muhasebe programı gibi projelerde aktif olarak kullanıldı.


### 3. AmberDB neden daemon yok
AmberDB Perl gömülü bir veritabanıdır. "use AmberDB; my $adb = AmberDB->new();" dediğiniz anda artık $adb programınızın bir parçası haline gelir. Ayrıca AmberDB'nin "amberdb" komut satırı da mevcut. Tüm işlemler komut satırı üzerinden de yapılabilir. "amberdb read table_name 154". Bu "table_name" deki "154" kaydı getirir.


### 4. AmberDB "NoSQL" mi yoksa ilişkisel mi?
AmberDB NoSQL'dir ama ilişkisel olmadığı anlamına gelmez. Şemalarda tabloları tanımlarken SQL'de olduğu gibi kolonları dış tablolara bağlayabilirsiniz. Bu durumda AmberDB motoru dış tabloları sanki iç blokmuş gibi otomatik birleştirir.


### 5. Ağ sunucusu olarak kullanılabilir mi?
Şu anda ağ bağlantıları desteklenmiyor.


### 6. Neden Berkeley DB (DB_File) tercih edildi?
DB_File eskiden beri Perl standart paketi içinde bilinen standart ve güçlü bir modüldür. Yaptığımız benchmarklarda "random point read" sorgularında AmberDB'deki alt düzey "table_readid" fonksiyonu SQLite'nin "random point read"ından 8-10 kat daha hızlı sonuç vermiştir. Bu da DB_File'ın native gücünü gösterir.


### 7. Hangi Berkeley? Oracle mı libc mi
AmberDB Perl standart paketi içinde yer alan "Berkeley DB 1.x (libc)" versiyonunu kullanır. 


### 8. Şema tanımlamak zorunlu mu, yoksa şemasız da çalışıyor mu?
Şema tanımlamak zorunlu değil. Doğrudan CRUD işlemlerini şemasız kullanabilirsiniz. Şemayı sonradan da oluşturabilirsiniz. Ancak sonradan şema oluşturursanız başlangıçtaki blok düzeni ile uyumlu olduğuna emin olmalısınız. Aksi takdirde blok kayması olur. 

### 9. Şemayı sonradan değiştirebilir miyim?
Bu tavsiye edilmez. Şemanın sonuna ekleme yapmak genelde güvenlidir. Ancak blok kaydıracaksanız mevcut veri dosyanızı düşündüğünüz şemaya uyarlayan bir ara script kullanmanız gerekir. Şemada "repeat_blocks" kullanılıyorsa sonuna ekleme yapmak da güvenli değildir.


### 10. Kayıtlar neden Hash yerine Array (dizi) tabanlı tutuluyor?
Array'ın serializasyonu daha hızlıdır ve boyut olarak daha küçüktür. Eğer kayıtları hash dizilerinde tutarsanız her blok için değer ile birlikte anahtarı da saklamak gerekecek. Bu da veritabanınızı gereksiz yere büyütür.


### 11. Ama ben Array yerine Hash olarak kullanmak istiyorum.
AmberDB'de ORM yerine kullanılan inflate/deflate kullanabilirsiniz. Bu kayıtlarınızı şemadaki blok tanımlarına göre hash'e çevirir.


### 12. Otomatik SEO/slug üretimi opsiyonel mi?
Elbette opsiyonel. Eğer şemada bir tablo için slug oluşturmak isterseniz "slug_block   => [ 2,5,4 ]" verdiğiniz sırada bloklar için bir slug oluşturur.


### 13. Eşzamanlı yazma isteklerinde (PSGI/Apache) ne olur?
Strict-2PL-Locking koruması devreye girer. 


### 14. Yazma sırasında elektrik kesilirse veya süreç çökerse ne olur?
Veri bozulmaz. Sonraki ilk işlemde tamamlanmamış journal işlemleri tersine yüklenir.


### 15. Yanlışlıkla silinen bir kaydı geri getirebilir miyim?
Evet, önemli tabloların şemasında "keep_deleted => 1" bayrağını aktif edin. O tabloda silinen hiçbir kayıt yok olmaz, korunur. 


### 16. İndeksler her yazmada mı güncelleniyor
İndexler yazma anında otomatik güncellenir. Fakat istediğiniz zaman set_index() kullanarak indexleri yenileyebilirsiniz.


### 17. Toplu veri (CSV) aktarırken yavaşlama olur mu?
Aktaracağınız miktara ve aktarım yönüne bağlı. Eğer dışarıya aktarıyorsanız sistem bundan etkilenmez ve çok hızlı tamamlanır. Çünkü sadece ana dosyalar csv'ye dönüştürülür, indexler aktarılmaz. Ama eğer içe aktarma yapıyorsanız şemadaki tanımlara göre aktardığınız veri hem ana tablolara hem de indexlere kaydedilir. Bu da bilgisayarınızın gücüne ve aktardığınız miktara bağlıdır. Son içe aktarma benchmarkımız 600K imdb verisi 5 tablo ve indexlerine 120 saniye sürdü (8gb ram, 4 çekirdek, Linux Ubuntu).


### 18. Verileri dışa aktarmak (CSV, JSON, SQL) kolay mı?
Yerleşik olarak CSV aktarımı (export/import) mevcut. Misk frameworku ile birlikte Excel aktarımı (export/import) da destekleniyor. Misk Excel kayıtlarını CSV'ye dönüştürüyor. XML, JSON ve SQL aktarımı şu an mevcut değil.


### 19. cp/tar gibi yedekleme yapmak güvenli mi?
cp/tar kullanılabilir ancak, AmberDB'nin kendi yedekleme ve yedekleri geri yükleme (dump/restore) komutu var. "amberdb" komutunu kullanmanız daha güvenlidir. Bu aynı zamanda migrasyon da yapar. Örneğin Windows'dan Linux'a aktardığınızda oluşabilecek DB_File hatalarını da çözer.


### 20. Neden Storable kullanmadınız da kendi serializasyonunuzu yaptınız.
Evet Storable bizim yaptığımız binary serializasyona göre bir miktar daha hızlı. Ancak bu fark, mikrosaniyeler cinsindendir ve ihmal edilebilir düzeydedir. Diğer yandan Storable, Perl sürümüne bağımlıdır ve daha önceki kullanımlarımızda yedekleme ve sistemler arası migrasyonda uyumsuzluk yapmıştır.

### 23. Neden AmberDB'ye bir DBI sürücüsü (`DBD::AmberDB`) yazmıyorsunuz?

- **Hız avantajını öldürür:** `AmberDB`'nin gücü `DB_File` üzerinden doğrudan `read_id` erişimindedir (random point read'de SQLite'tan 8-10 kat hızlı olmasının sebebi budur). Araya SQL parser, `prepare`/`execute` döngüsü ve DBI soyutlama katmanı koymak, mikrosaniyelik erişimi gereksiz yere yavaşlatır.
- **Veri modeli SQL'e sığmıyor:** `AmberDB` satırları düz SQL sütunları değil; array blokları, tekrarlı/iç içe diziler (`repeat_blocks`), `slug_block`, facet filtreleri, RAM-disk katmanları (`R0-R4`), `keep_deleted` ve aksana duyarlı Full-Text Search gibi standart SQL'de karşılığı olmayan native özellikler içerir.
- **Perl'de SQL zaten var:** SQL ve `DBI` isteyen geliştirici için `DBD::SQLite`, `DBD::Pg` ve `DBD::mysql` zaten mükemmel çalışır (ve Misk içinde `Model` katmanında bunları kullanmak serbesttir). `AmberDB`'nin amacı "bir SQL motoru daha" yazmak değil, SQL yazmadan Perl'ün kendi array/hash yapılarıyla doğrudan çalışabilmektir.
- **İleride ince bir köprü mümkün:** Raporlama veya harici araçlar için ileride salt-okunur bir `DBD::AmberDB` yazılabilir; ancak bu, asıl değeri veren native Perl API'sinin yerini almaz.

