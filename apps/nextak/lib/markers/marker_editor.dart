import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'marker_controller.dart';

/// 標記編輯結果。
class MarkerEdit {
  const MarkerEdit({
    required this.name,
    required this.affiliation,
    required this.remarks,
  });

  final String name;
  final MarkerAffiliationDto affiliation;
  final String remarks;
}

String affiliationLabel(AppLocalizations t, MarkerAffiliationDto a) =>
    switch (a) {
      MarkerAffiliationDto.friendly => t.markerFriendly,
      MarkerAffiliationDto.hostile => t.markerHostile,
      MarkerAffiliationDto.neutral => t.markerNeutral,
      MarkerAffiliationDto.unknown => t.markerUnknown,
    };

Color _hexColor(String hex) =>
    Color(int.parse('FF${hex.substring(1)}', radix: 16));

/// 新增或修改標記的對話框；取消時回傳 null。
Future<MarkerEdit?> showMarkerEditor(
  BuildContext context, {
  required String title,
  required String name,
  MarkerAffiliationDto affiliation = MarkerAffiliationDto.hostile,
  String remarks = '',
}) => showDialog<MarkerEdit>(
  context: context,
  builder: (_) => _MarkerEditor(
    title: title,
    name: name,
    affiliation: affiliation,
    remarks: remarks,
  ),
);

class _MarkerEditor extends StatefulWidget {
  const _MarkerEditor({
    required this.title,
    required this.name,
    required this.affiliation,
    required this.remarks,
  });

  final String title;
  final String name;
  final MarkerAffiliationDto affiliation;
  final String remarks;

  @override
  State<_MarkerEditor> createState() => _MarkerEditorState();
}

class _MarkerEditorState extends State<_MarkerEditor> {
  late final _name = TextEditingController(text: widget.name);
  late final _remarks = TextEditingController(text: widget.remarks);
  late MarkerAffiliationDto _affiliation = widget.affiliation;

  @override
  void dispose() {
    _name.dispose();
    _remarks.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    Navigator.pop(
      context,
      MarkerEdit(
        name: name.isEmpty ? widget.name : name,
        affiliation: _affiliation,
        remarks: _remarks.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('marker-name'),
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(labelText: t.markerName),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final a in MarkerAffiliationDto.values)
                  ChoiceChip(
                    key: Key('marker-aff-${a.name}'),
                    avatar: CircleAvatar(
                      backgroundColor: _hexColor(
                        markerColorHex(markerCotType(a)),
                      ),
                      radius: 6,
                    ),
                    label: Text(affiliationLabel(t, a)),
                    selected: _affiliation == a,
                    onSelected: (_) => setState(() => _affiliation = a),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('marker-remarks'),
              controller: _remarks,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(labelText: t.markerRemarks),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('marker-save'),
          onPressed: _save,
          child: Text(t.markerSave),
        ),
      ],
    );
  }
}
