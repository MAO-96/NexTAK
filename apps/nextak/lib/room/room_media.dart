import 'dart:io';
import 'dart:typed_data';

import '../chat/chat_extra.dart';
import '../chat/room_chat.dart';
import 'session_api.dart';
import 'venue_api.dart';

/// 附件：在手機上加密後上傳，下載後解密存到私有資料夾。
class EncryptedRoomMedia implements RoomMedia {
  EncryptedRoomMedia({
    required this.ticket,
    required this.api,
    required this.crypto,
    required this.dir,
  });

  final RoomTicket ticket;
  final SessionApi api;
  final SessionCrypto crypto;
  final Directory dir;
  final Map<String, Future<File>> _loading = {};

  /// 伺服器上限 2 MB，扣除加密增加的長度。
  static const maxBytes = 2 * 1024 * 1024 - 64;

  // 副檔名讓系統播放器認得格式；代碼已在 ChatExtra 檢查過只含安全字元。
  File _file(ChatMedia m) => File(
    '${dir.path}/${m.id}.${m.kind == ChatMediaKind.photo ? 'img' : 'm4a'}',
  );

  @override
  Future<ChatMedia> upload(
    ChatMediaKind kind,
    Uint8List data, {
    Duration duration = Duration.zero,
  }) async {
    if (data.length > maxBytes) throw const RoomApiException('TOO_LARGE');
    final (key, sealed) = await crypto.sealBlob(data);
    final m = ChatMedia(
      kind: kind,
      id: await api.upload(ticket, sealed),
      key: key,
      duration: duration,
    );
    await _save(m, data);
    return m;
  }

  @override
  Future<File> fetch(ChatMedia media) {
    final f = _file(media);
    return _loading[media.id] ??= () async {
      try {
        if (await f.exists()) return f;
        final sealed = await api.download(ticket, media.id);
        try {
          return await _save(media, await crypto.openBlob(media.key, sealed));
        } on Exception {
          throw const RoomApiException('SEAL_INVALID');
        }
      } finally {
        // 失敗後可以再試；成功後由檔案判斷。
        _loading.remove(media.id);
      }
    }();
  }

  Future<File> _save(ChatMedia m, Uint8List data) async {
    final f = _file(m);
    await dir.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsBytes(data);
    return tmp.rename(f.path);
  }
}
