# Görme Engelliler İçin Metin Okuma Asistanı 👁️🎙️

Bu proje, görme engelli bireylerin basılı ve dijital metinlere birine ihtiyaç duymadan erişebilmeleri için geliştirilmiş, tamamen sesli komutlarla yönetilen otonom bir mobil asistan uygulamasıdır. 

Bilecik Şeyh Edebali Üniversitesi Bilgisayar Mühendisliği Bölümü **BM328 Tasarım Çalışması II** dersi kapsamında, Prof. Dr. Cihan Karakuzu danışmanlığında geliştirilmiştir.

## 🚀 Temel Özellikler

* **Tamamen Sesli Kontrol:** Ekrandaki butonlarla etkileşime girmeye gerek kalmadan tüm işlemler sesli komutlarla yönetilir. Görme engelli kullanıcı için fiziksel arayüz zorunluluğu ortadan kaldırılmıştır.
* **Çevrimdışı Metin Tanıma (OCR):** Google ML Kit entegrasyonu ile ortamdaki metinler internet bağlantısı gerektirmeden, cihaz üzerinde anlık olarak dijitalleştirilir.
* **Gecikmesiz Seslendirme (TTS):** Ayrıştırılan metinler, bekleme süresi olmadan eşzamanlı olarak doğal bir insan sesine dönüştürülerek okunur.
* **Akıllı Flaş Algoritması:** Ortam ışığının yetersiz olduğu durumlarda veya OCR başarısız olduğunda sistem bunu algılar, flaşı otomatik açarak fotoğrafı yeniler ve süreci baştan başlatır.
* **Dinamik Ses Kontrolü:** Fiziksel tuşlara bağımlılığı kaldırmak için, uygulama içinden verilen komutlarla cihazın ses seviyesi güvenli sınırlar içerisinde artırılıp azaltılabilir.
* **Asenkron Kesinti Mekanizması:** Uzun metinler okunurken ekrana bir kez dokunularak okuma işlemi anında durdurulabilir ve sistem hemen yeni komut dinlemeye hazır hale geçer.

## 🛠️ Kullanılan Teknolojiler ve Kütüphaneler

* **Mobil Çerçeve:** Flutter (Dart)
* **Kamera Erişimi:** `camera` (^0.11.0+2)
* **Görüntü İşleme / OCR:** `google_mlkit_text_recognition` (^0.11.0)
* **Metin Seslendirme (TTS):** `flutter_tts` (^3.8.5)
* **Sesli Komut (STT):** `speech_to_text` (^7.0.0)
* **Donanım Ses Kontrolü:** `volume_controller` (^3.4.0)

## 🎤 Desteklenen Sesli Komutlar

Uygulama arka planda sürekli dinleme modundadır. Aşağıdaki komutlarla asistanı kesintisiz yönetebilirsiniz:

* **"foto", "fotoğraf", "resim", "çek":** Kamerayı tetikler, ortamdaki metni yakalar ve okumaya başlar.
* **"tekrar oku", "yazıyı oku", "oku":** Kamerayı meşgul etmeden hafızadaki son metni tekrar okur.
* **"flaş aç", "flaş kapat":** Kamera flaşını manuel olarak kontrol eder.
* **"ses artır", "ses azalt":** Cihazın medya ses seviyesini ayarlar.
* **"saat kaç":** O anki sistem saatini seslendirir.
* **"yardım":** Desteklenen tüm komutları kullanıcıya sırayla sayarak interaktif bir kullanım kılavuzu sunar.

## 💻 Kurulum

Projeyi kendi bilgisayarınızda derlemek ve incelemek için aşağıdaki adımları izleyebilirsiniz:

1. Depoyu bilgisayarınıza klonlayın:
   ```bash
   git clone [https://github.com/ummu2134/gorme-engelliler-metin-okuma-asistani.git](https://github.com/ummu2134/gorme-engelliler-metin-okuma-asistani.git)
