import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../src/rust/api/coords.dart' as rust;
import '../src/rust/api/coords.dart' show CoordFormatDto;
import '../ui/display_settings.dart';

export '../src/rust/api/coords.dart' show CoordFormatDto;

/// 座標顯示與解析（ROADMAP 1.9，實作在 nextak-model::coords）。測試可換成假的。
abstract class CoordBridge {
  /// 該格式不涵蓋這個位置時回傳 null（例如台灣以外的 TWD97）。
  String? format(double lat, double lon, CoordFormatDto f);

  /// 自動判斷格式；無法解析時回傳 null。
  (double, double)? parse(String text);
}

class RustCoordBridge implements CoordBridge {
  const RustCoordBridge();

  @override
  String? format(double lat, double lon, CoordFormatDto f) =>
      rust.coordFormat(lat: lat, lon: lon, format: f);

  @override
  (double, double)? parse(String text) {
    try {
      final p = rust.coordParse(text: text);
      return p == null ? null : (p.lat, p.lon);
    } catch (_) {
      // 核心不應出錯；萬一出錯當成無法辨識，不讓畫面卡住。
      return null;
    }
  }
}

String coordFormatLabel(AppLocalizations t, CoordFormatDto f) => switch (f) {
  CoordFormatDto.degrees => t.coordDegrees,
  CoordFormatDto.degreesMinutes => t.coordDegreesMinutes,
  CoordFormatDto.degreesMinutesSeconds => t.coordDegreesMinutesSeconds,
  CoordFormatDto.mgrs => 'MGRS',
  CoordFormatDto.utm => 'UTM',
  CoordFormatDto.twd97 => t.coordTwd97,
};

/// 準星位置的各種座標格式（點一列設為顯示格式、複製），以及「前往座標」輸入。
/// 回傳使用者要前往的位置。
class CoordSheet extends StatefulWidget {
  const CoordSheet({
    super.key,
    required this.lat,
    required this.lon,
    required this.coords,
    this.settings,
    this.focusInput = false,
  });

  final double lat;
  final double lon;
  final CoordBridge coords;
  final DisplaySettings? settings;

  /// 直接把游標放在「前往座標」輸入框（從「更多」→「前往座標」開啟時）。
  final bool focusInput;

  static Future<(double, double)?> show(
    BuildContext context, {
    required double lat,
    required double lon,
    required CoordBridge coords,
    DisplaySettings? settings,
    bool focusInput = false,
  }) => showModalBottomSheet<(double, double)>(
    context: context,
    isScrollControlled: true,
    builder: (_) => CoordSheet(
      lat: lat,
      lon: lon,
      coords: coords,
      settings: settings,
      focusInput: focusInput,
    ),
  );

  @override
  State<CoordSheet> createState() => _CoordSheetState();
}

final _noSettings = ChangeNotifier();

class _CoordSheetState extends State<CoordSheet> {
  final _input = TextEditingController();
  bool _invalid = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _go() {
    final p = widget.coords.parse(_input.text);
    if (p == null) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.of(context).pop(p);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final settings = widget.settings;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: ListenableBuilder(
          listenable: settings ?? _noSettings,
          builder: (context, _) => ListView(
            shrinkWrap: true,
            children: [
              ListTile(title: Text(t.crosshairCoordinates)),
              for (final f in CoordFormatDto.values)
                _row(t, f, widget.coords.format(widget.lat, widget.lon, f)),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('goto-input'),
                        controller: _input,
                        autofocus: widget.focusInput,
                        decoration: InputDecoration(
                          labelText: t.gotoCoordinate,
                          hintText: t.gotoCoordinateHint,
                          errorText: _invalid ? t.gotoCoordinateInvalid : null,
                        ),
                        onChanged: (_) {
                          if (_invalid) setState(() => _invalid = false);
                        },
                        onSubmitted: (_) => _go(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const Key('goto-submit'),
                      onPressed: _go,
                      child: Text(t.gotoAction),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(AppLocalizations t, CoordFormatDto f, String? text) {
    final selected = widget.settings?.coordFormat == f;
    return ListTile(
      key: Key('coord-${f.name}'),
      dense: true,
      leading: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
      ),
      title: Text(coordFormatLabel(t, f)),
      subtitle: Text(text ?? t.coordNotAvailable),
      onTap: widget.settings == null
          ? null
          : () => widget.settings!.setCoordFormat(f),
      trailing: text == null
          ? null
          : IconButton(
              key: Key('copy-${f.name}'),
              icon: const Icon(Icons.copy),
              tooltip: t.copy,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: text));
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(t.copied)));
              },
            ),
    );
  }
}
