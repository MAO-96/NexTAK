import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'casualty_controller.dart';

/// 傷患回報代碼的介面文字（送出的文字固定英文縮寫，畫面依介面語言顯示）。

/// 部位、傷情、處置、機轉縮寫清單（與 nextak-model::casualty 相同順序）。
const mechanismCodes = [
  'GSW', 'BLAST', 'FRAG', 'MVC', 'FALL', 'BURN', 'BLUNT', 'STAB', 'CRUSH', //
];
const frontRegions = [
  'HEAD', 'FACE', 'NECK', 'CHEST', 'ABD', 'PELV', //
  'UARM', 'FARM', 'HAND', 'THIGH', 'LEG', 'FOOT',
];
const backRegions = ['UBACK', 'LBACK', 'BUTT'];
const sidedRegions = {'UARM', 'FARM', 'HAND', 'THIGH', 'LEG', 'FOOT'};
const tourniquetRegions = ['UARM', 'FARM', 'THIGH', 'LEG'];
const injuryCodes = [
  'BLEED', 'GSW', 'AMP', 'FX', 'BURN', 'LAC', 'PEN', 'CONT', 'PAIN', //
];
const treatmentCodes = [
  'TQ', 'PD', 'HEMO', 'NPA', 'CS', 'NDC', 'IV/IO', 'TXA', 'PAIN-MED', //
  'ABX', 'HYPO',
];

/// ICU select 的鍵只能是英數字（`IV/IO` → `IVIO`）。
String _key(String code) => code.replaceAll(RegExp('[^A-Za-z0-9]'), '');

String precedenceLabel(AppLocalizations t, PrecedenceDto p) =>
    t.casualtyPrecedence(p.name);

String precedenceCode(PrecedenceDto p) =>
    String.fromCharCode('A'.codeUnitAt(0) + p.index);

Color precedenceColor(PrecedenceDto p) => switch (p) {
  PrecedenceDto.urgent => const Color(0xFFD32F2F),
  PrecedenceDto.urgentSurgical => const Color(0xFF8E24AA),
  PrecedenceDto.priority => const Color(0xFFF57C00),
  PrecedenceDto.routine => const Color(0xFF388E3C),
  PrecedenceDto.convenience => const Color(0xFF546E7A),
};

String transportLabel(AppLocalizations t, TransportDto x) =>
    t.casualtyTransport(x.name);

String mechanismLabel(AppLocalizations t, String code) =>
    t.casualtyMechanism(code);

String regionLabel(AppLocalizations t, String code) => t.casualtyRegion(code);

String injuryLabel(AppLocalizations t, String code) => t.casualtyInjury(code);

String treatmentLabel(AppLocalizations t, String code) =>
    treatmentCodes.contains(code) ? t.casualtyTreatment(_key(code)) : code;

String siteLabel(AppLocalizations t, SiteDto s) {
  final r = regionLabel(t, s.region);
  return switch (s.side) {
    SideDto.left => '${t.casualtyLeft} $r',
    SideDto.right => '${t.casualtyRight} $r',
    null => r,
  };
}

/// `14:32H`。
String milTimeLabel(MilTimeDto m) =>
    '${(m.minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(m.minutes % 60).toString().padLeft(2, '0')}${m.zone}';

String injuryText(AppLocalizations t, InjuryDto i) =>
    '${siteLabel(t, i.site)}：${i.kinds.map((k) => injuryLabel(t, k)).join('、')}';

String treatmentText(AppLocalizations t, TreatmentDto x) {
  final parts = [
    treatmentLabel(t, x.code),
    if (x.site case final s?) siteLabel(t, s),
    if (x.time case final m?) milTimeLabel(m),
  ];
  return parts.join(' ');
}

/// MIST 的一行摘要（清單用）。
String mistSummary(AppLocalizations t, MistDto m) => [
  if (m.precedence case final p?) precedenceLabel(t, p),
  if (m.transport case final x?) transportLabel(t, x),
  ...m.mechanisms.map((c) => mechanismLabel(t, c)),
  ...m.injuries.map((i) => siteLabel(t, i.site)),
].join(' · ');

/// MGRS 精度降到 10 公尺（每組 4 位數）。
String mgrs10m(String mgrs) {
  final p = mgrs.split(' ');
  if (p.length != 4 || p[2].length != 5 || p[3].length != 5) return mgrs;
  return '${p[0]} ${p[1]} ${p[2].substring(0, 4)} ${p[3].substring(0, 4)}';
}
