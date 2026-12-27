import 'package:speech_to_text/speech_to_text.dart';

class VoiceService {
  final SpeechToText _speech = SpeechToText();
  bool _initialized = false;

  String _localeIdFor(String langCode) {
    switch (langCode) {
      case 'hi':
        return 'hi_IN';
      case 'kn':
        return 'kn_IN';
      default:
        return 'en_IN';
    }
  }

  Future<bool> startListening({
    required String langCode,
    required void Function(String recognizedText) onResult,
    required void Function() onDone,
  }) async {
    try {
      if (!_initialized) {
        _initialized = await _speech.initialize(
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              onDone();
            }
          },
          onError: (_) => onDone(),
        );
      }
      if (!_initialized) return false;

      await _speech.listen(
        localeId: _localeIdFor(langCode),
        listenOptions: SpeechListenOptions(
          cancelOnError: true,
          partialResults: true,
        ),
        onResult: (result) {
          if (result.recognizedWords.isNotEmpty) {
            onResult(result.recognizedWords);
          }
          if (result.finalResult) {
            onDone();
          }
        },
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopListening() async {
    try {
      if (_speech.isListening) {
        await _speech.stop();
      }
    } catch (_) {}
  }

  bool get isListening => _speech.isListening;
}
