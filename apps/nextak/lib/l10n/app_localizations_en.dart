// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'NexTAK';

  @override
  String get cotTest => 'CoT test';

  @override
  String get cotRoundtripOk => 'CoT round trip succeeded';

  @override
  String get cotMismatch => 'Decoded result differs from the original';

  @override
  String errorWithMessage(String message) {
    return 'Error: $message';
  }

  @override
  String get mapUnsupported =>
      'Maps are not supported on this platform yet (see docs/PLATFORM-GAPS.md WIN-04).\nOther features still work.';

  @override
  String get basemaps => 'Base maps';

  @override
  String get importMap => 'Import map';

  @override
  String get importMapHint =>
      'ATAK map source (.xml), MBTiles, PMTiles or a ZIP map package / Data Package';

  @override
  String importDone(int count) {
    return 'Imported $count map(s)';
  }

  @override
  String get delete => 'Delete';

  @override
  String get cancel => 'Cancel';

  @override
  String deleteMapConfirm(String name) {
    return 'Delete \"$name\"? Its offline file is removed too.';
  }

  @override
  String get builtIn => 'Built-in';

  @override
  String get sourceOnline => 'Online source';

  @override
  String get sourceOfflineFile => 'Offline file';

  @override
  String zoomRange(int min, int max) {
    return 'Zoom $min–$max';
  }

  @override
  String get offlineMaps => 'Offline maps';

  @override
  String get downloadArea => 'Download this area';

  @override
  String get downloadAreaHint =>
      'Move the map to the area you need first, then choose the quality (zoom levels).';

  @override
  String downloadSource(String name) {
    return 'Map source: $name';
  }

  @override
  String get regionName => 'Name';

  @override
  String defaultRegionName(String date) {
    return 'Area $date';
  }

  @override
  String get quality => 'Quality';

  @override
  String get qualityLow => 'Low';

  @override
  String get qualityMedium => 'Medium';

  @override
  String get qualityHigh => 'High';

  @override
  String get qualityMax => 'Maximum';

  @override
  String get qualityHelp =>
      'Higher quality shows smaller details but takes more space and time.';

  @override
  String estimate(int tiles, String size) {
    return 'About $tiles tiles, $size';
  }

  @override
  String get startDownload => 'Download';

  @override
  String get pause => 'Pause';

  @override
  String get resume => 'Resume';

  @override
  String get statusComplete => 'Complete';

  @override
  String get statusPaused => 'Paused';

  @override
  String statusDownloading(int percent) {
    return 'Downloading $percent%';
  }

  @override
  String get statusFailed => 'Failed';

  @override
  String statusTiles(int done, int total, String size) {
    return '$done / $total tiles · $size';
  }

  @override
  String statusFailedTiles(int count) {
    return '$count tiles failed; tap Resume to retry';
  }

  @override
  String get noOfflineMaps => 'No offline maps yet.';

  @override
  String get useAsBasemap => 'Show on map';

  @override
  String offlineVectorHint(String name) {
    return 'With no network, offline areas are used automatically on the basemap they were downloaded with ($name).';
  }

  @override
  String get offlineSourceLicense =>
      'Make sure this source\'s terms allow offline use. You are responsible for following them.';

  @override
  String get errMapOfflineForbidden =>
      'This map source does not allow offline download (OpenStreetMap / Google tile policy).';

  @override
  String get errMapOfflineLocalFile => 'This map is already an offline file.';

  @override
  String get errMapOfflineUnavailable =>
      'Offline download is not available on this platform.';

  @override
  String get errMapOfflineInvalidZoom =>
      'The lowest zoom must not be higher than the highest zoom.';

  @override
  String errMapOfflineTooManyTiles(int max) {
    return 'Too many tiles (limit $max per download). Zoom in, lower the quality, or split the area into several downloads.';
  }

  @override
  String get errMapOfflineSizeExceeded =>
      'Stopped: passed 50 MB, the OpenFreeMap limit per download. Delete it and choose a smaller area.';

  @override
  String get errMapInvalidXml => 'The file is not valid XML.';

  @override
  String get errMapNotMapSource => 'This XML is not an ATAK map source.';

  @override
  String get errMapMissingElement =>
      'The map source is missing a required field.';

  @override
  String get errMapUnsupportedSource =>
      'This kind of map source is not supported yet.';

  @override
  String get errMapUnsupportedCrs =>
      'Only Web Mercator (EPSG:3857) map sources are supported.';

  @override
  String get errMapInvalidValue => 'The map source contains an invalid value.';

  @override
  String get errMapInvalidMbtiles => 'Not a valid MBTiles file.';

  @override
  String get errMapInvalidPmtiles => 'Not a valid PMTiles (v3) file.';

  @override
  String get errMapInvalidPackage => 'Not a valid ZIP map package.';

  @override
  String get errMapEmptyPackage => 'The package contains no map files.';

  @override
  String get errMapVectorPackage =>
      'Vector tile packages are not supported yet. Use raster (PNG / JPEG / WebP) MBTiles or PMTiles.';

  @override
  String get errMapUnknownFileType => 'Unsupported file type.';

  @override
  String errMapGeneric(String detail) {
    return 'Map file error: $detail';
  }

  @override
  String get takServer => 'TAK Server';

  @override
  String get takHost => 'Server address';

  @override
  String get takPort => 'Port';

  @override
  String get takUseTls => 'TLS with certificate';

  @override
  String get takPlainWarning =>
      'Plain TCP is not encrypted. Use it only on a test network.';

  @override
  String get takVerifyHostname => 'Check server name';

  @override
  String get takVerifyHostnameHint =>
      'Turn off if the server certificate lists only an IP or another name. The CA is still verified.';

  @override
  String get takCallsign => 'Callsign';

  @override
  String get takImportPackage => 'Import data package (.zip)';

  @override
  String get takImportClientCert => 'Import user certificate (.p12)';

  @override
  String get takImportCa => 'Import server CA (truststore .p12 or .pem)';

  @override
  String takClientCertOk(String subject) {
    return 'User certificate: $subject';
  }

  @override
  String get takClientCertMissing => 'No user certificate yet';

  @override
  String takCaOk(int count) {
    return 'Server CA: $count certificate(s)';
  }

  @override
  String get takCaMissing => 'No server CA yet';

  @override
  String takPasswordFor(String name) {
    return 'Password for $name';
  }

  @override
  String get takPassword => 'Password';

  @override
  String get ok => 'OK';

  @override
  String get takPackageImported => 'Data package imported';

  @override
  String get takNeedsEnrollment =>
      'This package asks to enroll with a username and password, which NexTAK does not support yet. Ask the server admin for a package that includes a user certificate (.p12).';

  @override
  String get takQuicUnsupported =>
      'The package asks for QUIC, which NexTAK does not support yet. TLS streaming is used instead; check the port.';

  @override
  String get takConnect => 'Connect';

  @override
  String get takDisconnect => 'Disconnect';

  @override
  String get takStatusIdle => 'Not connected';

  @override
  String get takStatusConnecting => 'Connecting…';

  @override
  String get takStatusConnected => 'Connected';

  @override
  String get takStatusRetrying => 'Connection lost, retrying…';

  @override
  String takServerVersion(String version) {
    return 'Server version: $version';
  }

  @override
  String takUnitsOnMap(int count) {
    return '$count unit(s) on the map';
  }

  @override
  String get takLocationDenied =>
      'Location permission denied. Others cannot see your position.';

  @override
  String get takLocationOff =>
      'Location is turned off. Others cannot see your position.';

  @override
  String get takForegroundOnly =>
      'Your position is sent only while NexTAK is open.';

  @override
  String get takBackgroundOn =>
      'NexTAK keeps sending your position and receiving messages in the background (shown in the notification bar).';

  @override
  String get bgChannelName => 'Background connection';

  @override
  String get bgNotificationTitle => 'NexTAK is running in the background';

  @override
  String get bgNotificationTak =>
      'Connected to TAK Server: sending position and receiving messages.';

  @override
  String get bgNotificationMesh =>
      'Connected to Meshtastic radio: sending position and receiving messages.';

  @override
  String get bgNotificationBoth =>
      'Connected to TAK Server and Meshtastic radio: sending position and receiving messages.';

  @override
  String get chat => 'Chat';

  @override
  String get chatAllRooms => 'All Chat Rooms';

  @override
  String get chatHint => 'Message';

  @override
  String get chatSend => 'Send';

  @override
  String get chatNotConnected => 'Connect to a TAK Server to chat.';

  @override
  String get chatEmpty => 'No messages yet';

  @override
  String chatDirectWith(String callsign) {
    return 'Direct: $callsign';
  }

  @override
  String get errTakConfigInvalid => 'Enter the server address and port.';

  @override
  String get errTakNoClientCert => 'Import a user certificate first.';

  @override
  String get errTakNoCa => 'Import the server CA first.';

  @override
  String get errTakPackageInvalid => 'This is not a valid data package.';

  @override
  String get errTakPackageNoServer =>
      'The package has no server settings or certificates.';

  @override
  String get errTlsClientCertUnreadable =>
      'Cannot open the user certificate: wrong password or unsupported format.';

  @override
  String get errTlsClientCertNoKey =>
      'This file has no private key, so it is not a user certificate.';

  @override
  String get errTlsCaUnreadable =>
      'Cannot open the server CA: wrong password or unsupported format.';

  @override
  String get errTlsCaEmpty => 'The CA file has no certificates.';

  @override
  String get errTlsServerUntrusted =>
      'The server certificate is not signed by the imported CA.';

  @override
  String get errTlsServerNameMismatch =>
      'The server name does not match its certificate. Turn off “Check server name” or use the name in the certificate.';

  @override
  String get errTlsServerCertExpired =>
      'The server certificate has expired or is not valid yet. Check this device\'s clock.';

  @override
  String get errTlsClientCertRejected =>
      'The server rejected the user certificate. It may be revoked, expired or from another server.';

  @override
  String get errTlsHandshake => 'TLS handshake failed.';

  @override
  String get errNetResolve => 'Cannot find the server address.';

  @override
  String get errNetConnect =>
      'Cannot reach the server. Check the address, port and network.';

  @override
  String get errNetTimeout => 'The connection timed out.';

  @override
  String get errNetClosed => 'The server closed the connection.';

  @override
  String get errNetIo => 'The connection was interrupted.';

  @override
  String errTakGeneric(String code) {
    return 'TAK error: $code';
  }

  @override
  String get meshRadio => 'Meshtastic radio';

  @override
  String get meshUnsupported =>
      'This build does not include Meshtastic (see docs/PLATFORM-GAPS.md IOS-08).';

  @override
  String get meshScan => 'Find radios';

  @override
  String get meshScanning => 'Searching for Meshtastic radios…';

  @override
  String get meshNoRadios =>
      'No radio found yet. Turn the radio on and disconnect it in the Meshtastic app.';

  @override
  String get meshOneClientHint =>
      'A radio accepts one Bluetooth app at a time. Disconnect it in the Meshtastic app first.';

  @override
  String get meshConnect => 'Connect';

  @override
  String get meshDisconnect => 'Disconnect';

  @override
  String get meshReconnect => 'Reconnect';

  @override
  String get meshStatusIdle => 'Not connected';

  @override
  String get meshStatusConnecting => 'Connecting…';

  @override
  String get meshStatusHandshaking => 'Reading radio settings…';

  @override
  String get meshStatusReady => 'Connected';

  @override
  String get meshStatusReconnecting => 'Connection lost, retrying…';

  @override
  String meshFirmware(String version) {
    return 'Firmware $version';
  }

  @override
  String meshTakVersion(int version) {
    return 'TAK packets: V$version';
  }

  @override
  String get meshRegion => 'LoRa region';

  @override
  String get meshRegionUnset =>
      'Region not set: the radio will not transmit until you choose one.';

  @override
  String get meshRegionHint =>
      'Make sure the region and power follow local regulations.';

  @override
  String get meshDeviceRole => 'Radio role';

  @override
  String get meshRoleClient => 'Client (default)';

  @override
  String get meshRoleClientMute => 'Client, no relaying';

  @override
  String get meshRoleTak => 'TAK (with ATAK teammates)';

  @override
  String get meshRoleTakTracker => 'TAK tracker (vehicle or beacon)';

  @override
  String get meshRoleHint =>
      'The radio restarts after a role change. TAK roles also write your team color and role to the radio.';

  @override
  String get meshReportInterval => 'Position broadcast interval';

  @override
  String meshIntervalSeconds(int count) {
    return '$count s';
  }

  @override
  String meshIntervalMinutes(int count) {
    return '$count min';
  }

  @override
  String get meshReportHint =>
      'Shorter intervals use more airtime and battery.';

  @override
  String meshPreset(String preset) {
    return 'Modem preset: $preset';
  }

  @override
  String meshChannel(String name) {
    return 'Channel: $name';
  }

  @override
  String get meshChannelDefault => '(default)';

  @override
  String get meshPublicKeyWarning =>
      'This channel uses the public default key: anyone on the channel can read your position and messages.';

  @override
  String get meshJoinChannel => 'Join channel';

  @override
  String get meshScanQr => 'Scan QR code';

  @override
  String get meshQrFromImage => 'Read QR code from image';

  @override
  String get meshPasteUrl => 'Paste channel link';

  @override
  String get meshNoQr => 'No QR code found in the image.';

  @override
  String get meshJoinConfirmTitle => 'Join this channel?';

  @override
  String get meshJoinReplace => 'Replace';

  @override
  String get meshJoinAdd => 'Add as secondary';

  @override
  String meshJoinLoraWarning(String region, String preset) {
    return 'Replace also sets the radio\'s LoRa settings to $region $preset; without them you cannot hear this group.';
  }

  @override
  String get meshWritten =>
      'Written to the radio. It may restart and reconnect.';

  @override
  String get meshShareChannel => 'Share channel';

  @override
  String get meshShareHint =>
      'The link contains the channel key. Only show it to your team and avoid photos of the screen.';

  @override
  String get meshCopy => 'Copy link';

  @override
  String get meshCopied => 'Copied';

  @override
  String get meshSetName => 'Set radio name to my callsign';

  @override
  String meshNodes(int count) {
    return 'Mesh nodes ($count)';
  }

  @override
  String meshHops(int count) {
    return '$count hop(s)';
  }

  @override
  String meshUndecodable(int count) {
    return 'Received $count TAK packet(s) that could not be read';
  }

  @override
  String get errMeshNotReady => 'The radio is not connected yet.';

  @override
  String get errMeshChannelUrlInvalid => 'Not a valid Meshtastic channel link.';

  @override
  String get errMeshNoFreeChannel =>
      'The radio has no free channel slot. Use Replace instead.';

  @override
  String get errMeshTooLarge =>
      'Too long for one mesh message (limit 200 bytes).';

  @override
  String get errBleOff => 'Bluetooth is off.';

  @override
  String get errBleUnsupported => 'This device does not support Bluetooth LE.';

  @override
  String get errBlePermissionDenied => 'Bluetooth permission was denied.';

  @override
  String get errBleConnectFailed =>
      'Could not connect to the radio. Make sure no other app is connected to it.';

  @override
  String get errBleConnectionLost => 'Lost the connection to the radio.';

  @override
  String get errBleScanFailed => 'Bluetooth scan failed.';

  @override
  String errMeshGeneric(String code) {
    return 'Mesh error: $code';
  }

  @override
  String get navigation => 'Navigation';

  @override
  String get navHere => 'Navigate here';

  @override
  String get navModeDrive => 'Drive';

  @override
  String get navModeWalk => 'Walk';

  @override
  String get navPlanning => 'Finding a route…';

  @override
  String get navStart => 'Start';

  @override
  String get navStop => 'End';

  @override
  String get navClose => 'Close';

  @override
  String get navArrivedTitle => 'You have arrived';

  @override
  String navSummary(String distance, String duration) {
    return '$distance · $duration';
  }

  @override
  String navEta(String time) {
    return 'ETA $time';
  }

  @override
  String get navSourceOffline => 'Offline road data';

  @override
  String get navSourceOnline => 'Online route';

  @override
  String get navSharing => 'Shared with team';

  @override
  String get navShareToggle => 'Share route and ETA with team';

  @override
  String get navShareHint =>
      'Sent over TAK Server and Mesh; ATAK users see it as a route.';

  @override
  String get navAutoRemove => 'Remove from team maps on arrival or when ended';

  @override
  String get navArriveRadius => 'Arrival distance';

  @override
  String get navVoice => 'Voice guidance';

  @override
  String get navOfflineOnly => 'Offline routing only';

  @override
  String get navOfflineOnlyHint =>
      'Never use the online routing service, even when no offline road data covers the route.';

  @override
  String get navLongPressHint =>
      'Tip: long-press anywhere on the map to navigate there or drop a marker.';

  @override
  String get navRerouted => 'Rerouting';

  @override
  String get navArrived => 'You have arrived';

  @override
  String get navActionDepart => 'head out';

  @override
  String get navActionArrive => 'arrive at destination';

  @override
  String navActionRoundabout(int exit) {
    return 'at the roundabout, take exit $exit';
  }

  @override
  String get navActionRampOn => 'take the ramp';

  @override
  String get navActionRampOff => 'take the exit';

  @override
  String get navActionMerge => 'merge';

  @override
  String get navActionKeepLeft => 'keep left';

  @override
  String get navActionKeepRight => 'keep right';

  @override
  String get navActionContinue => 'continue straight';

  @override
  String get navActionSlightLeft => 'bear left';

  @override
  String get navActionLeft => 'turn left';

  @override
  String get navActionSharpLeft => 'turn sharp left';

  @override
  String get navActionSlightRight => 'bear right';

  @override
  String get navActionRight => 'turn right';

  @override
  String get navActionSharpRight => 'turn sharp right';

  @override
  String get navActionUTurn => 'make a U-turn';

  @override
  String navOnto(String action, String road) {
    return '$action onto $road';
  }

  @override
  String navInDistance(String distance, String instruction) {
    return 'in $distance, $instruction';
  }

  @override
  String distanceMeters(int meters) {
    return '$meters m';
  }

  @override
  String distanceKm(String km) {
    return '$km km';
  }

  @override
  String durationMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String teamRouteInfo(String name, String time, String distance) {
    return '$name: ETA $time, $distance left';
  }

  @override
  String teamRouteNoProgress(String name) {
    return '$name (route)';
  }

  @override
  String get routingData => 'Offline road data';

  @override
  String get routingDataHint =>
      'Road data on the phone lets you plan drive and walk routes without internet.';

  @override
  String get routingDownloadView => 'Download roads for current map view';

  @override
  String get routingImportPbf => 'Import .osm.pbf file';

  @override
  String get routingImportPbfHint =>
      'For fully offline use: a PBF file you already have is cut to the current map view.';

  @override
  String get routingAreaName => 'Area name';

  @override
  String routingDefaultName(String date) {
    return 'Roads $date';
  }

  @override
  String get routingPhaseIndex => 'Finding download region…';

  @override
  String routingPhaseDownload(String source) {
    return 'Downloading $source road data…';
  }

  @override
  String get routingPhaseWays => 'Reading roads…';

  @override
  String get routingPhaseNodes => 'Reading coordinates…';

  @override
  String get routingPhaseBuild => 'Building route data…';

  @override
  String routingAreaInfo(String size, String source) {
    return '$size · $source';
  }

  @override
  String get routingNoAreas => 'No offline road data yet.';

  @override
  String get routingDownloadNote =>
      'The phone downloads the whole region that contains the view (for example, a whole country, a few hundred MB), keeps only the view\'s roads and deletes the rest. Use Wi-Fi.';

  @override
  String routingDeleteConfirm(String name) {
    return 'Delete road data \"$name\"?';
  }

  @override
  String get bgNotificationNav => 'Navigating: following your route.';

  @override
  String get errRouteNoLocation =>
      'Your location is not available. Turn on location and try again.';

  @override
  String get errRouteNoData =>
      'No offline road data covers this route. Download road data or turn off \"Offline routing only\".';

  @override
  String get errRouteNoRoadNear => 'No road near the start or destination.';

  @override
  String get errRouteNotFound => 'No route found between these points.';

  @override
  String get errRouteOnlineFailed => 'Cannot reach the online routing service.';

  @override
  String get errRouteOnlineNoRoute =>
      'The online routing service found no route.';

  @override
  String get errRouteOnlineInvalid =>
      'The online routing service returned invalid data.';

  @override
  String get errRouteAreaTooLarge =>
      'Area too large (at most 3° × 3°). Zoom in and try again.';

  @override
  String get errRouteEmptyArea => 'No roads in this area.';

  @override
  String get errRouteNoRegion => 'No downloadable region covers this area.';

  @override
  String get errRouteDownloadFailed =>
      'Download failed. Check the connection and try again.';

  @override
  String get errRouteCancelled => 'Cancelled.';

  @override
  String get errRoutePbfInvalid => 'Not a valid .osm.pbf file.';

  @override
  String get errRouteDataInvalid =>
      'The road data file is damaged. Delete it and download again.';

  @override
  String get errRouteIo => 'Cannot read or write road data on this device.';

  @override
  String errRouteGeneric(String code) {
    return 'Routing error ($code)';
  }

  @override
  String get aboutAndUpdates => 'About & updates';

  @override
  String updVersion(String version) {
    return 'Version $version';
  }

  @override
  String get updVersionUnknown => 'Version unknown';

  @override
  String get updCheckNow => 'Check for updates';

  @override
  String get updChecking => 'Checking for updates…';

  @override
  String get updUpToDate => 'You have the latest version.';

  @override
  String get updAvailableTitle => 'Update available';

  @override
  String updAvailable(String version, String current) {
    return 'NexTAK $version is available (you have $current).';
  }

  @override
  String get updDownloadInstall => 'Download and install';

  @override
  String get updLater => 'Later';

  @override
  String updDownloading(String percent) {
    return 'Downloading… $percent%';
  }

  @override
  String get updDownloadingUnknown => 'Downloading…';

  @override
  String get updInstall => 'Install';

  @override
  String get updInstalling =>
      'Follow the Android installer to finish. NexTAK restarts after the update.';

  @override
  String get updNeedsPermission =>
      'Allow NexTAK to install apps in the screen that opened, then come back and tap Install.';

  @override
  String get updAutoCheck => 'Check for updates when the app starts';

  @override
  String get updAutoCheckHint =>
      'Uses one small request to GitHub. Failures while offline are ignored.';

  @override
  String updLastChecked(String time) {
    return 'Last checked $time';
  }

  @override
  String get updReleaseNotes => 'What\'s new';

  @override
  String updSource(String url) {
    return 'Updates and source code: $url';
  }

  @override
  String updUnsupported(String url) {
    return 'In-app updates are only available on Android. Get new versions from $url.';
  }

  @override
  String get updLicenses => 'Open source licenses';

  @override
  String get updErrNetwork =>
      'Cannot reach GitHub. Check the connection and try again.';

  @override
  String get updErrNoRelease => 'No release has been published yet.';

  @override
  String updErrNoCompatibleBuild(String version) {
    return 'Version $version has no build for this device.';
  }

  @override
  String get updErrNoChecksum =>
      'This release has no checksum, so it will not be installed.';

  @override
  String get updErrDownload =>
      'Download failed. Check the connection and try again.';

  @override
  String get updErrHashMismatch =>
      'The downloaded file is damaged or was altered. It was deleted; try again.';

  @override
  String get updErrNotApk => 'The downloaded file is not a valid NexTAK app.';

  @override
  String get updErrWrongPackage =>
      'The downloaded file is a different app. It was not installed.';

  @override
  String get updErrNotNewer =>
      'The downloaded version is not newer than the installed one.';

  @override
  String updErrSignatureMismatch(String url) {
    return 'This copy of NexTAK was not signed with the release key (for example a test build), so Android cannot update it. Uninstall NexTAK once, then install the latest version from $url. Settings and imported files are lost.';
  }

  @override
  String get updErrInstallFailed => 'Cannot open the Android installer.';

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'Follow system';

  @override
  String languageSystemCurrent(String language) {
    return 'Follow system (now: $language)';
  }

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTraditionalChinese => '繁體中文';

  @override
  String get languageNote =>
      'Outgoing reports and messages to other TAK apps always use standard English abbreviations, whatever language you pick here.';

  @override
  String get errCotXml => 'The CoT message is not valid XML.';

  @override
  String get errCotMissingEvent => 'The CoT message has no <event> element.';

  @override
  String get errCotMissingAttribute =>
      'The CoT message is missing a required field.';

  @override
  String get errCotMissingPoint => 'The CoT message has no position (<point>).';

  @override
  String get errCotInvalidValue => 'The CoT message has an invalid value.';

  @override
  String errCotGeneric(String code) {
    return 'CoT error: $code';
  }

  @override
  String get takTeam => 'Team color';

  @override
  String get takRole => 'Role';

  @override
  String get takTeamHint =>
      'Shown to teammates in TAK apps and over Mesh. Use the same color as your team.';

  @override
  String get teamWhite => 'White';

  @override
  String get teamYellow => 'Yellow';

  @override
  String get teamOrange => 'Orange';

  @override
  String get teamMagenta => 'Magenta';

  @override
  String get teamRed => 'Red';

  @override
  String get teamMaroon => 'Maroon';

  @override
  String get teamPurple => 'Purple';

  @override
  String get teamDarkBlue => 'Dark Blue';

  @override
  String get teamBlue => 'Blue';

  @override
  String get teamCyan => 'Cyan';

  @override
  String get teamTeal => 'Teal';

  @override
  String get teamGreen => 'Green';

  @override
  String get teamDarkGreen => 'Dark Green';

  @override
  String get teamBrown => 'Brown';

  @override
  String get roleTeamMember => 'Team Member';

  @override
  String get roleTeamLead => 'Team Lead';

  @override
  String get roleHq => 'HQ';

  @override
  String get roleSniper => 'Sniper';

  @override
  String get roleMedic => 'Medic';

  @override
  String get roleForwardObserver => 'Forward Observer';

  @override
  String get roleRto => 'RTO (radio operator)';

  @override
  String get roleK9 => 'K9';

  @override
  String unitTeamRole(String team, String role) {
    return '$team · $role';
  }

  @override
  String get markerAddHere => 'Add marker here';

  @override
  String get markerNew => 'New marker';

  @override
  String get markerEdit => 'Edit marker';

  @override
  String get markerName => 'Name';

  @override
  String get markerRemarks => 'Remarks';

  @override
  String get markerSave => 'Save';

  @override
  String get markerFriendly => 'Friendly';

  @override
  String get markerHostile => 'Hostile';

  @override
  String get markerNeutral => 'Neutral';

  @override
  String get markerUnknown => 'Unknown';

  @override
  String markerDeleteConfirm(String name) {
    return 'Delete $name? It is also removed from teammates\' maps.';
  }

  @override
  String markerBy(String callsign) {
    return 'Placed by $callsign';
  }

  @override
  String get markerShared => 'Shared with connected teammates';

  @override
  String get markerLocalOnly =>
      'Saved on this phone; shared when you connect to a TAK Server or radio';

  @override
  String get navHereDrive => 'Drive here';

  @override
  String get navHereWalk => 'Walk here';

  @override
  String get exercise => 'Exercise';

  @override
  String get exerciseCreate => 'Create exercise (I\'m the referee)';

  @override
  String get exerciseJoin => 'Scan to join an exercise';

  @override
  String get exerciseName => 'Exercise name';

  @override
  String get exerciseReviveTime => 'Revive time';

  @override
  String get exerciseBleedOut => 'Downed becomes KIA after';

  @override
  String get exerciseBleedOutOff => 'Never';

  @override
  String get exerciseCreateHint =>
      'Revive and KIA times apply to everyone. Only this device can make referee calls.';

  @override
  String get exerciseJoinQr => 'Join QR code';

  @override
  String get exerciseJoinQrHint =>
      'Players scan this to join. Scanning it does not give referee rights.';

  @override
  String get exerciseYouAreReferee => 'You are the referee';

  @override
  String exerciseSettingsSummary(String revive, String bleed) {
    return 'Revive $revive · KIA $bleed';
  }

  @override
  String exerciseMyState(String state) {
    return 'My status: $state';
  }

  @override
  String get casualtyAlive => 'Active';

  @override
  String get casualtyDowned => 'Downed';

  @override
  String get casualtyReviving => 'Being revived';

  @override
  String get casualtyKia => 'KIA';

  @override
  String get exerciseMarkDowned => 'I\'m down';

  @override
  String get exerciseMarkDownedConfirm =>
      'Mark yourself as downed? Only a teammate scanning your QR code or the referee can bring you back.';

  @override
  String get exerciseScanRevive => 'Scan to revive a teammate';

  @override
  String exerciseReviveStarted(String time) {
    return 'Revive started: $time';
  }

  @override
  String get exerciseScanInvalid => 'This is not a NexTAK revive QR code.';

  @override
  String get exerciseScanOther => 'This teammate is in another exercise.';

  @override
  String get exerciseScanSelf => 'You cannot revive yourself.';

  @override
  String get exerciseScanNotAlive => 'You must be active to revive others.';

  @override
  String get exerciseNotJoined => 'Join an exercise first.';

  @override
  String get exerciseJoinInvalid => 'This is not a NexTAK exercise QR code.';

  @override
  String get exerciseLeave => 'Leave exercise';

  @override
  String get exerciseLeaveConfirm =>
      'Leave the exercise? Your exercise status on this device is cleared.';

  @override
  String get exercisePlayers => 'Players';

  @override
  String get exerciseRefDown => 'Mark downed';

  @override
  String get exerciseRefKia => 'Mark KIA';

  @override
  String get exerciseRefRestore => 'Restore';

  @override
  String get exerciseLog => 'Log';

  @override
  String get exerciseLogRevive => 'revive scan';

  @override
  String get exerciseDownedTitle => 'You are down';

  @override
  String exerciseDownedHint(String time) {
    return 'Ask a teammate to scan this QR code. You are active again $time after the scan.';
  }

  @override
  String exerciseBleedOutIn(String time) {
    return 'KIA in $time';
  }

  @override
  String exerciseRevivingIn(String time) {
    return 'Active again in $time';
  }

  @override
  String get exerciseKiaHint => 'Only the referee can bring you back.';

  @override
  String exerciseRescuing(String name, String time) {
    return 'Reviving $name: $time left';
  }

  @override
  String durationSeconds(int count) {
    return '$count s';
  }

  @override
  String get exerciseMe => 'Me';

  @override
  String get navLinks => 'Links';

  @override
  String get navMore => 'More';

  @override
  String get markAtCrosshair => 'Mark';

  @override
  String get locateMe => 'My location';

  @override
  String get view3d =>
      '3D view (buildings show on OpenFreeMap Liberty; two-finger drag also tilts)';

  @override
  String get view2d => 'Flat view';

  @override
  String get locationUnavailable =>
      'No location fix yet. Check that location is on and allowed.';

  @override
  String get devTools => 'Developer tools';

  @override
  String get devToolsNote =>
      'Self-tests for troubleshooting. Not needed for normal use.';

  @override
  String get settingsLinks => 'Links';

  @override
  String get settingsMap => 'Map';

  @override
  String get updateAvailableShort => 'Update available';

  @override
  String get meshNeedsRegionShort => 'Connected, region not set';

  @override
  String get linksNote =>
      'TAK Server and Mesh can run at the same time. Teammates from both appear on the same map.';

  @override
  String get navCenterDrive => 'Drive to crosshair';

  @override
  String get navCenterWalk => 'Walk to crosshair';

  @override
  String get navToMarker => 'Go to my marker';

  @override
  String get navSettingsAndData => 'Navigation settings and offline roads';

  @override
  String get emergency => 'Emergency';

  @override
  String get emergencyAlert911 => '911 alert';

  @override
  String get emergencyInContact => 'In contact';

  @override
  String get emergencyRingTheBell => 'Ring the bell';

  @override
  String get emergencyGeofence => 'Geofence breached';

  @override
  String get emergencyCustom => 'Emergency';

  @override
  String get emergencyHint =>
      'Press and hold to send. The alert repeats every 30 s with your position until you cancel it. ATAK teammates see it too.';

  @override
  String emergencyActive(String kind) {
    return 'Sending: $kind';
  }

  @override
  String get emergencyCancel => 'Cancel alert';

  @override
  String get emergencyIncoming => 'Teammate alerts';

  @override
  String emergencyFrom(String callsign, String kind) {
    return '$callsign: $kind';
  }

  @override
  String get emergencyNoLink =>
      'Not connected. The alert is sent as soon as TAK Server or Mesh connects.';

  @override
  String get emergencyDismiss => 'Dismiss';

  @override
  String get emergencyNone => 'No alerts.';

  @override
  String get emergencyNotDelivered =>
      'The alert reached no network. Mesh needs a TAK (V2) network; check the link.';

  @override
  String get emergencyNoPosition => 'Position unknown';

  @override
  String get missionTitle => 'Mission';

  @override
  String get missionNotStarted => 'Not started yet';

  @override
  String missionRunning(String remaining) {
    return 'Running · $remaining left';
  }

  @override
  String get missionEnded => 'Ended';

  @override
  String get missionFree =>
      'No time limit (the referee has not started a mission)';

  @override
  String get missionScan => 'Scan objective';

  @override
  String get missionScores => 'Scores';

  @override
  String missionClaimLine(String name, String who, int points) {
    return '$name: $who (+$points)';
  }

  @override
  String get missionStart => 'Start mission';

  @override
  String get missionEnd => 'End mission';

  @override
  String get missionLimit => 'Time limit';

  @override
  String get missionObjectives =>
      'Objectives (print the QR codes and place them)';

  @override
  String get missionAddObjective => 'Add objective';

  @override
  String get missionObjectiveName =>
      'Name (e.g. classified documents, capture the VIP)';

  @override
  String get missionPoints => 'Points';

  @override
  String get missionObjectiveQrHint =>
      'Print this QR code or show it at the objective (or give it to the person to be captured). Players scan it to claim the objective.';

  @override
  String get missionRemove => 'Remove from list';

  @override
  String missionClaimed(String name, int points) {
    return 'Claimed $name (+$points)';
  }

  @override
  String get missionForged => 'Not a valid objective for this exercise';

  @override
  String get missionNotStartedYet => 'The mission has not started';

  @override
  String get missionAlreadyEnded => 'The mission has ended';

  @override
  String get missionAlreadyTaken => 'This objective has already been claimed';

  @override
  String missionLogClaim(String name) {
    return 'claimed $name';
  }

  @override
  String get missionLogUpdate => 'mission time updated';

  @override
  String get missionNoClaims => 'No objective claimed yet';

  @override
  String get missionClaimSent => 'Sent. Waiting for the referee to confirm.';

  @override
  String missionPending(int count) {
    return '$count claim(s) waiting for the referee';
  }

  @override
  String missionLogApply(String name) {
    return 'requested $name';
  }

  @override
  String get importMapText => 'Import from link or text';

  @override
  String get importMapTextSubtitle =>
      'Paste a link to a map source / map package, or the XML itself';

  @override
  String get importMapTextHint => 'https://… or <customMapSource>…';

  @override
  String get importMapQr => 'Scan map source QR';

  @override
  String get importMapQrSubtitle =>
      'From a teammate\'s NexTAK, or a QR with a link';

  @override
  String get shareMapSource => 'Share map source';

  @override
  String get shareMapSourceHint =>
      'Teammates scan this in Base maps → Scan map source QR.';

  @override
  String get shareMapSourceTooLong =>
      'This source is too long for a QR code. Copy the XML and send it instead.';

  @override
  String get copyXml => 'Copy XML';

  @override
  String get close => 'Close';

  @override
  String get errMapUrlFailed => 'Could not download from this link';

  @override
  String get errMapUrlTooLarge => 'The file at this link is too large';

  @override
  String get wipeTitle => 'Wipe local data';

  @override
  String get wipeSubtitle =>
      'Lost or handing over this phone: erase credentials and data';

  @override
  String get wipeIntro =>
      'Erases everything NexTAK keeps on this phone, then closes the app:';

  @override
  String get wipeItemTak => 'TAK Server settings, certificates and passwords';

  @override
  String get wipeItemMesh => 'Mesh radio settings and paired radio';

  @override
  String get wipeItemData =>
      'Markers, exercise, emergency and navigation data, language and update settings';

  @override
  String get wipeItemIdentity =>
      'Your device ID and callsign (teammates will see a new device next time)';

  @override
  String get wipeIncludeMaps => 'Also delete maps and road data';

  @override
  String get wipeIncludeMapsHint =>
      'Imported maps, offline map areas and offline road data. Leave off to keep them for the next user.';

  @override
  String get wipeNote =>
      'Chat history is not stored on the phone. Data already sent to the TAK Server or teammates cannot be recalled. Remove the phone\'s Bluetooth pairing with the radio in system settings.';

  @override
  String get wipeStart => 'Wipe and close app';

  @override
  String get wipeRunning => 'Wiping…';

  @override
  String get wipeConfirmTitle => 'Wipe local data?';

  @override
  String get wipeConfirmKeepMaps =>
      'Credentials, passwords and all NexTAK data will be erased. Maps are kept. This cannot be undone.';

  @override
  String get wipeConfirmAll =>
      'Credentials, passwords, maps and all NexTAK data will be erased. This cannot be undone.';

  @override
  String get wipeContinue => 'Continue';

  @override
  String get wipeFinalTitle => 'Final confirmation';

  @override
  String get wipeFinalBody =>
      'Press and hold the button to wipe. The app closes when done.';

  @override
  String get wipeHold => 'Hold to wipe';

  @override
  String get keepStaleTitle => 'Keep stale units';

  @override
  String get keepStaleHint =>
      'Units that stop updating fade out, then are removed after this time';

  @override
  String durationHours(int n) {
    return '$n h';
  }

  @override
  String unitUpdatedAgo(int minutes) {
    return 'Updated $minutes min ago';
  }

  @override
  String unitStale(int minutes) {
    return 'Stale (last update $minutes min ago)';
  }

  @override
  String get coordDegrees => 'Decimal degrees';

  @override
  String get coordDegreesMinutes => 'Degrees, decimal minutes';

  @override
  String get coordDegreesMinutesSeconds => 'Degrees, minutes, seconds';

  @override
  String get coordTwd97 => 'TWD97 (TM2)';

  @override
  String get coordFormat => 'Coordinate format';

  @override
  String get coordNotAvailable => 'Not available at this location';

  @override
  String get crosshairCoordinates =>
      'Crosshair coordinates (tap a row to display it)';

  @override
  String get gotoCoordinate => 'Go to coordinate';

  @override
  String get gotoCoordinateHint => 'Lat/lon, MGRS, UTM or TWD97';

  @override
  String get gotoCoordinateInvalid => 'Not a recognised coordinate';

  @override
  String get gotoAction => 'Go';

  @override
  String get markHere => 'Mark here';

  @override
  String get copy => 'Copy';

  @override
  String get copied => 'Copied';

  @override
  String get tracks => 'Tracks';

  @override
  String get tracksShowOnMap => 'Show tracks on map';

  @override
  String get tracksRetention => 'Keep tracks for';

  @override
  String get tracksRetentionHint =>
      'Your own track is kept across restarts; teammates\' tracks only while the app runs';

  @override
  String get tracksEmpty =>
      'No tracks yet. Your track is recorded while location is on; teammates\' tracks while connected.';

  @override
  String get trackMine => 'My track';

  @override
  String trackSummary(String km, int points) {
    return '$km km · $points points';
  }

  @override
  String get trackExport => 'Export GPX';

  @override
  String get trackClear => 'Clear track';

  @override
  String get trackExported => 'Track exported';

  @override
  String get trackExportFailed => 'Could not export the track';

  @override
  String get measureFromHere => 'Measure distance and bearing from here';

  @override
  String measureInfo(String distance, String bearing, String eta) {
    return '$distance · $bearing · walk $eta';
  }

  @override
  String get measurePin => 'Pin';

  @override
  String get measureRemove => 'Remove';

  @override
  String get houndStart => 'Track';

  @override
  String get houndStop => 'Stop';

  @override
  String houndLost(String name) {
    return '$name: position lost';
  }

  @override
  String houndNoFix(String name) {
    return '$name: no own position';
  }

  @override
  String houndArrived(String name) {
    return 'Arrived near $name';
  }

  @override
  String get geofence => 'Geofence';

  @override
  String get geofences => 'Geofences';

  @override
  String get geofenceHowTo =>
      'Long-press the map to create a circular geofence there, or draw a polygon point by point with the crosshair. You are alerted when you (or teammates) enter or leave.';

  @override
  String geofenceDefaultName(int n) {
    return 'Geofence $n';
  }

  @override
  String get fenceName => 'Name';

  @override
  String get fenceRadius => 'Radius';

  @override
  String get fenceTrigger => 'Alert when';

  @override
  String get fenceTriggerEnter => 'Entering';

  @override
  String get fenceTriggerExit => 'Leaving';

  @override
  String get fenceTriggerBoth => 'Entering or leaving';

  @override
  String get fenceMonitor => 'Watch';

  @override
  String get fenceMonitorSelf => 'Only me';

  @override
  String get fenceMonitorEveryone => 'Me and teammates';

  @override
  String get fenceNotifyTeam => 'Alert teammates';

  @override
  String get fenceNotifyTeamHint =>
      'When you trigger it, teammates (NexTAK and ATAK) get a geofence alert';

  @override
  String fenceCircle(String radius) {
    return 'Circle $radius';
  }

  @override
  String fencePolygon(int n) {
    return 'Polygon, $n points';
  }

  @override
  String get fenceCircleHere => 'Create circular geofence here';

  @override
  String get fencePolygonHere => 'Draw polygon geofence from here';

  @override
  String fenceDraft(int n) {
    return 'Geofence: $n points. Move the crosshair and add points.';
  }

  @override
  String get fenceAddPoint => 'Add point';

  @override
  String get fenceFinish => 'Done';

  @override
  String get fenceYou => 'You';

  @override
  String fenceEntered(String who, String fence) {
    return '$who entered $fence';
  }

  @override
  String fenceExited(String who, String fence) {
    return '$who left $fence';
  }

  @override
  String get save => 'Save';

  @override
  String get edit => 'Edit';

  @override
  String get dataPackage => 'Data package';

  @override
  String get dataPackageHint =>
      'Bundle markers and drawings into a TAK-compatible ZIP to hand to ATAK or teammates, or import one you received.';

  @override
  String get dataPackageImport => 'Import data package';

  @override
  String get dataPackageName => 'Package name';

  @override
  String get dataPackageNoMarkers =>
      'No markers or drawings yet. Long-press the map to add one.';

  @override
  String get dataPackageExport => 'Export selected';

  @override
  String dataPackageExported(int count) {
    return 'Exported $count items';
  }

  @override
  String get dataPackageExportFailed => 'Could not create the data package';

  @override
  String dataPackageNothing(int skipped) {
    return 'No markers or drawings found in this package ($skipped items not supported)';
  }

  @override
  String dataPackageImportConfirm(int markers, int skipped) {
    return 'Import $markers items? $skipped items are not supported and will be skipped.';
  }

  @override
  String get importAction => 'Import';

  @override
  String dataPackageImported(int count) {
    return 'Imported $count items';
  }

  @override
  String get dataPackageImportFailed => 'Not a readable data package';

  @override
  String get photoMarker => 'Photo marker';

  @override
  String get photoTake => 'Take a photo';

  @override
  String get photoChoose => 'Choose from gallery';

  @override
  String get photoFailed =>
      'Could not get the photo. Check camera and photo permissions.';

  @override
  String get photoAtExif => 'Placed at the photo\'s location';

  @override
  String get photoAtMe => 'The photo has no location; placed at your position';

  @override
  String get photoAtCrosshair =>
      'The photo has no location; placed at the crosshair';

  @override
  String get markerPhotoAdd => 'Add photo';

  @override
  String get markerPhotoReplace => 'Replace photo';

  @override
  String get markerPhotoRemove => 'Remove photo';

  @override
  String get markerPhotoRemoveConfirm =>
      'Remove this photo from the marker? The marker stays.';

  @override
  String get casualty => 'Casualty report';

  @override
  String get casualtyMine => 'My casualties';

  @override
  String get casualtyReceived => 'Received';

  @override
  String get casualtyNew => 'Add casualty';

  @override
  String get casualtyAddHere => 'Add casualty here';

  @override
  String get casualtyEmpty =>
      'No casualties. Tap + to add one; only the evacuation category and litter/ambulatory are required.';

  @override
  String get casualtyReceivedEmpty =>
      'No casualty reports received. MIST and 9-Line messages from TAK chat or Mesh appear here.';

  @override
  String casualtyNumber(int n) {
    return 'Casualty $n';
  }

  @override
  String get casualtyNotSent => 'Not sent';

  @override
  String casualtySentAt(String time) {
    return 'Sent $time';
  }

  @override
  String get casualtySend => 'Send';

  @override
  String get casualtySent =>
      'Sent over TAK chat and Mesh (whichever is connected)';

  @override
  String get casualtyNoLink =>
      'Not connected to a TAK Server or Mesh radio. Saved on this phone.';

  @override
  String get casualtyIncomplete =>
      'Choose the evacuation category and litter/ambulatory first.';

  @override
  String get casualtyTooLong =>
      'Too long for one Mesh message. Remove some injuries or treatments.';

  @override
  String get casualtyDeleteConfirm =>
      'Delete this casualty? This does not notify anyone.';

  @override
  String get casualtyPrecedenceTitle => 'Evacuation category';

  @override
  String get casualtyTransportTitle => 'Litter or ambulatory';

  @override
  String get casualtyMechanismTitle => 'M · Mechanism';

  @override
  String get casualtyInjuriesTitle => 'I · Injuries';

  @override
  String get casualtySignsTitle => 'S · Signs';

  @override
  String get casualtyTreatmentTitle => 'T · Treatment';

  @override
  String get casualtyRemarks => 'Remarks';

  @override
  String get casualtyAddInjury => 'Add injury';

  @override
  String get casualtyEditInjury => 'Injury';

  @override
  String get casualtySide => 'Side';

  @override
  String get casualtyLeft => 'Left';

  @override
  String get casualtyRight => 'Right';

  @override
  String get casualtyRegionTitle => 'Body region';

  @override
  String get casualtyInjuryKindTitle => 'Wound';

  @override
  String get casualtyOther => 'Other';

  @override
  String get casualtyOtherHint => 'Short text in English';

  @override
  String get casualtyAvpuTitle => 'Consciousness (AVPU)';

  @override
  String get casualtyBreathingTitle => 'Breathing';

  @override
  String get casualtyRadialTitle => 'Radial pulse';

  @override
  String get casualtyRadialYes => 'Present';

  @override
  String get casualtyRadialNo => 'Absent';

  @override
  String get casualtyRr => 'Resp. rate /min';

  @override
  String get casualtyHr => 'Pulse /min';

  @override
  String get casualtyTqSite => 'Tourniquet site';

  @override
  String casualtyTqTime(String time) {
    return 'Applied $time';
  }

  @override
  String get casualtyNone => 'None';

  @override
  String casualtyFrom(String callsign) {
    return 'From $callsign';
  }

  @override
  String get casualtyRaw => 'Original text';

  @override
  String casualtyMist(int seq, int total) {
    return 'MIST $seq/$total';
  }

  @override
  String get nineLine => '9-Line MEDEVAC';

  @override
  String get nineLineSendFirst => 'Send lines 1–5';

  @override
  String get nineLineCancel => 'Cancel request';

  @override
  String get nineLineCancelConfirm =>
      'Send a cancel for this 9-Line to everyone?';

  @override
  String get nineLineCancelled => 'Cancel sent';

  @override
  String nineLineCreated(String time) {
    return 'Request time $time';
  }

  @override
  String nineLineLine(int n) {
    return 'Line $n';
  }

  @override
  String get nineLine1 => 'Pickup location (MGRS)';

  @override
  String get nineLine1Here => 'Use my position';

  @override
  String get nineLine2Freq => 'Frequency';

  @override
  String get nineLine2Call => 'Call sign';

  @override
  String get nineLine3 => 'Patients by category';

  @override
  String get nineLine4 => 'Special equipment';

  @override
  String get nineLine5 => 'Litter / ambulatory';

  @override
  String get nineLine6War => 'Security at pickup';

  @override
  String get nineLine6Peace => 'Number and type of wound';

  @override
  String get nineLine7 => 'Pickup marking';

  @override
  String get nineLine8 => 'Patient nationality and status';

  @override
  String get nineLine9War => 'CBRN contamination';

  @override
  String get nineLine9Peace => 'Terrain and obstacles';

  @override
  String get nineLineCounted => 'From your casualty list';

  @override
  String get casualtySettings => 'Casualty report settings';

  @override
  String get casualtyZulu => 'Send times in Zulu (UTC)';

  @override
  String get casualtyZuluHint =>
      'Off: local time zone letter (for example H for UTC+8). Zones that are not whole hours always use Z.';

  @override
  String get casualtyPeacetime => 'Peacetime 9-Line';

  @override
  String get casualtyPeacetimeHint =>
      'Lines 6 and 9 become wound type and terrain text instead of security and CBRN.';

  @override
  String get casualtyDefaultFreq => 'Default frequency (line 2)';

  @override
  String get casualtyDefaultCall => 'Default call sign (line 2)';

  @override
  String casualtyPrecedence(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'urgent': 'Urgent',
      'urgentSurgical': 'Urgent surgical',
      'priority': 'Priority',
      'routine': 'Routine',
      'convenience': 'Convenience',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyTransport(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'litter': 'Litter',
      'ambulatory': 'Ambulatory',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyMechanism(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'GSW': 'Gunshot',
      'BLAST': 'Blast',
      'FRAG': 'Fragment',
      'MVC': 'Vehicle crash',
      'FALL': 'Fall',
      'BURN': 'Burn',
      'BLUNT': 'Blunt',
      'STAB': 'Stab',
      'CRUSH': 'Crush',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyRegion(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'HEAD': 'Head',
      'FACE': 'Face',
      'NECK': 'Neck',
      'CHEST': 'Chest',
      'ABD': 'Abdomen',
      'PELV': 'Pelvis',
      'UARM': 'Upper arm',
      'FARM': 'Forearm',
      'HAND': 'Hand',
      'THIGH': 'Thigh',
      'LEG': 'Lower leg',
      'FOOT': 'Foot',
      'UBACK': 'Upper back',
      'LBACK': 'Lower back',
      'BUTT': 'Buttock',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyInjury(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'BLEED': 'Bleeding',
      'GSW': 'Gunshot',
      'AMP': 'Amputation',
      'FX': 'Fracture',
      'BURN': 'Burn',
      'LAC': 'Laceration',
      'PEN': 'Penetrating',
      'CONT': 'Contusion',
      'PAIN': 'Pain',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyTreatment(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'TQ': 'Tourniquet',
      'PD': 'Pressure dressing',
      'HEMO': 'Hemostatic',
      'NPA': 'NPA airway',
      'CS': 'Chest seal',
      'NDC': 'Needle decompression',
      'IVIO': 'IV / IO',
      'TXA': 'TXA',
      'PAINMED': 'Pain medication',
      'ABX': 'Antibiotics',
      'HYPO': 'Hypothermia prevention',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyAvpu(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'alert': 'Alert',
      'voice': 'Voice',
      'pain': 'Pain',
      'unresponsive': 'Unresponsive',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyBreathing(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'normal': 'Normal',
      'labored': 'Labored',
      'absent': 'None',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineEquipment(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'A': 'None',
      'B': 'Hoist',
      'C': 'Extraction',
      'D': 'Ventilator',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineSecurity(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'N': 'No enemy',
      'P': 'Possible enemy',
      'E': 'Enemy, approach with caution',
      'X': 'Armed escort required',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineMarking(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'A': 'Panels',
      'B': 'Pyrotechnic',
      'C': 'Smoke',
      'D': 'None',
      'E': 'Other',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineNationality(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'A': 'Our military',
      'B': 'Our civilian',
      'C': 'Other military',
      'D': 'Other civilian',
      'E': 'EPW / detainee',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineCbrn(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'N': 'Nuclear',
      'B': 'Biological',
      'C': 'Chemical',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String get shapes => 'Drawings';

  @override
  String get shapeDrawHere => 'Draw from here';

  @override
  String get shapeLine => 'Line';

  @override
  String get shapePolygon => 'Polygon';

  @override
  String get shapeRectangle => 'Rectangle';

  @override
  String get shapeCircle => 'Circle';

  @override
  String get shapeName => 'Name';

  @override
  String get shapeColor => 'Color';

  @override
  String get shapeFill => 'Fill (semi-transparent)';

  @override
  String shapeRadius(int m) {
    return 'radius $m m';
  }

  @override
  String shapePoints(int n) {
    return '$n points';
  }

  @override
  String get shapeMine => 'Mine';

  @override
  String get shapeTeammate => 'Teammate';

  @override
  String get shapeFromTeam => 'From teammates';

  @override
  String get shapeShowReceived => 'Show teammates\' drawings';

  @override
  String get shapesEmpty =>
      'No drawings yet. Long-press the map and choose \"Draw from here\".';

  @override
  String get shapeHideLocal => 'Remove from my map';

  @override
  String shapeDraftPoints(String kind, int n) {
    return '$kind: $n points. Move the crosshair and add points.';
  }

  @override
  String shapeDraftSize(String kind) {
    return '$kind: move the crosshair to the other corner or the edge.';
  }

  @override
  String get shapeAddPoint => 'Add point';

  @override
  String get shapeFinish => 'Done';

  @override
  String get shapeNew => 'New drawing';

  @override
  String shapeDefaultName(String kind, int n) {
    return '$kind $n';
  }

  @override
  String get shapeInvalid => 'Not enough points for this shape';

  @override
  String get rangeRings => 'Range rings';

  @override
  String get rangeRingsHere => 'Range rings from here';

  @override
  String rangeRingCount(int n) {
    return '$n rings';
  }

  @override
  String get rangeRingSpacing => 'Spacing';

  @override
  String get rangeRingBearingLines => 'Bearing lines every 45° (bullseye)';

  @override
  String get rangeRingFollowSelf => 'Center on me (follows my position)';

  @override
  String rangeRingInfo(String spacing, int n, String outer) {
    return 'Range rings: $spacing × $n (outer $outer)';
  }

  @override
  String get rangeRingRemove => 'Remove';

  @override
  String get rangeRingsClear => 'Remove all range rings';

  @override
  String get alertChannelEmergency => 'Emergency alerts';

  @override
  String get alertChannelGeofence => 'Geofence alerts';

  @override
  String get alertChannelChat => 'Chat messages';

  @override
  String alertEmergencyBody(String callsign) {
    return '$callsign needs help. Open NexTAK to see the location.';
  }

  @override
  String alertChatRoomTitle(String callsign) {
    return '$callsign in All Chat Rooms';
  }

  @override
  String alertChatMore(String title, int count) {
    return '$title ($count messages)';
  }

  @override
  String alertGeofenceBody(String callsign) {
    return '$callsign crossed a geofence. Open NexTAK to see the location.';
  }

  @override
  String get routePlans => 'Routes';

  @override
  String get routePlansEmpty =>
      'No routes yet. Long-press the map and choose \"Plan a route from here\", or import a data package that contains routes.';

  @override
  String get routePlanHere => 'Plan a route from here';

  @override
  String get routePlanName => 'Route name';

  @override
  String get routePlanNew => 'New route';

  @override
  String routePlanDefaultName(int count) {
    return 'Route $count';
  }

  @override
  String get routePlanShare => 'Share with team';

  @override
  String get routePlanShareOffline => 'Connect to a TAK Server or radio first';

  @override
  String get routePlanNavigate => 'Navigate to the end point';

  @override
  String get routePlanShowOnMap => 'Show on map';

  @override
  String routePlanPoints(int count) {
    return '$count points';
  }

  @override
  String get routePlanShared => 'Shared';

  @override
  String routePlanDraft(int count) {
    return 'Route: $count points';
  }

  @override
  String routePlanSharedToast(int count) {
    return 'Route shared over $count link(s)';
  }

  @override
  String get routePlanSaved => 'Route saved';

  @override
  String get nightMode => 'Night mode (red)';

  @override
  String get nightModeHint =>
      'Turns the whole screen dark red so it is easier on night vision and less visible';

  @override
  String get rollCall => 'Roll call';

  @override
  String get rollCallHint =>
      'Ask everyone in All Chat Rooms to report. Teammates reply with one tap; ATAK users see the message and can reply \"OK\".';

  @override
  String get rollCallStart => 'Start a roll call';

  @override
  String get rollCallOffline => 'Connect to a TAK Server or radio first';

  @override
  String get rollCallNone => 'No roll call yet.';

  @override
  String rollCallBy(String who, String time) {
    return 'Roll call by $who at $time';
  }

  @override
  String rollCallAnswered(int answered, int total) {
    return '$answered of $total replied';
  }

  @override
  String get rollCallOk => 'OK';

  @override
  String get rollCallNeedSupport => 'Need support';

  @override
  String get rollCallHurt => 'Hurt';

  @override
  String get rollCallNoReply => 'No reply';

  @override
  String rollCallIncoming(String who) {
    return '$who started a roll call';
  }

  @override
  String get rollCallReplyOk => 'Reply OK';

  @override
  String get aar => 'After-action review';

  @override
  String get aarHint =>
      'Record positions, All Chat Rooms messages and emergency alerts during an operation, then replay them on the map. Recordings stay on this phone.';

  @override
  String get aarStart => 'Start recording';

  @override
  String aarStop(String elapsed) {
    return 'Stop recording ($elapsed)';
  }

  @override
  String get aarName => 'Recording name';

  @override
  String aarDefaultName(String date) {
    return 'Operation $date';
  }

  @override
  String get aarEmpty => 'No recordings yet.';

  @override
  String get aarLoadFailed => 'Could not open this recording';

  @override
  String get aarNoEvents => 'No chat or alerts yet at this time.';

  @override
  String aarAlert(String callsign, String kind) {
    return '$callsign: $kind';
  }

  @override
  String aarAlertCancelled(String callsign) {
    return '$callsign cancelled the alert';
  }

  @override
  String get routePlanFollow => 'Follow and report checkpoints';

  @override
  String get routePlanFollowHint =>
      'Each point is a checkpoint; reaching one sends a message to All Chat Rooms';

  @override
  String get routePlanFollowStop => 'Stop following';

  @override
  String routePlanCheckpointReached(int index, String name, String reported) {
    return 'Checkpoint $index of $name reached.$reported';
  }

  @override
  String routePlanEndReached(String name, String reported) {
    return 'End of $name reached.$reported';
  }

  @override
  String get routePlanReported => ' Reported to team.';

  @override
  String get chatReceiptDelivered => 'Delivered';

  @override
  String get chatReceiptRead => 'Read';

  @override
  String get losHere => 'Line of sight from me to here';

  @override
  String get losTitle => 'Line of sight';

  @override
  String get losObserverHeight => 'My height above ground (m)';

  @override
  String get losTargetHeight => 'Target height above ground (m)';

  @override
  String get losRecalculate => 'Recalculate';

  @override
  String get losCalculating => 'Calculating…';

  @override
  String losDownloading(int done, int total) {
    return 'Downloading elevation data $done / $total';
  }

  @override
  String get losVisible => 'Visible: nothing blocks the line of sight.';

  @override
  String losBlocked(String distance) {
    return 'Blocked by terrain at $distance from you.';
  }

  @override
  String losSummary(String distance, int observer, int target, int clearance) {
    return 'Distance $distance. Ground: you $observer m, target $target m. Lowest clearance $clearance m.';
  }

  @override
  String get losNote =>
      'Elevation is about 30 m resolution and partly includes trees and buildings. Use the result as a guide only. Downloaded areas work offline.';

  @override
  String get losErrorDownload =>
      'Couldn\'t download elevation data. Connect to the internet once for this area, then try again.';

  @override
  String get losErrorTooFar => 'Too far. Line of sight works up to 50 km.';

  @override
  String get losErrorMissing => 'Elevation data for this area is missing.';

  @override
  String losErrorUnknown(String code) {
    return 'Line of sight failed ($code).';
  }

  @override
  String get losNeedFix => 'Waiting for your location.';

  @override
  String get losDownloadTitle => 'Download elevation data?';

  @override
  String losDownloadBody(int count) {
    return 'This needs $count elevation tiles from Terrain Tiles on AWS (Amazon S3). The download reveals the areas around you and the target to that server. After that, this area works offline.';
  }

  @override
  String get losDownloadOk => 'Download';

  @override
  String get losErrorTooManyTiles =>
      'This needs too much elevation data at once. Pick a closer point.';

  @override
  String get losCancelled =>
      'Not downloaded. Analyse again when you want to download this area.';

  @override
  String get viewshedHere => 'Viewshed from here';

  @override
  String get viewshedTitle => 'Viewshed';

  @override
  String get viewshedRadius => 'Radius';

  @override
  String get viewshedObserverHeight => 'Observer height above ground (m)';

  @override
  String get viewshedRun => 'Show';

  @override
  String get viewshedCalculating => 'Calculating viewshed…';

  @override
  String viewshedResult(String radius, int percent) {
    return 'Viewshed $radius: $percent% visible (green visible, red hidden).';
  }

  @override
  String get viewshedClear => 'Clear';

  @override
  String get viewshedErrorTooLarge =>
      'Radius too large. Viewshed works up to 10 km.';

  @override
  String get viewshedErrorArea =>
      'Viewshed isn\'t available this close to the map edge or the 180° meridian.';

  @override
  String get exposureHere => 'Check route exposure from here';

  @override
  String get exposurePickRoute =>
      'Which route should be checked from this observation point?';

  @override
  String get exposureCalculating => 'Checking route exposure…';

  @override
  String exposureResult(String route, String length, int percent) {
    return '$route: $length ($percent%) can be seen from that point (red).';
  }

  @override
  String exposureNone(String route) {
    return '$route: no part can be seen from that point.';
  }

  @override
  String get exposureOutOfRange =>
      'Parts more than 50 km away were not checked.';

  @override
  String get exportMapFile => 'Export map file';

  @override
  String get exportMapDone => 'Map file saved';

  @override
  String get exportMapFailed => 'Could not save the map file';

  @override
  String get exportMapMissing => 'The map file is missing';

  @override
  String get exportMapUnsupported =>
      'Saving large files is not supported on this device';

  @override
  String losSummaryPoints(
    String distance,
    int observer,
    int target,
    int clearance,
  ) {
    return 'Distance $distance. Ground: start $observer m, end $target m. Lowest clearance $clearance m.';
  }

  @override
  String losHeightDiff(String diff, String distance) {
    return 'Height difference: end is $diff m from the start over $distance.';
  }

  @override
  String get elevationHere => 'Elevation here';

  @override
  String elevationResult(int m) {
    return 'Elevation about $m m';
  }

  @override
  String elevationFromYou(String diff) {
    return '$diff m compared with you';
  }

  @override
  String get elevationNoData => 'No elevation data for this point';

  @override
  String get elevationLooking => 'Looking up elevation…';

  @override
  String get measureProfile => 'Elevation profile and height difference';

  @override
  String losBlockedPoints(String distance) {
    return 'Blocked by terrain at $distance from the start.';
  }

  @override
  String get hlzHere => 'Helicopter landing zone check';

  @override
  String get hlzTitle => 'Helicopter landing zone';

  @override
  String get hlzDiameter => 'Landing zone diameter';

  @override
  String get hlzCalculating => 'Checking slope…';

  @override
  String get hlzSuitable => 'Suitable: slope 7° or less';

  @override
  String get hlzCaution => 'Caution: slope 7–15°, landing may be difficult';

  @override
  String get hlzUnsuitable => 'Unsuitable: slope over 15°';

  @override
  String hlzSummary(String max, String mean, int relief, int elevation) {
    return 'Max slope $max°, average $mean°. Height range $relief m. Elevation $elevation m.';
  }

  @override
  String hlzNote(int spacing) {
    return 'Elevation data has about $spacing m resolution and cannot see trees, wires, rocks or buildings. Check the site before landing.';
  }

  @override
  String get hlzMark => 'Mark as landing zone';

  @override
  String get creditsTitle => 'Open source & data sources';

  @override
  String get creditsSubtitle =>
      'Map, road and elevation data credits, licenses';

  @override
  String get creditsIntro =>
      'NexTAK is open source and uses these data sources. The small ⓘ on the map shows the current map\'s credit.';

  @override
  String get creditUsageOsm => 'Map data, roads and place names';

  @override
  String get creditUsageBasemap => 'Built-in map and offline map download';

  @override
  String get creditUsageRouting =>
      'Online routes when there is no offline road data';

  @override
  String get creditUsageRoadData => 'Offline road data download';

  @override
  String get creditUsageTerrain =>
      'Elevation for line of sight, viewshed, route exposure, elevation and landing zone checks';

  @override
  String get creditsImported => 'Map sources you imported';

  @override
  String get creditsLicensesHint =>
      'Licenses of the open-source software in the app';

  @override
  String get navPointer => 'Direction arrow';

  @override
  String get navPointerNext => 'Next turn';

  @override
  String get navPointerNorthUp => 'North up (no compass)';

  @override
  String navPointerLabel(int deg) {
    return 'Arrow pointing $deg degrees';
  }

  @override
  String get toolbarEdit => 'Customize toolbar';

  @override
  String get toolbarReset => 'Reset';

  @override
  String toolbarPinned(int n, int max) {
    return 'On the toolbar ($n/$max)';
  }

  @override
  String get toolbarPinnedHint => 'Always visible. Drag to reorder.';

  @override
  String get toolbarInMore => 'In More';

  @override
  String get toolbarFull => 'The toolbar is full. Remove one first.';

  @override
  String get toolbarPin => 'Add to toolbar';

  @override
  String get toolbarUnpin => 'Move to More';

  @override
  String get panelOpacity => 'Panel transparency';

  @override
  String get panelClose => 'Close';

  @override
  String get panelExpand => 'Open full screen';

  @override
  String get mapBtnLayers => 'Layers';

  @override
  String get mapBtnLocate => 'Me';

  @override
  String get linkShortOn => 'on';

  @override
  String get linkShortOff => 'off';

  @override
  String get linkShortWait => '…';

  @override
  String get linkShortSetup => 'setup';

  @override
  String get toolGroupComms => 'Comms';

  @override
  String get toolGroupMap => 'Map & markers';

  @override
  String get toolGroupOps => 'Ops & exercise';

  @override
  String get toolGroupSystem => 'System';

  @override
  String get mapBtnFollow => 'Follow';

  @override
  String get mapBtnHeading => 'Heading';

  @override
  String get mapBtnNorth => 'N';

  @override
  String get followTip =>
      'Following my position (tap again to rotate the map with my heading)';

  @override
  String get headingTip =>
      'Map turns with my heading (tap to return to north up)';

  @override
  String get northUpTip => 'Turn the map back to north up';

  @override
  String get headingUnavailable =>
      'This phone has no compass sensor; the map stays north up and follows your position.';

  @override
  String get search => 'Search';

  @override
  String get searchHint => 'Name, callsign or coordinates';

  @override
  String get searchClear => 'Clear';

  @override
  String get searchEmpty => 'No matches';

  @override
  String get searchNothing =>
      'Nothing on the map yet. Type coordinates to jump there.';

  @override
  String get searchKindCoordinate => 'Coordinates';

  @override
  String get searchKindContact => 'Teammate';

  @override
  String get searchKindMarker => 'Marker';

  @override
  String get searchKindShape => 'Drawing';

  @override
  String get searchKindRoute => 'Route';

  @override
  String get searchKindFence => 'Geofence';

  @override
  String get roster => 'Team list';

  @override
  String get rosterEmpty =>
      'No teammates yet. Connect to a TAK Server or Mesh radio to see your team.';

  @override
  String get unitDirectMessage => 'Direct message';

  @override
  String get unitNavigateTo => 'Navigate here';

  @override
  String rosterCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n teammates',
      one: '1 teammate',
    );
    return '$_temp0';
  }

  @override
  String get radialMarker => 'Mark';

  @override
  String get radialShape => 'Draw';

  @override
  String get radialRings => 'Rings';

  @override
  String get radialMeasure => 'Measure';

  @override
  String get radialLos => 'Line of sight';

  @override
  String get radialWalk => 'Walk here';

  @override
  String get lpGroupMark => 'Mark & draw';

  @override
  String get lpGroupMeasure => 'Measure & terrain';

  @override
  String get lpGroupNav => 'Navigate';

  @override
  String get mapLayers => 'Show on map';

  @override
  String get layerTeammates => 'Teammates';

  @override
  String get layerMarkers => 'Markers';

  @override
  String get layerDrawings => 'Drawings & fences';

  @override
  String get layerRoutes => 'Routes & tracks';

  @override
  String get areaSelectHint =>
      'Move and zoom the map, drag the corners to set the area to download';

  @override
  String get areaSelectNext => 'Next';

  @override
  String get backtrack => 'Go back along this track';

  @override
  String backtrackName(String time) {
    return 'Return $time';
  }

  @override
  String routeGuideCaption(int n, int total, String name) {
    return 'CP $n/$total · $name';
  }

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get zoomOut => 'Zoom out';

  @override
  String get noGpsFix => 'NO GPS';

  @override
  String get noGpsFixTip => 'No location yet. Tap to locate me.';

  @override
  String speedKmh(String v) {
    return '$v km/h';
  }

  @override
  String altitudeM(String v) {
    return '$v m';
  }

  @override
  String accuracyM(String v) {
    return '±$v m';
  }

  @override
  String headingTrue(String v) {
    return '$v°T';
  }

  @override
  String get toolbarAtBottom => 'Toolbar at the bottom (portrait)';

  @override
  String get toolbarAtBottomHint =>
      'Off: top right like ATAK. On: bottom row for one-handed use.';

  @override
  String get quickStatus => 'Quick status';

  @override
  String get quickStatusHint =>
      'One tap sends it to All Chat Rooms as a short English code; ATAK users see it too and can type the same words.';

  @override
  String get qsOk => 'OK';

  @override
  String get qsMoving => 'Moving';

  @override
  String get qsHolding => 'Holding';

  @override
  String get qsNeedSupport => 'Need support';

  @override
  String get qsContact => 'Contact';

  @override
  String get qsRtb => 'Returning (RTB)';

  @override
  String quickStatusSent(String status) {
    return 'Sent: $status';
  }

  @override
  String get room => 'Room';

  @override
  String get roomJoinHint =>
      'Scan the QR code from the organizer or a teammate. No account needed.';

  @override
  String get roomCallsign => 'Callsign';

  @override
  String get roomCallsignHint => 'Shown to your side and the organizer';

  @override
  String get roomScan => 'Scan entry code';

  @override
  String get roomEntering => 'Entering…';

  @override
  String get roomLeave => 'Leave room';

  @override
  String get roomLeaveConfirm => 'You will need a new entry code to come back.';

  @override
  String get roomStandby => 'Standby';

  @override
  String get roomActive => 'In progress';

  @override
  String get roomNoSide => 'Waiting for a side';

  @override
  String get roomOrganizer => 'Organizer';

  @override
  String get roomSide => 'Side';

  @override
  String get roomState => 'Status';

  @override
  String get roomVenue => 'Venue';

  @override
  String get roomConnection => 'Connection';

  @override
  String get roomPrivacy =>
      'In rooms opened by a venue, the organizer sees every side\'s positions and messages, including direct messages.';

  @override
  String get roomSideCleared =>
      'Positions and messages from your previous side are cleared when you switch sides.';

  @override
  String get roomLastServer => 'Entering a room disconnects the TAK Server.';

  @override
  String get errTakInRoom => 'Leave the room before connecting to a TAK Server';

  @override
  String get errRoomNotACode => 'This is not an entry code';

  @override
  String get errRoomCodeInvalid =>
      'This code is no longer valid. Ask the organizer for a new one.';

  @override
  String get errRoomCodeUsed => 'This code was already used on another phone';

  @override
  String get errRoomEnded => 'This session has ended';

  @override
  String get errRoomFull => 'The room is full';

  @override
  String get errRoomRemoved => 'The organizer removed you from the room';

  @override
  String get errRoomReplaced => 'Your entry moved to another phone';

  @override
  String get errRoomUnauthorized => 'Your entry is no longer valid';

  @override
  String get errRoomServer => 'The room service is not responding. Try again.';

  @override
  String get lobby => 'Lobby';

  @override
  String get lobbyServer => 'Lobby address';

  @override
  String get lobbyLogin => 'Account';

  @override
  String get lobbyLoginHint => '3–32 letters, digits, . _ or -';

  @override
  String get lobbyPassword => 'Password';

  @override
  String get lobbyPasswordHint => 'At least 10 characters';

  @override
  String get lobbySignIn => 'Sign in';

  @override
  String get lobbyRegister => 'Create account';

  @override
  String get lobbyHaveAccount => 'I already have an account';

  @override
  String get lobbySignOut => 'Sign out';

  @override
  String get lobbyDeleteAccount => 'Delete account';

  @override
  String get lobbyDeleteAccountConfirm =>
      'This cannot be undone. You can still enter rooms with an entry code.';

  @override
  String get lobbyIntro =>
      'Sign in to see venues and how full their rooms are. You don\'t need an account to enter with an entry code.';

  @override
  String get lobbyRefresh => 'Refresh';

  @override
  String get lobbyEmpty => 'No venues yet';

  @override
  String get lobbyNoRooms => 'No open rooms';

  @override
  String get lobbyList => 'List';

  @override
  String get lobbyMap => 'Map';

  @override
  String get lobbyScanHint => 'Get an entry code from the venue\'s front desk';

  @override
  String get lobbyMyVenues => 'Venues I manage';

  @override
  String get lobbyAddVenue => 'Register a venue';

  @override
  String get venueFee => 'Fee';

  @override
  String get venueRules => 'Rules';

  @override
  String get venueIntro => 'About';

  @override
  String get venueRooms => 'Rooms';

  @override
  String get venueNavigate => 'Navigate';

  @override
  String get venueName => 'Venue name';

  @override
  String get venueArea => 'Area';

  @override
  String get venuePosition => 'Position (latitude, longitude)';

  @override
  String get venuePositionInvalid =>
      'Enter latitude and longitude, for example 25.03, 121.56';

  @override
  String get venueReverify =>
      'Changing the name or position requires verification again.';

  @override
  String get venuePending =>
      'Waiting for verification. Rooms can be opened once verified.';

  @override
  String get venueStaff => 'Staff';

  @override
  String get venueStaffAdd => 'Add staff';

  @override
  String get venueStaffHint =>
      'Staff can issue codes and manage rooms and players.';

  @override
  String get venueOwner => 'Owner';

  @override
  String get venueRemove => 'Remove';

  @override
  String get venueTabCodes => 'Codes';

  @override
  String get venueTabRooms => 'Rooms';

  @override
  String get venueTabPlayers => 'Players';

  @override
  String get venueTabReport => 'Report';

  @override
  String get venueNoSession => 'Open a room first';

  @override
  String get codeStart => 'Start issuing';

  @override
  String get codeStop => 'Stop issuing';

  @override
  String get codeHint =>
      'One code per player. The next code appears once this one is used.';

  @override
  String get codeReplace => 'Void and replace';

  @override
  String get codeEntered => 'Entered';

  @override
  String get codeReissue => 'New code for a new phone';

  @override
  String get codeReissueHint =>
      'The old phone is disconnected when the new one enters. The headcount doesn\'t change.';

  @override
  String get sessionNew => 'Open a room';

  @override
  String get sessionName => 'Room name';

  @override
  String get sessionCapacity => 'Player limit';

  @override
  String get sessionSides => 'Sides, separated by commas';

  @override
  String get sessionSidesDefault => 'Red, Blue';

  @override
  String get sessionStart => 'Start';

  @override
  String get sessionPause => 'Back to standby';

  @override
  String get sessionEnd => 'End room';

  @override
  String get sessionEndConfirm =>
      'Everyone is disconnected and unused codes stop working. This cannot be undone.';

  @override
  String get sessionOrganize => 'Enter as organizer';

  @override
  String get sessionInRoom => 'Leave the current room first';

  @override
  String get sessionEnded => 'Ended';

  @override
  String get playerSplit => 'Suggest sides';

  @override
  String get playerSplitTitle => 'Suggested sides';

  @override
  String get playerSplitHint =>
      'Tap a player to change sides. Nothing changes until you apply.';

  @override
  String get playerSplitNone => 'Everyone already has a side';

  @override
  String get playerApply => 'Apply';

  @override
  String get playerRemove => 'Remove from room';

  @override
  String get playerRemoveConfirm =>
      'They are disconnected and need a new entry code to return.';

  @override
  String playerMove(String side) {
    return 'Move to $side';
  }

  @override
  String get playerOffline => 'Offline';

  @override
  String get playerNone => 'No players yet';

  @override
  String get reportIssued => 'Issued';

  @override
  String get reportVoided => 'Voided';

  @override
  String get reportWaiting => 'Unused';

  @override
  String get reportHint => 'Issued = entered + voided + unused';

  @override
  String get errLobbyServer => 'Enter a valid https address';

  @override
  String get errLoginFailed => 'Wrong account or password';

  @override
  String get errLoginTaken => 'This account name is taken';

  @override
  String get errTooManyAttempts =>
      'Too many attempts. Try again in 15 minutes.';

  @override
  String get errSignInAgain => 'Please sign in again';

  @override
  String get errVenueForbidden => 'You don\'t have permission for this';

  @override
  String get errVenueInput => 'Check the fields and try again';

  @override
  String get errVenueNotFound => 'Not found';

  @override
  String get errVenueNotVerified => 'The venue is not verified yet';

  @override
  String get errTooManyRooms => 'The venue has reached its limit of open rooms';

  @override
  String get errLastOwner => 'A venue needs at least one owner';

  @override
  String get demoSession => 'Practice session';

  @override
  String get demoStart => 'Try the practice session';

  @override
  String get demoHint =>
      'Teammates here are simulated. Nothing leaves this phone.';

  @override
  String get demoLeaveConfirm => 'The practice session will close.';

  @override
  String get demoHello => 'Welcome. Long-press a message to reply or react.';

  @override
  String get demoMarker => 'Rally point';

  @override
  String get demoMarkerPlaced =>
      'I placed a rally point. Tap the note to see it on the map.';

  @override
  String get demoReply => 'Copy that';

  @override
  String get errRoomKey =>
      'The encryption key does not match. Ask the host for a new link.';

  @override
  String get errSessionsOff =>
      'This server does not allow players to open sessions';

  @override
  String get errServerBusy => 'The server is full. Try again later.';

  @override
  String get errRateLimited => 'Too many attempts. Try again later.';

  @override
  String get errTooLarge =>
      'The file is too large, or the session has used up its space';

  @override
  String get errNotAllowed => 'Only the host can do this';

  @override
  String get errBadRequest => 'Check what you entered and try again';

  @override
  String get errMemberGone => 'This person already left';

  @override
  String get errRequestDenied => 'The host did not accept your request';

  @override
  String get errDemoMesh =>
      'Disconnect the mesh radio before starting the practice session';

  @override
  String get playJoin => 'Join';

  @override
  String playJoinFrom(String server) {
    return 'You are invited to a session on $server';
  }

  @override
  String get playPaste => 'Paste invite link';

  @override
  String get playNew => 'Open a session';

  @override
  String get playName => 'Session name';

  @override
  String get playServer => 'Server address';

  @override
  String get playOpen => 'Open';

  @override
  String get playOpening => 'Opening…';

  @override
  String get playPrivacy =>
      'Positions, messages, photos and voice are encrypted on the phones. The server cannot read them. Anyone with the invite link can join.';

  @override
  String get playLeaveConfirm =>
      'Messages and photos from this session will be deleted from this phone. You need the invite link to come back.';

  @override
  String get playAlreadyInside =>
      'Leave this room first, then open the invite link again.';

  @override
  String get playWaiting => 'Waiting for the host to accept…';

  @override
  String get playStart => 'Start';

  @override
  String get playPause => 'Pause';

  @override
  String get playStandbyHint =>
      'Positions are not shared until the session starts. Chat works now.';

  @override
  String get playActiveHint => 'Everyone is sharing their position.';

  @override
  String get playInvite => 'Invite';

  @override
  String get playInviteHint =>
      'Teammates scan this or open the link. No account needed.';

  @override
  String get playShare => 'Share';

  @override
  String playShareText(String link) {
    return 'Join my NexTAK session: $link';
  }

  @override
  String get playCopy => 'Copy link';

  @override
  String get playLinkCopied => 'Link copied';

  @override
  String get playNewLink => 'Replace invite link';

  @override
  String get playNewLinkConfirm =>
      'The old link and QR code stop working. People already inside stay.';

  @override
  String get playPublic => 'Show in the lobby';

  @override
  String get playPublicHint =>
      'Signed-in players see the name and headcount. You approve each request.';

  @override
  String get playPublicSignIn =>
      'Sign in to the lobby on the same server first.';

  @override
  String get playPublicConfirm =>
      'This name is shown to everyone in the lobby and is not encrypted.';

  @override
  String get playPublicTitle => 'Public name';

  @override
  String get playPublish => 'Show';

  @override
  String get playHostOnly => 'Only the host can post';

  @override
  String get playHostOnlyHint =>
      'Applies to All Chat Rooms. Groups and direct messages still work.';

  @override
  String get playEnd => 'End session';

  @override
  String get playEndConfirm =>
      'Everyone is disconnected and the session cannot be reopened.';

  @override
  String playRequest(String name) {
    return '$name wants to join';
  }

  @override
  String get playAccept => 'Accept';

  @override
  String get playDeny => 'Decline';

  @override
  String playMembers(int count) {
    return 'Members ($count)';
  }

  @override
  String get playYou => 'you';

  @override
  String get playHost => 'Host';

  @override
  String get playOnline => 'Online';

  @override
  String get playOffline => 'Offline';

  @override
  String get playKick => 'Remove';

  @override
  String playKickConfirm(String name) {
    return '$name is removed, that phone cannot rejoin, and the invite link is replaced.';
  }

  @override
  String get playHandOver => 'Make host';

  @override
  String playHandOverConfirm(String name) {
    return '$name becomes the host and you become a regular member.';
  }

  @override
  String get readyOk => 'This phone is ready';

  @override
  String get readyTitle => 'Fix these before you play';

  @override
  String get readyLocation => 'Location is not allowed';

  @override
  String get readyPrecise => 'Only approximate location is allowed';

  @override
  String get readyGps => 'Location is turned off';

  @override
  String get readyNotifications => 'Notifications are off';

  @override
  String get readyBattery =>
      'Battery optimization may stop sharing in the background';

  @override
  String get readyPowerSave => 'Battery saver is on';

  @override
  String get chatPhoto => 'Photo';

  @override
  String get chatVoice => 'Voice message';

  @override
  String get chatTakePhoto => 'Take photo';

  @override
  String get chatPickPhoto => 'Choose from gallery';

  @override
  String get chatPhotoFailed => 'This photo cannot be sent';

  @override
  String get chatMicDenied =>
      'The microphone is not available. Check the permission.';

  @override
  String get chatVoiceDiscard => 'Discard recording';

  @override
  String get chatMediaFailed => 'Could not load. Tap to retry.';

  @override
  String chatNewMarker(String name) {
    return 'New marker: $name';
  }

  @override
  String get chatRetry => 'Not sent. Tap to retry.';

  @override
  String get chatPending => 'Sending';

  @override
  String get chatSent => 'Sent';

  @override
  String get chatHostOnly => 'Only the host can post here';

  @override
  String get chatReply => 'Reply';

  @override
  String get chatCopy => 'Copy';

  @override
  String get chatPin => 'Pin';

  @override
  String get chatUnpin => 'Unpin';

  @override
  String get chatNewGroup => 'New group';

  @override
  String get chatGroupName => 'Group name';

  @override
  String get chatGroupCreate => 'Create';

  @override
  String chatGroupSize(int count) {
    return '$count members';
  }

  @override
  String unitBattery(int percent) {
    return 'Battery $percent%';
  }

  @override
  String get rosterNoPosition => 'No position yet';

  @override
  String get lobbyPlayerSessions => 'Opened by players';

  @override
  String get lobbyRequestJoin => 'Ask to join';

  @override
  String get lobbyRequestJoinHint =>
      'The host decides who can join. NexTAK does not verify who opened this session.';

  @override
  String alertJoinRequest(String name) {
    return '$name wants to join your session';
  }

  @override
  String get lobbyLeaveRoomFirst => 'Leave the current room first';
}
