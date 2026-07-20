import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:volume_controller/volume_controller.dart';

late List<CameraDescription> cameras;

Future<void> main() async {
  // Uygulama başlamadan önce kamerayıhazır hale getiriyorum.
  WidgetsFlutterBinding.ensureInitialized();
  cameras = await availableCameras();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const CameraPage(),
    );
  }
}

class CameraPage extends StatefulWidget {
  const CameraPage({super.key});

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> {
  // Kamera, metin okuma ve sesli komut servislerini burada tanımladım
  CameraController? controller;
  final FlutterTts flutterTts = FlutterTts();//tts
  final stt.SpeechToText speech = stt.SpeechToText();//stt

  // Uygulamanın anlık durumunu takip etmek için bayraklar 
  bool isCameraReady = false;
  bool isListening = false;
  bool commandProcessing = false;
  bool isFlashOn = false;
  bool isReadingUserText = false;

  double ttsVolume = 0.4;
  String spokenWords = "";
  String recognizedText = "";

  double currentVolume = 0.0;
  bool showVolumeIcon = false;
  IconData volumeIcon = Icons.volume_up;

  @override
  void initState() {
    super.initState();

    // Cihazın kendi ses seviyesini takip edip TTS'i ona göre ayarlıyorum.
    VolumeController.instance.showSystemUI = true;

    VolumeController.instance.getVolume().then((v) {
      if (!mounted) return;
      setState(() {
        currentVolume = v;
        ttsVolume = v.clamp(0.2, 1.0);
      });
    });

    VolumeController.instance.addListener((volume) {
      if (!mounted) return;
      setState(() {
        currentVolume = volume;
        ttsVolume = volume.clamp(0.2, 1.0);
      });
    });

    initTts();
    startCamera();
  }

  // TTS motorunu Türkçe diline ve kendi istediğim hıza göre yapılandırdım.
  Future<void> initTts() async {
    await flutterTts.setLanguage("tr-TR");
    await flutterTts.setSpeechRate(0.45);
    await flutterTts.setVolume(ttsVolume);
    await flutterTts.setPitch(1.0);
    await flutterTts.awaitSpeakCompletion(false);

    // Okuma işlemi bitince sistemin otomatik olarak komut dinlemeye geçmesini sağladım.
    flutterTts.setCompletionHandler(() async {
      if (!mounted) return;
      setState(() {
        commandProcessing = false;
        isReadingUserText = false;
      });
      await startListening();
    });

    flutterTts.setErrorHandler((msg) async {
      if (!mounted) return;
      setState(() {
        commandProcessing = false;
        isReadingUserText = false;
      });
      await startListening();
    });
  }

  // Sistem geri bildirimlerini seslendiren basit metodum.
  Future<void> speakSystem(String text) async {
    setState(() {
      commandProcessing = true;
      isReadingUserText = false;
    });

    await speech.stop();
    setState(() => isListening = false);
    await flutterTts.stop();

    final phoneVolume = await VolumeController.instance.getVolume();
    ttsVolume = phoneVolume.clamp(0.2, 1.0);

    await flutterTts.setVolume(ttsVolume);
    await flutterTts.speak(text.trim().isEmpty ? "İşlem tamamlandı" : text);
  }

  // OCR ile yakaladığım metni seslendirdiğim yer.
  Future<void> speakUserText(String text) async {
    setState(() {
      commandProcessing = true;
      isReadingUserText = true;
    });

    await speech.stop();
    setState(() => isListening = false);
    await flutterTts.stop();

    final phoneVolume = await VolumeController.instance.getVolume();
    ttsVolume = phoneVolume.clamp(0.2, 1.0);

    await flutterTts.setVolume(ttsVolume);
    await flutterTts.speak(text.trim().isEmpty ? "Metin bulunamadı" : text);

    await Future.delayed(const Duration(milliseconds: 800));

    // Metin okunurken araya girip "dur" denilebilmesi için dinlemeyi açıyorum.
    if (mounted && isReadingUserText) {
      await _startInterruptListening();
    }
  }

  // Tüm ses işlemlerini acil olarak durdurmak için.
  Future<void> stopSpeaking() async {
    await flutterTts.stop();
    await speech.stop();
    setState(() {
      commandProcessing = false;
      isReadingUserText = false;
      isListening = false;
    });
  }

  // Okuma esnasında kullanıcıyı dinleyen özel kısım.
  Future<void> _startInterruptListening() async {
    if (!mounted || !isReadingUserText) return;

    final available = await speech.initialize(
      onStatus: (status) async {
        if ((status == "notListening" || status == "done") &&
            isReadingUserText &&
            mounted) {
          setState(() => isListening = false);
          await Future.delayed(const Duration(milliseconds: 400));
          if (mounted && isReadingUserText) await _startInterruptListening();
        }
      },
    );

    if (!available || !mounted || !isReadingUserText) return;

    setState(() => isListening = true);

    await speech.listen(
      localeId: "tr_TR",
      partialResults: true,
      onResult: (result) async {
        final cmd = result.recognizedWords.toLowerCase().trim();

        // Okumayı durdurmak için kullandığım anahtar kelimeler.
        if (cmd.contains("dur") ||
            cmd.contains("duru") ||
            cmd.contains("tur") ||
            cmd.contains("sus") ||
            cmd.contains("suss")) {
          await stopSpeaking();
          await Future.delayed(const Duration(milliseconds: 300));
          if (mounted) await startListening();
        }
      },
    );
  }

  // Sürekli aktif olan, komutları bekleyen ana dinleme döngüsü.
  Future<void> startListening() async {
    if (isListening || commandProcessing) return;

    final available = await speech.initialize(
      onStatus: (status) async {
        if (status == "notListening" || status == "done") {
          setState(() => isListening = false);
          // Dinleme kesilirse otomatik olarak tekrar başlatıyorum.
          await Future.delayed(const Duration(milliseconds: 700));
          if (mounted && !isListening && !commandProcessing) await startListening();
        }
      },
    );

    if (!available || !mounted) return;

    setState(() => isListening = true);

    await speech.listen(
      localeId: "tr_TR",
      onResult: (result) async {
        if (result.finalResult && !commandProcessing) {
          await runVoiceCommand(result.recognizedWords);
        }
      },
    );
  }

  Future<void> stopListening() async {
    if (isListening) await speech.stop();
    if (!mounted) return;
    setState(() => isListening = false);
  }

  // Gelen sesli komutları çözümlediğim beyin kısmı.
  Future<void> runVoiceCommand(String command) async {
    commandProcessing = true;
    command = command.toLowerCase().trim();
    setState(() => spokenWords = command);

    // Türkçe karakter karmaşasını engellemek için basit bir normalizasyon yaptım.
    String cleanCommand = command
        .replaceAll("ı", "i")
        .replaceAll("İ", "i")
        .replaceAll("ğ", "g")
        .replaceAll("ü", "u")
        .replaceAll("ş", "s")
        .replaceAll("ö", "o")
        .replaceAll("ç", "c");

    // Komutların eşleşme mantığı.
    if (command.contains("flaş aç") || command.contains("ışık aç")) {
      await stopListening();
      await turnFlashOn();
      return;
    }

    if (command.contains("flaş kapat") || command.contains("ışık kapat")) {
      await stopListening();
      await turnFlashOff();
      return;
    }

    if (command.contains("foto") || command.contains("çek")  || command.contains(" resim çek")  || command.contains(" fotoğraf çek")) {
      await stopListening();
      await speakSystem("Fotoğraf çekiliyor");
      await Future.delayed(const Duration(milliseconds: 900));
      await takePhoto();
      return;
    }

    if (command.contains("oku") || command.contains("tekrar")) {
      await stopListening();
      if (recognizedText.isEmpty) {
        await speakSystem("Henüz okunacak metin yok. Önce fotoğraf çekin.");
      } else {
        await speakSystem("Okuma başlıyor. Durdurmak için ekrana dokunabilirsiniz.");
        await Future.delayed(const Duration(milliseconds: 700));
        await speakUserText(recognizedText);
      }
      return;
    }

    if (cleanCommand.contains("ses arttır") ||
        cleanCommand.contains("sesi art") ||
        cleanCommand.contains("ses yukselt") ||
        cleanCommand.contains("sesi yukselt")) {
      await stopListening();
      await increasePhoneVolume();
      return;
    }

    if (cleanCommand.contains("ses azalt") ||
        cleanCommand.contains("sesi azalt") ||
        cleanCommand.contains("ses kis") ||
        cleanCommand.contains("sesi kis")) {
      await stopListening();
      await decreasePhoneVolume();
      return;
    }

    if (command.contains("dur") || command.contains("sus")) {
      await stopSpeaking();
      await startListening();
      return;
    }

    if (command.contains("saat kaç")) {
      final h = DateTime.now().hour;
      final m = DateTime.now().minute;
      await speakSystem("Saat $h $m geçiyor");
      return;
    }

    if (command.contains("yardım")) {
      await speakSystem(
        "Komutlar: foto çek, oku, tekrar oku, ses artır, ses azalt, flaş aç, flaş kapat, saat kaç. Okuma sırasında durdurmak için ekrana dokunabilirsiniz.",
      );
      return;
    }

    commandProcessing = false;
    await startListening();
  }

  // Ses artırma ve azaltma için VolumeController entegrasyonu.
  Future<void> increasePhoneVolume() async {
    try {
      double current = await VolumeController.instance.getVolume();

      if (current >= 0.99) {
        setState(() {
          currentVolume = 1.0;
          volumeIcon = Icons.volume_up;
          showVolumeIcon = true;
        });

        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) setState(() => showVolumeIcon = false);
        });

        await speakSystem("Ses seviyesi zaten en yüksek düzeyde");
        return;
      }

