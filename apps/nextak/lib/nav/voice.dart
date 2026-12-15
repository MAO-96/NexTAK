import 'package:flutter_tts/flutter_tts.dart';

import 'nav_controller.dart';

/// 系統文字轉語音（Android TextToSpeech、iOS AVSpeechSynthesizer）。語音引擎與語言包由系統提供，
/// 已下載的語言可離線使用。
class SystemVoicePrompter implements VoicePrompter {
  SystemVoicePrompter() : _tts = FlutterTts();

  final FlutterTts _tts;
  String? _language;

  @override
  Future<void> speak(String text, String languageTag) async {
    final lang = switch (languageTag) {
      'zh' || 'zh_Hant' => 'zh-TW',
      _ => 'en-US',
    };
    if (_language != lang) {
      _language = lang;
      await _tts.setLanguage(lang);
    }
    await _tts.speak(text);
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }
}
