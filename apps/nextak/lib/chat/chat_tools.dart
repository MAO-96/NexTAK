import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// 聊天頁用到的手機功能；沒有提供的項目不顯示對應按鈕。
class ChatTools {
  const ChatTools({this.photos, this.recorder, this.player, this.onShowOnMap});

  final ChatPhotos? photos;
  final VoiceRecorder? recorder;
  final VoicePlayer? player;

  /// 在地圖上顯示位置（新標記的提示）。
  final void Function(double lat, double lon)? onShowOnMap;
}

/// 聊天照片的來源。
abstract class ChatPhotos {
  bool get canTakePhoto;

  /// 拍照或從相簿選一張；取消為 null。
  Future<Uint8List?> pick({required bool camera});
}

class DeviceChatPhotos implements ChatPhotos {
  DeviceChatPhotos();

  final _picker = ImagePicker();

  @override
  bool get canTakePhoto => _picker.supportsImageSource(ImageSource.camera);

  @override
  Future<Uint8List?> pick({required bool camera}) async {
    final f = await _picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      // 手機畫面看得清楚即可：省流量，也低於伺服器的大小上限。
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 70,
      requestFullMetadata: false,
    );
    return f?.readAsBytes();
  }
}

/// 錄音。測試時可替換。
abstract class VoiceRecorder {
  /// 語音訊息的最長時間。
  static const maxLength = Duration(seconds: 60);

  /// 沒有麥克風權限時回傳 false。
  Future<bool> start();

  /// 停止並取得錄音內容；沒有錄到時為 null。
  Future<Uint8List?> stop();

  Future<void> cancel();
}

class DeviceVoiceRecorder implements VoiceRecorder {
  AudioRecorder? _recorder;

  @override
  Future<bool> start() async {
    final r = _recorder ??= AudioRecorder();
    if (!await r.hasPermission()) return false;
    final dir = await getTemporaryDirectory();
    await r.start(
      // 人聲用的低位元率：60 秒約 240 KB。
      const RecordConfig(bitRate: 32000, sampleRate: 16000, numChannels: 1),
      path: '${dir.path}/voice.m4a',
    );
    return true;
  }

  @override
  Future<Uint8List?> stop() async {
    final path = await _recorder?.stop();
    if (path == null) return null;
    final f = File(path);
    try {
      return await f.readAsBytes();
    } on FileSystemException {
      return null;
    } finally {
      unawaited(f.delete().then((_) {}, onError: (_) {}));
    }
  }

  @override
  Future<void> cancel() async => _recorder?.cancel();
}

/// 播放語音訊息；同一時間只播一則。
abstract class VoicePlayer implements Listenable {
  /// 正在播放的附件代碼。
  String? get playing;

  /// 播放；正在播放同一則時停止。
  Future<void> toggle(String id, File file);
}

class DeviceVoicePlayer extends ChangeNotifier implements VoicePlayer {
  AudioPlayer? _player;
  String? _playing;

  @override
  String? get playing => _playing;

  void _set(String? id) {
    _playing = id;
    notifyListeners();
  }

  @override
  Future<void> toggle(String id, File file) async {
    final p = _player ??= AudioPlayer()
      ..onPlayerComplete.listen((_) => _set(null));
    final same = _playing == id;
    await p.stop();
    _set(null);
    if (same) return;
    _set(id);
    try {
      await p.play(DeviceFileSource(file.path));
    } on Exception {
      _set(null);
      rethrow;
    }
  }
}
