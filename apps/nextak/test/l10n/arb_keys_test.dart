import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// ADR-017：每個介面字串都必須同時有英文與繁體中文，各 ARB 的鍵與參數一致。
void main() {
  Map<String, dynamic> load(String name) =>
      jsonDecode(File('lib/l10n/$name').readAsStringSync())
          as Map<String, dynamic>;

  Set<String> messageKeys(Map<String, dynamic> arb) =>
      arb.keys.where((k) => !k.startsWith('@')).toSet();

  Set<String> placeholders(String text) =>
      // select 分支（`urgent{Urgent}`）前面緊接英數字，不算參數。
      RegExp(r'(?<!\w)\{(\w+)')
          .allMatches(text)
          .map((m) => m.group(1)!)
          .toSet();

  final en = load('app_en.arb');
  for (final name in ['app_zh_Hant.arb', 'app_zh.arb']) {
    test('$name 與 app_en.arb 的鍵與參數一致', () {
      final other = load(name);
      final missing = messageKeys(en).difference(messageKeys(other));
      final extra = messageKeys(other).difference(messageKeys(en));
      expect(missing, isEmpty, reason: '$name 缺少：$missing');
      expect(extra, isEmpty, reason: '$name 多出（英文範本沒有）：$extra');
      for (final k in messageKeys(en)) {
        expect(
          placeholders(other[k] as String),
          placeholders(en[k] as String),
          reason: '$name 的 $k 參數與英文不同',
        );
      }
    });
  }

  test('app_zh.arb 與 app_zh_Hant.arb 內容相同（基底檔）', () {
    final a = load('app_zh.arb')..remove('@@locale');
    final b = load('app_zh_Hant.arb')..remove('@@locale');
    expect(a, b);
  });
}
