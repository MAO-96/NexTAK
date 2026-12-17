import 'dart:typed_data';

import 'casualty_controller.dart';

/// 傷患資料存檔格式（JSON）。存結構化欄位而不是送出的文字，重開後內容完全不變。

T? _enum<T extends Enum>(List<T> values, Object? name) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
}

List<String> _strings(Object? v) => [
  for (final x in (v as List<dynamic>? ?? const [])) x as String,
];

Map<String, dynamic> timeToJson(MilTimeDto t) => {'m': t.minutes, 'z': t.zone};

MilTimeDto timeFromJson(Map<String, dynamic> j) =>
    MilTimeDto(minutes: (j['m'] as num).toInt(), zone: j['z'] as String);

Map<String, dynamic> _siteToJson(SiteDto s) => {
  'side': ?s.side?.name,
  'region': s.region,
};

SiteDto _siteFromJson(Map<String, dynamic> j) => SiteDto(
  side: _enum(SideDto.values, j['side']),
  region: j['region'] as String,
);

Map<String, dynamic> mistToJson(MistDto m) => {
  'precedence': ?m.precedence?.name,
  'transport': ?m.transport?.name,
  'mechanisms': m.mechanisms,
  'injuries': [
    for (final i in m.injuries) {'site': _siteToJson(i.site), 'kinds': i.kinds},
  ],
  'vitals': {
    'avpu': ?m.vitals.avpu?.name,
    'breathing': ?m.vitals.breathing?.name,
    'rr': ?m.vitals.rr,
    'radial': ?m.vitals.radial,
    'hr': ?m.vitals.hr,
  },
  'treatments': [
    for (final x in m.treatments)
      {
        'code': x.code,
        if (x.site case final s?) 'site': _siteToJson(s),
        if (x.time case final t?) 'time': timeToJson(t),
      },
  ],
  'remarks': m.remarks,
};

MistDto mistFromJson(Map<String, dynamic> j) {
  final v = j['vitals'] as Map<String, dynamic>? ?? const {};
  return MistDto(
    seq: 0,
    total: 0,
    precedence: _enum(PrecedenceDto.values, j['precedence']),
    transport: _enum(TransportDto.values, j['transport']),
    mechanisms: _strings(j['mechanisms']),
    injuries: [
      for (final i in (j['injuries'] as List<dynamic>? ?? const []))
        InjuryDto(
          site: _siteFromJson(
            (i as Map<String, dynamic>)['site'] as Map<String, dynamic>,
          ),
          kinds: _strings(i['kinds']),
        ),
    ],
    vitals: VitalsDto(
      avpu: _enum(AvpuDto.values, v['avpu']),
      breathing: _enum(BreathingDto.values, v['breathing']),
      rr: (v['rr'] as num?)?.toInt(),
      radial: v['radial'] as bool?,
      hr: (v['hr'] as num?)?.toInt(),
    ),
    treatments: [
      for (final x in (j['treatments'] as List<dynamic>? ?? const []))
        TreatmentDto(
          code: (x as Map<String, dynamic>)['code'] as String,
          site: x['site'] == null
              ? null
              : _siteFromJson(x['site'] as Map<String, dynamic>),
          time: x['time'] == null
              ? null
              : timeFromJson(x['time'] as Map<String, dynamic>),
        ),
    ],
    remarks: j['remarks'] as String? ?? '',
    update: false,
  );
}

Uint16List _counts(Object? v) {
  final out = Uint16List(5);
  for (final (i, x) in (v as List<dynamic>? ?? const []).indexed) {
    if (i < 5) out[i] = (x as num).toInt();
  }
  return out;
}

Map<String, dynamic> nineLineToJson(NineLineDto n) => {
  'time': timeToJson(n.time),
  'location': ?n.location,
  'frequency': ?n.frequency,
  'callsign': ?n.callsign,
  'byPrecedence': n.byPrecedence.toList(),
  'equipment': n.equipment,
  'litter': n.litter,
  'ambulatory': n.ambulatory,
  'security': ?n.security,
  'marking': ?n.marking,
  'nationality': n.nationality.toList(),
  'line9': ?n.line9,
};

NineLineDto nineLineFromJson(Map<String, dynamic> j) => NineLineDto(
  time: timeFromJson(j['time'] as Map<String, dynamic>),
  update: false,
  location: j['location'] as String?,
  frequency: j['frequency'] as String?,
  callsign: j['callsign'] as String?,
  byPrecedence: _counts(j['byPrecedence']),
  equipment: j['equipment'] as String? ?? '',
  litter: (j['litter'] as num?)?.toInt() ?? 0,
  ambulatory: (j['ambulatory'] as num?)?.toInt() ?? 0,
  security: j['security'] as String?,
  marking: j['marking'] as String?,
  nationality: _counts(j['nationality']),
  line9: j['line9'] as String?,
);