      double newVolume = current + 0.1;
      if (newVolume > 1.0) newVolume = 1.0;

      VolumeController.instance.showSystemUI = true;
      await VolumeController.instance.setVolume(newVolume);

      await Future.delayed(const Duration(milliseconds: 400));

      setState(() {
        currentVolume = newVolume;
        ttsVolume = newVolume.clamp(0.2, 1.0);
        volumeIcon = Icons.volume_up;
        showVolumeIcon = true;
      });

      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) setState(() => showVolumeIcon = false);
      });

      await speakSystem("Ses artırıldı");
    } catch (e) {
      commandProcessing = false;
      await speakSystem("Ses artırılamadı");
    }
  }

  Future<void> decreasePhoneVolume() async {
    double current = await VolumeController.instance.getVolume();

    if (current <= 0.01) {
      setState(() {
        currentVolume = 0.0;
        volumeIcon = Icons.volume_down;
        showVolumeIcon = true;
      });

      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) setState(() => showVolumeIcon = false);
      });

      await speakSystem("Ses seviyesi zaten en düşük düzeyde");
      return;
    }

    double newVolume = (current - 0.1).clamp(0.0, 1.0);

    VolumeController.instance.showSystemUI = true;
    await VolumeController.instance.setVolume(newVolume);

    await Future.delayed(const Duration(milliseconds: 300));

    setState(() {
      currentVolume = newVolume;
      ttsVolume = newVolume.clamp(0.2, 1.0);
      volumeIcon = Icons.volume_down;
      showVolumeIcon = true;
    });

    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => showVolumeIcon = false);
    });

    await speakSystem("Ses azaltıldı");
  }

  // Flaş kontrolü için kamera özelliklerini kullanıyorum.
  Future<void> turnFlashOn({bool speak = true}) async {
    if (controller == null || !controller!.value.isInitialized) return;
    try {
      await controller!.setFlashMode(FlashMode.torch);
      if (!mounted) return;
      setState(() => isFlashOn = true);
      if (speak) await speakSystem("Flaş açıldı");
    } catch (e) {
      if (speak) await speakSystem("Flaş açılamadı");
    }
  }

  Future<void> turnFlashOff({bool speak = true}) async {
    if (controller == null || !controller!.value.isInitialized) return;
    try {
      await controller!.setFlashMode(FlashMode.off);
      if (!mounted) return;
      setState(() => isFlashOn = false);
      if (speak) await speakSystem("Flaş kapatıldı");
    } catch (e) {
      if (speak) await speakSystem("Flaş kapatılamadı");
    }
  }

  Future<void> startCamera() async {
    try {
      controller = CameraController(
        cameras[0],
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller!.initialize();
      if (!mounted) return;
      setState(() {
        isCameraReady = true;
        commandProcessing = true;
      });
      await speakSystem(
        "Metin okuma asistanı açıldı. Komutlar: foto çek, oku, ses artır, ses azalt, flaş aç, flaş kapat, saat kaç ve yardım. Okuma sırasında durdurmak için ekrana dokunabilirsiniz.",
      );
    } catch (e) {
      debugPrint("Kamera başlatma hatası: $e");
    }
  }

  Future<void> takePhoto() async {
    try {
      final image = await controller!.takePicture();
      await readTextFromImage(image.path, false);
    } catch (e) {
      await speakSystem("Fotoğraf çekilemedi");
    }
  }

  // Google ML Kit'i kullanarak görüntüyü işleyip metne çevirdiğim kısım.
  Future<void> readTextFromImage(String path, bool retryWithFlash) async {
    final inputImage = InputImage.fromFilePath(path);
    final textRecognizer = TextRecognizer();
    final result = await textRecognizer.processImage(inputImage);
    await textRecognizer.close();

    // Metin bulamazsam otomatik olarak flaşı açıp ikinci bir şans veriyorum.
    if (result.text.trim().isEmpty) {
      if (!isFlashOn && !retryWithFlash) {
        await speakSystem("Metin bulunamadı. Flaş açılıp tekrar deneniyor.");
        await turnFlashOn(speak: false);
        await Future.delayed(const Duration(milliseconds: 700));
        final newImage = await controller!.takePicture();
        await readTextFromImage(newImage.path, true);
        return;
      }
      await speakSystem("Metin bulunamadı");
    } else {
      setState(() => recognizedText = result.text);
      await speakSystem("Okuma başlıyor. Durdurmak için ekrana dokunabilirsiniz.");
      await Future.delayed(const Duration(milliseconds: 700));
      await speakUserText(recognizedText);
    }
  }

  @override
  void dispose() {
    // Hafıza yönetimi için dinleyicileri kapatıyorum.
    VolumeController.instance.removeListener();
    controller?.dispose();
    flutterTts.stop();
    speech.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // UI üzerindeki durum mesajlarını burada güncelliyorum.
    String statusText = isReadingUserText
        ? "📖 Okunuyor"
        : (commandProcessing
            ? "🔊 Konuşuyor"
            : (isListening ? "🎙 Dinleniyor" : "⏸ Bekliyor"));

    return Scaffold(
      backgroundColor: Colors.black,
      body: isCameraReady
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              // Ekrana dokunulduğunda o anki işlemi kesip tekrar komut alacak hale getiriyorum.
              onTap: () async {
                if (isReadingUserText || commandProcessing) {
                  await stopSpeaking();
                  await startListening();
                }
              },
              child: Stack(
                children: [
                  Center(
                    child: AspectRatio(
                      aspectRatio: 3 / 4,
                      child: CameraPreview(controller!),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 40,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.65),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            statusText,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(isFlashOn ? "🔦 Flaş açık" : "🔦 Flaş kapalı"),
                          Text("Son komut: $spokenWords"),
                        ],
                      ),
                    ),
                  ),
                  if (showVolumeIcon)
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(25),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.8),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Icon(volumeIcon, color: Colors.white, size: 80),
                      ),
                    ),
                  if (recognizedText.isNotEmpty)
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 24,
                      child: Container(
                        constraints: const BoxConstraints(maxHeight: 180),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.75),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: SingleChildScrollView(
                          child: Text(
                            recognizedText,
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}