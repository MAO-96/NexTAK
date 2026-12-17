import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'basemap.dart';
import 'basemap_store.dart';

/// 從其他 App 分享或開啟到 NexTAK 的一筆內容：文字（XML 或網址）或已複製到暫存的檔案。
class SharedItem {
  const SharedItem.text(String this.text) : path = null, name = null;
  const SharedItem.file(String this.path, String this.name) : text = null;

  final String? text;
  final String? path;
  final String? name;

  static SharedItem? fromMap(Map<Object?, Object?>? m) {
    if (m == null) return null;
    final text = m['text'], path = m['path'], name = m['name'];
    if (text is String) return SharedItem.text(text);
    if (path is String) {
      return SharedItem.file(path, name is String ? name : path);
    }
    return null;
  }
}

/// 收件匣：App 啟動時與執行中收到的分享（Android「分享到 NexTAK」「以 NexTAK 開啟」）。
abstract class ShareInbox {
  /// 啟動 App 的那一筆（沒有時為 null）。
  Future<SharedItem?> take();

  /// App 執行中收到的分享。
  Stream<SharedItem> get items;
}

/// Android：MethodChannel `app.nextak/share`（MainActivity.kt、ShareInbox.kt）。
class AndroidShareInbox implements ShareInbox {
  AndroidShareInbox() {
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'shared') return;
      final item = SharedItem.fromMap(call.arguments as Map<Object?, Object?>?);
      if (item != null) _items.add(item);
    });
  }

  static const _channel = MethodChannel('app.nextak/share');
  final _items = StreamController<SharedItem>.broadcast();

  @override
  Stream<SharedItem> get items => _items.stream;

  @override
  Future<SharedItem?> take() async {
    try {
      return SharedItem.fromMap(
        await _channel.invokeMapMethod<Object?, Object?>('take'),
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

/// 依平台取得收件匣；不支援的平台回傳 null。
ShareInbox? platformShareInbox() =>
    Platform.isAndroid ? AndroidShareInbox() : null;

/// 把分享進來的內容當成地圖匯入；回傳新增的底圖。匯入後刪除暫存檔。
Future<List<Basemap>> importShared(BasemapStore store, SharedItem item) async {
  final text = item.text;
  if (text != null) return store.importText(text);
  final path = item.path!;
  try {
    return await store.importFile(path, displayName: item.name);
  } finally {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }
}
