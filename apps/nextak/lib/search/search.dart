import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../map/coords.dart';
import '../map/measure.dart';

/// 搜尋結果的種類（ROADMAP 1.33）。
enum SearchKind { coordinate, contact, marker, shape, route, fence }

/// 一筆搜尋結果：名稱與地圖上的位置。
class SearchHit {
  const SearchHit({
    required this.kind,
    required this.id,
    required this.title,
    required this.lat,
    required this.lon,
    this.detail = '',
  });

  final SearchKind kind;
  final String id;
  final String title;
  final double lat;
  final double lon;

  /// 補充文字（例如標記建立者、路線擁有者）。
  final String detail;
}

/// 可搜尋的項目（呼叫端從各控制器整理好）。
class SearchItem {
  const SearchItem(
    this.kind,
    this.id,
    this.title,
    this.lat,
    this.lon, {
    this.detail = '',
  });

  final SearchKind kind;
  final String id;
  final String title;
  final double lat;
  final double lon;
  final String detail;
}

/// 依名稱搜尋：開頭符合排前面，同級再依離 [from] 的距離；空字串列出全部（由近到遠）。
/// 輸入能解析成座標時，第一筆是該座標。最多 [limit] 筆。
List<SearchHit> searchItems(
  String query,
  List<SearchItem> items, {
  CoordBridge? coords,
  (double, double)? from,
  int limit = 50,
}) {
  final q = query.trim().toLowerCase();
  final hits = <(int, double, SearchHit)>[];
  // 同一項目（例如自己分享出去又收回的路線）只列一次，以先出現的為準。
  final seen = <(SearchKind, String)>{};
  for (final it in items) {
    if (!seen.add((it.kind, it.id))) continue;
    final title = it.title.toLowerCase();
    final detail = it.detail.toLowerCase();
    final int rank;
    if (q.isEmpty) {
      rank = 0;
    } else if (title.startsWith(q)) {
      rank = 0;
    } else if (title.contains(q)) {
      rank = 1;
    } else if (detail.contains(q)) {
      rank = 2;
    } else {
      continue;
    }
    final d = from == null
        ? 0.0
        : distanceMeters(from.$1, from.$2, it.lat, it.lon);
    hits.add((
      rank,
      d,
      SearchHit(
        kind: it.kind,
        id: it.id,
        title: it.title,
        lat: it.lat,
        lon: it.lon,
        detail: it.detail,
      ),
    ));
  }
  hits.sort((a, b) {
    final r = a.$1.compareTo(b.$1);
    return r != 0 ? r : a.$2.compareTo(b.$2);
  });
  final out = [for (final h in hits.take(limit)) h.$3];
  if (q.isNotEmpty) {
    if (coords?.parse(query.trim()) case (final lat, final lon)) {
      out.insert(
        0,
        SearchHit(
          kind: SearchKind.coordinate,
          id: 'coord',
          title: query.trim(),
          lat: lat,
          lon: lon,
        ),
      );
    }
  }
  return out;
}

String searchKindLabel(AppLocalizations t, SearchKind k) => switch (k) {
  SearchKind.coordinate => t.searchKindCoordinate,
  SearchKind.contact => t.searchKindContact,
  SearchKind.marker => t.searchKindMarker,
  SearchKind.shape => t.searchKindShape,
  SearchKind.route => t.searchKindRoute,
  SearchKind.fence => t.searchKindFence,
};

IconData searchKindIcon(SearchKind k) => switch (k) {
  SearchKind.coordinate => Icons.pin_drop_outlined,
  SearchKind.contact => Icons.person_outline,
  SearchKind.marker => Icons.place_outlined,
  SearchKind.shape => Icons.draw_outlined,
  SearchKind.route => Icons.route_outlined,
  SearchKind.fence => Icons.fence,
};

/// 全域搜尋頁：一個輸入框找隊友、標記、圖形、路線、圍籬，或直接輸入座標。
/// 選取後回傳 [SearchHit]（呼叫端移動地圖）。
class SearchPage extends StatefulWidget {
  const SearchPage({super.key, required this.items, this.coords, this.from});

  final List<SearchItem> items;
  final CoordBridge? coords;

  /// 自己的位置（排序與顯示距離方位）；沒有定位時為 null。
  final (double, double)? from;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final hits = searchItems(
      _input.text,
      widget.items,
      coords: widget.coords,
      from: widget.from,
    );
    final from = widget.from;
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          key: const Key('search-input'),
          controller: _input,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: t.searchHint,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) {
            if (hits.isNotEmpty) Navigator.pop(context, hits.first);
          },
        ),
        actions: [
          if (_input.text.isNotEmpty)
            IconButton(
              key: const Key('search-clear'),
              tooltip: t.searchClear,
              icon: const Icon(Icons.close),
              onPressed: () => setState(_input.clear),
            ),
        ],
      ),
      body: hits.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _input.text.trim().isEmpty ? t.searchNothing : t.searchEmpty,
                  key: const Key('search-empty'),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.builder(
              itemCount: hits.length,
              itemBuilder: (context, i) {
                final h = hits[i];
                final where = from == null
                    ? null
                    : '${formatDistance(distanceMeters(from.$1, from.$2, h.lat, h.lon))}'
                          ' · ${formatBearing(bearingDegrees(from.$1, from.$2, h.lat, h.lon))}';
                return ListTile(
                  key: Key('search-hit-${h.kind.name}-${h.id}'),
                  leading: Icon(searchKindIcon(h.kind)),
                  title: Text(
                    h.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    [
                      searchKindLabel(t, h.kind),
                      if (h.detail.isNotEmpty) h.detail,
                      ?where,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.pop(context, h),
                );
              },
            ),
    );
  }
}
