import 'dart:async';

import 'package:geolocator/geolocator.dart';

/// 一筆定位結果。
class LocationFix {
  const LocationFix({
    required this.lat,
    required this.lon,
    this.altitudeM,
    this.accuracyM,
    this.speedMps,
  });

  final double lat;
  final double lon;
  final double? altitudeM;
  final double? accuracyM;

  /// 地面速度（公尺／秒）；裝置不提供時為 null。
  final double? speedMps;
}

/// 定位權限結果。
enum LocationAccess { granted, denied, serviceOff }

/// 自己位置的來源。測試時可替換。
abstract class LocationSource {
  Future<LocationAccess> ensureAccess();
  Stream<LocationFix> fixes();
}

/// 系統定位（geolocator）。Android 背景時靠前景服務持續更新（lib/background/）；其他平台見 PLATFORM-GAPS。
class DeviceLocationSource implements LocationSource {
  const DeviceLocationSource();

  @override
  Future<LocationAccess> ensureAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceOff;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    return p == LocationPermission.always || p == LocationPermission.whileInUse
        ? LocationAccess.granted
        : LocationAccess.denied;
  }

  @override
  Stream<LocationFix> fixes() =>
      Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 2,
        ),
      ).map(
        (p) => LocationFix(
          lat: p.latitude,
          lon: p.longitude,
          // geolocator 的高度在多數平台是 WGS84 橢球高。
          altitudeM: p.altitude == 0 ? null : p.altitude,
          accuracyM: p.accuracy > 0 ? p.accuracy : null,
          speedMps: p.speed >= 0 && p.speed.isFinite ? p.speed : null,
        ),
      );
}
