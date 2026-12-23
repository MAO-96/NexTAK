import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'NexTAK'**
  String get appTitle;

  /// No description provided for @cotTest.
  ///
  /// In en, this message translates to:
  /// **'CoT test'**
  String get cotTest;

  /// No description provided for @cotRoundtripOk.
  ///
  /// In en, this message translates to:
  /// **'CoT round trip succeeded'**
  String get cotRoundtripOk;

  /// No description provided for @cotMismatch.
  ///
  /// In en, this message translates to:
  /// **'Decoded result differs from the original'**
  String get cotMismatch;

  /// No description provided for @errorWithMessage.
  ///
  /// In en, this message translates to:
  /// **'Error: {message}'**
  String errorWithMessage(String message);

  /// No description provided for @mapUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Maps are not supported on this platform yet (see docs/PLATFORM-GAPS.md WIN-04).\nOther features still work.'**
  String get mapUnsupported;

  /// No description provided for @basemaps.
  ///
  /// In en, this message translates to:
  /// **'Base maps'**
  String get basemaps;

  /// No description provided for @importMap.
  ///
  /// In en, this message translates to:
  /// **'Import map'**
  String get importMap;

  /// No description provided for @importMapHint.
  ///
  /// In en, this message translates to:
  /// **'ATAK map source (.xml), MBTiles, PMTiles or a ZIP map package / Data Package'**
  String get importMapHint;

  /// No description provided for @importDone.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} map(s)'**
  String importDone(int count);

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @deleteMapConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? Its offline file is removed too.'**
  String deleteMapConfirm(String name);

  /// No description provided for @builtIn.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get builtIn;

  /// No description provided for @sourceOnline.
  ///
  /// In en, this message translates to:
  /// **'Online source'**
  String get sourceOnline;

  /// No description provided for @sourceOfflineFile.
  ///
  /// In en, this message translates to:
  /// **'Offline file'**
  String get sourceOfflineFile;

  /// No description provided for @zoomRange.
  ///
  /// In en, this message translates to:
  /// **'Zoom {min}–{max}'**
  String zoomRange(int min, int max);

  /// No description provided for @offlineMaps.
  ///
  /// In en, this message translates to:
  /// **'Offline maps'**
  String get offlineMaps;

  /// No description provided for @downloadArea.
  ///
  /// In en, this message translates to:
  /// **'Download this area'**
  String get downloadArea;

  /// No description provided for @downloadAreaHint.
  ///
  /// In en, this message translates to:
  /// **'Move the map to the area you need first, then choose the quality (zoom levels).'**
  String get downloadAreaHint;

  /// No description provided for @downloadSource.
  ///
  /// In en, this message translates to:
  /// **'Map source: {name}'**
  String downloadSource(String name);

  /// No description provided for @regionName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get regionName;

  /// No description provided for @defaultRegionName.
  ///
  /// In en, this message translates to:
  /// **'Area {date}'**
  String defaultRegionName(String date);

  /// No description provided for @quality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get quality;

  /// No description provided for @qualityLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get qualityLow;

  /// No description provided for @qualityMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get qualityMedium;

  /// No description provided for @qualityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get qualityHigh;

  /// No description provided for @qualityMax.
  ///
  /// In en, this message translates to:
  /// **'Maximum'**
  String get qualityMax;

  /// No description provided for @qualityHelp.
  ///
  /// In en, this message translates to:
  /// **'Higher quality shows smaller details but takes more space and time.'**
  String get qualityHelp;

  /// No description provided for @estimate.
  ///
  /// In en, this message translates to:
  /// **'About {tiles} tiles, {size}'**
  String estimate(int tiles, String size);

  /// No description provided for @startDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get startDownload;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @statusComplete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get statusComplete;

  /// No description provided for @statusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get statusPaused;

  /// No description provided for @statusDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading {percent}%'**
  String statusDownloading(int percent);

  /// No description provided for @statusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get statusFailed;

  /// No description provided for @statusTiles.
  ///
  /// In en, this message translates to:
  /// **'{done} / {total} tiles · {size}'**
  String statusTiles(int done, int total, String size);

  /// No description provided for @statusFailedTiles.
  ///
  /// In en, this message translates to:
  /// **'{count} tiles failed; tap Resume to retry'**
  String statusFailedTiles(int count);

  /// No description provided for @noOfflineMaps.
  ///
  /// In en, this message translates to:
  /// **'No offline maps yet.'**
  String get noOfflineMaps;

  /// No description provided for @useAsBasemap.
  ///
  /// In en, this message translates to:
  /// **'Show on map'**
  String get useAsBasemap;

  /// No description provided for @offlineVectorHint.
  ///
  /// In en, this message translates to:
  /// **'With no network, offline areas are used automatically on the basemap they were downloaded with ({name}).'**
  String offlineVectorHint(String name);

  /// No description provided for @offlineSourceLicense.
  ///
  /// In en, this message translates to:
  /// **'Make sure this source\'s terms allow offline use. You are responsible for following them.'**
  String get offlineSourceLicense;

  /// No description provided for @errMapOfflineForbidden.
  ///
  /// In en, this message translates to:
  /// **'This map source does not allow offline download (OpenStreetMap / Google tile policy).'**
  String get errMapOfflineForbidden;

  /// No description provided for @errMapOfflineLocalFile.
  ///
  /// In en, this message translates to:
  /// **'This map is already an offline file.'**
  String get errMapOfflineLocalFile;

  /// No description provided for @errMapOfflineUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Offline download is not available on this platform.'**
  String get errMapOfflineUnavailable;

  /// No description provided for @errMapOfflineInvalidZoom.
  ///
  /// In en, this message translates to:
  /// **'The lowest zoom must not be higher than the highest zoom.'**
  String get errMapOfflineInvalidZoom;

  /// No description provided for @errMapOfflineTooManyTiles.
  ///
  /// In en, this message translates to:
  /// **'Too many tiles (limit {max} per download). Zoom in, lower the quality, or split the area into several downloads.'**
  String errMapOfflineTooManyTiles(int max);

  /// No description provided for @errMapOfflineSizeExceeded.
  ///
  /// In en, this message translates to:
  /// **'Stopped: passed 50 MB, the OpenFreeMap limit per download. Delete it and choose a smaller area.'**
  String get errMapOfflineSizeExceeded;

  /// No description provided for @errMapInvalidXml.
  ///
  /// In en, this message translates to:
  /// **'The file is not valid XML.'**
  String get errMapInvalidXml;

  /// No description provided for @errMapNotMapSource.
  ///
  /// In en, this message translates to:
  /// **'This XML is not an ATAK map source.'**
  String get errMapNotMapSource;

  /// No description provided for @errMapMissingElement.
  ///
  /// In en, this message translates to:
  /// **'The map source is missing a required field.'**
  String get errMapMissingElement;

  /// No description provided for @errMapUnsupportedSource.
  ///
  /// In en, this message translates to:
  /// **'This kind of map source is not supported yet.'**
  String get errMapUnsupportedSource;

  /// No description provided for @errMapUnsupportedCrs.
  ///
  /// In en, this message translates to:
  /// **'Only Web Mercator (EPSG:3857) map sources are supported.'**
  String get errMapUnsupportedCrs;

  /// No description provided for @errMapInvalidValue.
  ///
  /// In en, this message translates to:
  /// **'The map source contains an invalid value.'**
  String get errMapInvalidValue;

  /// No description provided for @errMapInvalidMbtiles.
  ///
  /// In en, this message translates to:
  /// **'Not a valid MBTiles file.'**
  String get errMapInvalidMbtiles;

  /// No description provided for @errMapInvalidPmtiles.
  ///
  /// In en, this message translates to:
  /// **'Not a valid PMTiles (v3) file.'**
  String get errMapInvalidPmtiles;

  /// No description provided for @errMapInvalidPackage.
  ///
  /// In en, this message translates to:
  /// **'Not a valid ZIP map package.'**
  String get errMapInvalidPackage;

  /// No description provided for @errMapEmptyPackage.
  ///
  /// In en, this message translates to:
  /// **'The package contains no map files.'**
  String get errMapEmptyPackage;

  /// No description provided for @errMapVectorPackage.
  ///
  /// In en, this message translates to:
  /// **'Vector tile packages are not supported yet. Use raster (PNG / JPEG / WebP) MBTiles or PMTiles.'**
  String get errMapVectorPackage;

  /// No description provided for @errMapUnknownFileType.
  ///
  /// In en, this message translates to:
  /// **'Unsupported file type.'**
  String get errMapUnknownFileType;

  /// No description provided for @errMapGeneric.
  ///
  /// In en, this message translates to:
  /// **'Map file error: {detail}'**
  String errMapGeneric(String detail);

  /// No description provided for @takServer.
  ///
  /// In en, this message translates to:
  /// **'TAK Server'**
  String get takServer;

  /// No description provided for @takHost.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get takHost;

  /// No description provided for @takPort.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get takPort;

  /// No description provided for @takUseTls.
  ///
  /// In en, this message translates to:
  /// **'TLS with certificate'**
  String get takUseTls;

  /// No description provided for @takPlainWarning.
  ///
  /// In en, this message translates to:
  /// **'Plain TCP is not encrypted. Use it only on a test network.'**
  String get takPlainWarning;

  /// No description provided for @takVerifyHostname.
  ///
  /// In en, this message translates to:
  /// **'Check server name'**
  String get takVerifyHostname;

  /// No description provided for @takVerifyHostnameHint.
  ///
  /// In en, this message translates to:
  /// **'Turn off if the server certificate lists only an IP or another name. The CA is still verified.'**
  String get takVerifyHostnameHint;

  /// No description provided for @takCallsign.
  ///
  /// In en, this message translates to:
  /// **'Callsign'**
  String get takCallsign;

  /// No description provided for @takImportPackage.
  ///
  /// In en, this message translates to:
  /// **'Import data package (.zip)'**
  String get takImportPackage;

  /// No description provided for @takImportClientCert.
  ///
  /// In en, this message translates to:
  /// **'Import user certificate (.p12)'**
  String get takImportClientCert;

  /// No description provided for @takImportCa.
  ///
  /// In en, this message translates to:
  /// **'Import server CA (truststore .p12 or .pem)'**
  String get takImportCa;

  /// No description provided for @takClientCertOk.
  ///
  /// In en, this message translates to:
  /// **'User certificate: {subject}'**
  String takClientCertOk(String subject);

  /// No description provided for @takClientCertMissing.
  ///
  /// In en, this message translates to:
  /// **'No user certificate yet'**
  String get takClientCertMissing;

  /// No description provided for @takCaOk.
  ///
  /// In en, this message translates to:
  /// **'Server CA: {count} certificate(s)'**
  String takCaOk(int count);

  /// No description provided for @takCaMissing.
  ///
  /// In en, this message translates to:
  /// **'No server CA yet'**
  String get takCaMissing;

  /// No description provided for @takPasswordFor.
  ///
  /// In en, this message translates to:
  /// **'Password for {name}'**
  String takPasswordFor(String name);

  /// No description provided for @takPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get takPassword;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @takPackageImported.
  ///
  /// In en, this message translates to:
  /// **'Data package imported'**
  String get takPackageImported;

  /// No description provided for @takNeedsEnrollment.
  ///
  /// In en, this message translates to:
  /// **'This package asks to enroll with a username and password, which NexTAK does not support yet. Ask the server admin for a package that includes a user certificate (.p12).'**
  String get takNeedsEnrollment;

  /// No description provided for @takQuicUnsupported.
  ///
  /// In en, this message translates to:
  /// **'The package asks for QUIC, which NexTAK does not support yet. TLS streaming is used instead; check the port.'**
  String get takQuicUnsupported;

  /// No description provided for @takConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get takConnect;

  /// No description provided for @takDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get takDisconnect;

  /// No description provided for @takStatusIdle.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get takStatusIdle;

  /// No description provided for @takStatusConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get takStatusConnecting;

  /// No description provided for @takStatusConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get takStatusConnected;

  /// No description provided for @takStatusRetrying.
  ///
  /// In en, this message translates to:
  /// **'Connection lost, retrying…'**
  String get takStatusRetrying;

  /// No description provided for @takServerVersion.
  ///
  /// In en, this message translates to:
  /// **'Server version: {version}'**
  String takServerVersion(String version);

  /// No description provided for @takUnitsOnMap.
  ///
  /// In en, this message translates to:
  /// **'{count} unit(s) on the map'**
  String takUnitsOnMap(int count);

  /// No description provided for @takLocationDenied.
  ///
  /// In en, this message translates to:
  /// **'Location permission denied. Others cannot see your position.'**
  String get takLocationDenied;

  /// No description provided for @takLocationOff.
  ///
  /// In en, this message translates to:
  /// **'Location is turned off. Others cannot see your position.'**
  String get takLocationOff;

  /// No description provided for @takForegroundOnly.
  ///
  /// In en, this message translates to:
  /// **'Your position is sent only while NexTAK is open.'**
  String get takForegroundOnly;

  /// No description provided for @takBackgroundOn.
  ///
  /// In en, this message translates to:
  /// **'NexTAK keeps sending your position and receiving messages in the background (shown in the notification bar).'**
  String get takBackgroundOn;

  /// No description provided for @bgChannelName.
  ///
  /// In en, this message translates to:
  /// **'Background connection'**
  String get bgChannelName;

  /// No description provided for @bgNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'NexTAK is running in the background'**
  String get bgNotificationTitle;

  /// No description provided for @bgNotificationTak.
  ///
  /// In en, this message translates to:
  /// **'Connected to TAK Server: sending position and receiving messages.'**
  String get bgNotificationTak;

  /// No description provided for @bgNotificationMesh.
  ///
  /// In en, this message translates to:
  /// **'Connected to Meshtastic radio: sending position and receiving messages.'**
  String get bgNotificationMesh;

  /// No description provided for @bgNotificationBoth.
  ///
  /// In en, this message translates to:
  /// **'Connected to TAK Server and Meshtastic radio: sending position and receiving messages.'**
  String get bgNotificationBoth;

  /// No description provided for @chat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chat;

  /// No description provided for @chatAllRooms.
  ///
  /// In en, this message translates to:
  /// **'All Chat Rooms'**
  String get chatAllRooms;

  /// No description provided for @chatHint.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get chatHint;

  /// No description provided for @chatSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get chatSend;

  /// No description provided for @chatNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Connect to a TAK Server to chat.'**
  String get chatNotConnected;

  /// No description provided for @chatEmpty.
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get chatEmpty;

  /// No description provided for @chatDirectWith.
  ///
  /// In en, this message translates to:
  /// **'Direct: {callsign}'**
  String chatDirectWith(String callsign);

  /// No description provided for @errTakConfigInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the server address and port.'**
  String get errTakConfigInvalid;

  /// No description provided for @errTakNoClientCert.
  ///
  /// In en, this message translates to:
  /// **'Import a user certificate first.'**
  String get errTakNoClientCert;

  /// No description provided for @errTakNoCa.
  ///
  /// In en, this message translates to:
  /// **'Import the server CA first.'**
  String get errTakNoCa;

  /// No description provided for @errTakPackageInvalid.
  ///
  /// In en, this message translates to:
  /// **'This is not a valid data package.'**
  String get errTakPackageInvalid;

  /// No description provided for @errTakPackageNoServer.
  ///
  /// In en, this message translates to:
  /// **'The package has no server settings or certificates.'**
  String get errTakPackageNoServer;

  /// No description provided for @errTlsClientCertUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Cannot open the user certificate: wrong password or unsupported format.'**
  String get errTlsClientCertUnreadable;

  /// No description provided for @errTlsClientCertNoKey.
  ///
  /// In en, this message translates to:
  /// **'This file has no private key, so it is not a user certificate.'**
  String get errTlsClientCertNoKey;

  /// No description provided for @errTlsCaUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Cannot open the server CA: wrong password or unsupported format.'**
  String get errTlsCaUnreadable;

  /// No description provided for @errTlsCaEmpty.
  ///
  /// In en, this message translates to:
  /// **'The CA file has no certificates.'**
  String get errTlsCaEmpty;

  /// No description provided for @errTlsServerUntrusted.
  ///
  /// In en, this message translates to:
  /// **'The server certificate is not signed by the imported CA.'**
  String get errTlsServerUntrusted;

  /// No description provided for @errTlsServerNameMismatch.
  ///
  /// In en, this message translates to:
  /// **'The server name does not match its certificate. Turn off “Check server name” or use the name in the certificate.'**
  String get errTlsServerNameMismatch;

  /// No description provided for @errTlsServerCertExpired.
  ///
  /// In en, this message translates to:
  /// **'The server certificate has expired or is not valid yet. Check this device\'s clock.'**
  String get errTlsServerCertExpired;

  /// No description provided for @errTlsClientCertRejected.
  ///
  /// In en, this message translates to:
  /// **'The server rejected the user certificate. It may be revoked, expired or from another server.'**
  String get errTlsClientCertRejected;

  /// No description provided for @errTlsHandshake.
  ///
  /// In en, this message translates to:
  /// **'TLS handshake failed.'**
  String get errTlsHandshake;

  /// No description provided for @errNetResolve.
  ///
  /// In en, this message translates to:
  /// **'Cannot find the server address.'**
  String get errNetResolve;

  /// No description provided for @errNetConnect.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the server. Check the address, port and network.'**
  String get errNetConnect;

  /// No description provided for @errNetTimeout.
  ///
  /// In en, this message translates to:
  /// **'The connection timed out.'**
  String get errNetTimeout;

  /// No description provided for @errNetClosed.
  ///
  /// In en, this message translates to:
  /// **'The server closed the connection.'**
  String get errNetClosed;

  /// No description provided for @errNetIo.
  ///
  /// In en, this message translates to:
  /// **'The connection was interrupted.'**
  String get errNetIo;

  /// No description provided for @errTakGeneric.
  ///
  /// In en, this message translates to:
  /// **'TAK error: {code}'**
  String errTakGeneric(String code);

  /// No description provided for @meshRadio.
  ///
  /// In en, this message translates to:
  /// **'Meshtastic radio'**
  String get meshRadio;

  /// No description provided for @meshUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This build does not include Meshtastic (see docs/PLATFORM-GAPS.md IOS-08).'**
  String get meshUnsupported;

  /// No description provided for @meshScan.
  ///
  /// In en, this message translates to:
  /// **'Find radios'**
  String get meshScan;

  /// No description provided for @meshScanning.
  ///
  /// In en, this message translates to:
  /// **'Searching for Meshtastic radios…'**
  String get meshScanning;

  /// No description provided for @meshNoRadios.
  ///
  /// In en, this message translates to:
  /// **'No radio found yet. Turn the radio on and disconnect it in the Meshtastic app.'**
  String get meshNoRadios;

  /// No description provided for @meshOneClientHint.
  ///
  /// In en, this message translates to:
  /// **'A radio accepts one Bluetooth app at a time. Disconnect it in the Meshtastic app first.'**
  String get meshOneClientHint;

  /// No description provided for @meshConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get meshConnect;

  /// No description provided for @meshDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get meshDisconnect;

  /// No description provided for @meshReconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get meshReconnect;

  /// No description provided for @meshStatusIdle.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get meshStatusIdle;

  /// No description provided for @meshStatusConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get meshStatusConnecting;

  /// No description provided for @meshStatusHandshaking.
  ///
  /// In en, this message translates to:
  /// **'Reading radio settings…'**
  String get meshStatusHandshaking;

  /// No description provided for @meshStatusReady.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get meshStatusReady;

  /// No description provided for @meshStatusReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Connection lost, retrying…'**
  String get meshStatusReconnecting;

  /// No description provided for @meshFirmware.
  ///
  /// In en, this message translates to:
  /// **'Firmware {version}'**
  String meshFirmware(String version);

  /// No description provided for @meshTakVersion.
  ///
  /// In en, this message translates to:
  /// **'TAK packets: V{version}'**
  String meshTakVersion(int version);

  /// No description provided for @meshRegion.
  ///
  /// In en, this message translates to:
  /// **'LoRa region'**
  String get meshRegion;

  /// No description provided for @meshRegionUnset.
  ///
  /// In en, this message translates to:
  /// **'Region not set: the radio will not transmit until you choose one.'**
  String get meshRegionUnset;

  /// No description provided for @meshRegionHint.
  ///
  /// In en, this message translates to:
  /// **'Make sure the region and power follow local regulations.'**
  String get meshRegionHint;

  /// No description provided for @meshDeviceRole.
  ///
  /// In en, this message translates to:
  /// **'Radio role'**
  String get meshDeviceRole;

  /// No description provided for @meshRoleClient.
  ///
  /// In en, this message translates to:
  /// **'Client (default)'**
  String get meshRoleClient;

  /// No description provided for @meshRoleClientMute.
  ///
  /// In en, this message translates to:
  /// **'Client, no relaying'**
  String get meshRoleClientMute;

  /// No description provided for @meshRoleTak.
  ///
  /// In en, this message translates to:
  /// **'TAK (with ATAK teammates)'**
  String get meshRoleTak;

  /// No description provided for @meshRoleTakTracker.
  ///
  /// In en, this message translates to:
  /// **'TAK tracker (vehicle or beacon)'**
  String get meshRoleTakTracker;

  /// No description provided for @meshRoleHint.
  ///
  /// In en, this message translates to:
  /// **'The radio restarts after a role change. TAK roles also write your team color and role to the radio.'**
  String get meshRoleHint;

  /// No description provided for @meshReportInterval.
  ///
  /// In en, this message translates to:
  /// **'Position broadcast interval'**
  String get meshReportInterval;

  /// No description provided for @meshIntervalSeconds.
  ///
  /// In en, this message translates to:
  /// **'{count} s'**
  String meshIntervalSeconds(int count);

  /// No description provided for @meshIntervalMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String meshIntervalMinutes(int count);

  /// No description provided for @meshReportHint.
  ///
  /// In en, this message translates to:
  /// **'Shorter intervals use more airtime and battery.'**
  String get meshReportHint;

  /// No description provided for @meshPreset.
  ///
  /// In en, this message translates to:
  /// **'Modem preset: {preset}'**
  String meshPreset(String preset);

  /// No description provided for @meshChannel.
  ///
  /// In en, this message translates to:
  /// **'Channel: {name}'**
  String meshChannel(String name);

  /// No description provided for @meshChannelDefault.
  ///
  /// In en, this message translates to:
  /// **'(default)'**
  String get meshChannelDefault;

  /// No description provided for @meshPublicKeyWarning.
  ///
  /// In en, this message translates to:
  /// **'This channel uses the public default key: anyone on the channel can read your position and messages.'**
  String get meshPublicKeyWarning;

  /// No description provided for @meshJoinChannel.
  ///
  /// In en, this message translates to:
  /// **'Join channel'**
  String get meshJoinChannel;

  /// No description provided for @meshScanQr.
  ///
  /// In en, this message translates to:
  /// **'Scan QR code'**
  String get meshScanQr;

  /// No description provided for @meshQrFromImage.
  ///
  /// In en, this message translates to:
  /// **'Read QR code from image'**
  String get meshQrFromImage;

  /// No description provided for @meshPasteUrl.
  ///
  /// In en, this message translates to:
  /// **'Paste channel link'**
  String get meshPasteUrl;

  /// No description provided for @meshNoQr.
  ///
  /// In en, this message translates to:
  /// **'No QR code found in the image.'**
  String get meshNoQr;

  /// No description provided for @meshJoinConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Join this channel?'**
  String get meshJoinConfirmTitle;

  /// No description provided for @meshJoinReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get meshJoinReplace;

  /// No description provided for @meshJoinAdd.
  ///
  /// In en, this message translates to:
  /// **'Add as secondary'**
  String get meshJoinAdd;

  /// No description provided for @meshJoinLoraWarning.
  ///
  /// In en, this message translates to:
  /// **'Replace also sets the radio\'s LoRa settings to {region} {preset}; without them you cannot hear this group.'**
  String meshJoinLoraWarning(String region, String preset);

  /// No description provided for @meshWritten.
  ///
  /// In en, this message translates to:
  /// **'Written to the radio. It may restart and reconnect.'**
  String get meshWritten;

  /// No description provided for @meshShareChannel.
  ///
  /// In en, this message translates to:
  /// **'Share channel'**
  String get meshShareChannel;

  /// No description provided for @meshShareHint.
  ///
  /// In en, this message translates to:
  /// **'The link contains the channel key. Only show it to your team and avoid photos of the screen.'**
  String get meshShareHint;

  /// No description provided for @meshCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get meshCopy;

  /// No description provided for @meshCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get meshCopied;

  /// No description provided for @meshSetName.
  ///
  /// In en, this message translates to:
  /// **'Set radio name to my callsign'**
  String get meshSetName;

  /// No description provided for @meshNodes.
  ///
  /// In en, this message translates to:
  /// **'Mesh nodes ({count})'**
  String meshNodes(int count);

  /// No description provided for @meshHops.
  ///
  /// In en, this message translates to:
  /// **'{count} hop(s)'**
  String meshHops(int count);

  /// No description provided for @meshUndecodable.
  ///
  /// In en, this message translates to:
  /// **'Received {count} TAK packet(s) that could not be read'**
  String meshUndecodable(int count);

  /// No description provided for @errMeshNotReady.
  ///
  /// In en, this message translates to:
  /// **'The radio is not connected yet.'**
  String get errMeshNotReady;

  /// No description provided for @errMeshChannelUrlInvalid.
  ///
  /// In en, this message translates to:
  /// **'Not a valid Meshtastic channel link.'**
  String get errMeshChannelUrlInvalid;

  /// No description provided for @errMeshNoFreeChannel.
  ///
  /// In en, this message translates to:
  /// **'The radio has no free channel slot. Use Replace instead.'**
  String get errMeshNoFreeChannel;

  /// No description provided for @errMeshTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Too long for one mesh message (limit 200 bytes).'**
  String get errMeshTooLarge;

  /// No description provided for @errBleOff.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is off.'**
  String get errBleOff;

  /// No description provided for @errBleUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This device does not support Bluetooth LE.'**
  String get errBleUnsupported;

  /// No description provided for @errBlePermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth permission was denied.'**
  String get errBlePermissionDenied;

  /// No description provided for @errBleConnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to the radio. Make sure no other app is connected to it.'**
  String get errBleConnectFailed;

  /// No description provided for @errBleConnectionLost.
  ///
  /// In en, this message translates to:
  /// **'Lost the connection to the radio.'**
  String get errBleConnectionLost;

  /// No description provided for @errBleScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth scan failed.'**
  String get errBleScanFailed;

  /// No description provided for @errMeshGeneric.
  ///
  /// In en, this message translates to:
  /// **'Mesh error: {code}'**
  String errMeshGeneric(String code);

  /// No description provided for @navigation.
  ///
  /// In en, this message translates to:
  /// **'Navigation'**
  String get navigation;

  /// No description provided for @navHere.
  ///
  /// In en, this message translates to:
  /// **'Navigate here'**
  String get navHere;

  /// No description provided for @navModeDrive.
  ///
  /// In en, this message translates to:
  /// **'Drive'**
  String get navModeDrive;

  /// No description provided for @navModeWalk.
  ///
  /// In en, this message translates to:
  /// **'Walk'**
  String get navModeWalk;

  /// No description provided for @navPlanning.
  ///
  /// In en, this message translates to:
  /// **'Finding a route…'**
  String get navPlanning;

  /// No description provided for @navStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get navStart;

  /// No description provided for @navStop.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get navStop;

  /// No description provided for @navClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get navClose;

  /// No description provided for @navArrivedTitle.
  ///
  /// In en, this message translates to:
  /// **'You have arrived'**
  String get navArrivedTitle;

  /// No description provided for @navSummary.
  ///
  /// In en, this message translates to:
  /// **'{distance} · {duration}'**
  String navSummary(String distance, String duration);

  /// No description provided for @navEta.
  ///
  /// In en, this message translates to:
  /// **'ETA {time}'**
  String navEta(String time);

  /// No description provided for @navSourceOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline road data'**
  String get navSourceOffline;

  /// No description provided for @navSourceOnline.
  ///
  /// In en, this message translates to:
  /// **'Online route'**
  String get navSourceOnline;

  /// No description provided for @navSharing.
  ///
  /// In en, this message translates to:
  /// **'Shared with team'**
  String get navSharing;

  /// No description provided for @navShareToggle.
  ///
  /// In en, this message translates to:
  /// **'Share route and ETA with team'**
  String get navShareToggle;

  /// No description provided for @navShareHint.
  ///
  /// In en, this message translates to:
  /// **'Sent over TAK Server and Mesh; ATAK users see it as a route.'**
  String get navShareHint;

  /// No description provided for @navAutoRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from team maps on arrival or when ended'**
  String get navAutoRemove;

  /// No description provided for @navArriveRadius.
  ///
  /// In en, this message translates to:
  /// **'Arrival distance'**
  String get navArriveRadius;

  /// No description provided for @navVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice guidance'**
  String get navVoice;

  /// No description provided for @navOfflineOnly.
  ///
  /// In en, this message translates to:
  /// **'Offline routing only'**
  String get navOfflineOnly;

  /// No description provided for @navOfflineOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Never use the online routing service, even when no offline road data covers the route.'**
  String get navOfflineOnlyHint;

  /// No description provided for @navLongPressHint.
  ///
  /// In en, this message translates to:
  /// **'Tip: long-press anywhere on the map to navigate there or drop a marker.'**
  String get navLongPressHint;

  /// No description provided for @navRerouted.
  ///
  /// In en, this message translates to:
  /// **'Rerouting'**
  String get navRerouted;

  /// No description provided for @navArrived.
  ///
  /// In en, this message translates to:
  /// **'You have arrived'**
  String get navArrived;

  /// No description provided for @navActionDepart.
  ///
  /// In en, this message translates to:
  /// **'head out'**
  String get navActionDepart;

  /// No description provided for @navActionArrive.
  ///
  /// In en, this message translates to:
  /// **'arrive at destination'**
  String get navActionArrive;

  /// No description provided for @navActionRoundabout.
  ///
  /// In en, this message translates to:
  /// **'at the roundabout, take exit {exit}'**
  String navActionRoundabout(int exit);

  /// No description provided for @navActionRampOn.
  ///
  /// In en, this message translates to:
  /// **'take the ramp'**
  String get navActionRampOn;

  /// No description provided for @navActionRampOff.
  ///
  /// In en, this message translates to:
  /// **'take the exit'**
  String get navActionRampOff;

  /// No description provided for @navActionMerge.
  ///
  /// In en, this message translates to:
  /// **'merge'**
  String get navActionMerge;

  /// No description provided for @navActionKeepLeft.
  ///
  /// In en, this message translates to:
  /// **'keep left'**
  String get navActionKeepLeft;

  /// No description provided for @navActionKeepRight.
  ///
  /// In en, this message translates to:
  /// **'keep right'**
  String get navActionKeepRight;

  /// No description provided for @navActionContinue.
  ///
  /// In en, this message translates to:
  /// **'continue straight'**
  String get navActionContinue;

  /// No description provided for @navActionSlightLeft.
  ///
  /// In en, this message translates to:
  /// **'bear left'**
  String get navActionSlightLeft;

  /// No description provided for @navActionLeft.
  ///
  /// In en, this message translates to:
  /// **'turn left'**
  String get navActionLeft;

  /// No description provided for @navActionSharpLeft.
  ///
  /// In en, this message translates to:
  /// **'turn sharp left'**
  String get navActionSharpLeft;

  /// No description provided for @navActionSlightRight.
  ///
  /// In en, this message translates to:
  /// **'bear right'**
  String get navActionSlightRight;

  /// No description provided for @navActionRight.
  ///
  /// In en, this message translates to:
  /// **'turn right'**
  String get navActionRight;

  /// No description provided for @navActionSharpRight.
  ///
  /// In en, this message translates to:
  /// **'turn sharp right'**
  String get navActionSharpRight;

  /// No description provided for @navActionUTurn.
  ///
  /// In en, this message translates to:
  /// **'make a U-turn'**
  String get navActionUTurn;

  /// No description provided for @navOnto.
  ///
  /// In en, this message translates to:
  /// **'{action} onto {road}'**
  String navOnto(String action, String road);

  /// No description provided for @navInDistance.
  ///
  /// In en, this message translates to:
  /// **'in {distance}, {instruction}'**
  String navInDistance(String distance, String instruction);

  /// No description provided for @distanceMeters.
  ///
  /// In en, this message translates to:
  /// **'{meters} m'**
  String distanceMeters(int meters);

  /// No description provided for @distanceKm.
  ///
  /// In en, this message translates to:
  /// **'{km} km'**
  String distanceKm(String km);

  /// No description provided for @durationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String durationMinutes(int minutes);

  /// No description provided for @durationHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String durationHoursMinutes(int hours, int minutes);

  /// No description provided for @teamRouteInfo.
  ///
  /// In en, this message translates to:
  /// **'{name}: ETA {time}, {distance} left'**
  String teamRouteInfo(String name, String time, String distance);

  /// No description provided for @teamRouteNoProgress.
  ///
  /// In en, this message translates to:
  /// **'{name} (route)'**
  String teamRouteNoProgress(String name);

  /// No description provided for @routingData.
  ///
  /// In en, this message translates to:
  /// **'Offline road data'**
  String get routingData;

  /// No description provided for @routingDataHint.
  ///
  /// In en, this message translates to:
  /// **'Road data on the phone lets you plan drive and walk routes without internet.'**
  String get routingDataHint;

  /// No description provided for @routingDownloadView.
  ///
  /// In en, this message translates to:
  /// **'Download roads for current map view'**
  String get routingDownloadView;

  /// No description provided for @routingImportPbf.
  ///
  /// In en, this message translates to:
  /// **'Import .osm.pbf file'**
  String get routingImportPbf;

  /// No description provided for @routingImportPbfHint.
  ///
  /// In en, this message translates to:
  /// **'For fully offline use: a PBF file you already have is cut to the current map view.'**
  String get routingImportPbfHint;

  /// No description provided for @routingAreaName.
  ///
  /// In en, this message translates to:
  /// **'Area name'**
  String get routingAreaName;

  /// No description provided for @routingDefaultName.
  ///
  /// In en, this message translates to:
  /// **'Roads {date}'**
  String routingDefaultName(String date);

  /// No description provided for @routingPhaseIndex.
  ///
  /// In en, this message translates to:
  /// **'Finding download region…'**
  String get routingPhaseIndex;

  /// No description provided for @routingPhaseDownload.
  ///
  /// In en, this message translates to:
  /// **'Downloading {source} road data…'**
  String routingPhaseDownload(String source);

  /// No description provided for @routingPhaseWays.
  ///
  /// In en, this message translates to:
  /// **'Reading roads…'**
  String get routingPhaseWays;

  /// No description provided for @routingPhaseNodes.
  ///
  /// In en, this message translates to:
  /// **'Reading coordinates…'**
  String get routingPhaseNodes;

  /// No description provided for @routingPhaseBuild.
  ///
  /// In en, this message translates to:
  /// **'Building route data…'**
  String get routingPhaseBuild;

  /// No description provided for @routingAreaInfo.
  ///
  /// In en, this message translates to:
  /// **'{size} · {source}'**
  String routingAreaInfo(String size, String source);

  /// No description provided for @routingNoAreas.
  ///
  /// In en, this message translates to:
  /// **'No offline road data yet.'**
  String get routingNoAreas;

  /// No description provided for @routingDownloadNote.
  ///
  /// In en, this message translates to:
  /// **'The phone downloads the whole region that contains the view (for example, a whole country, a few hundred MB), keeps only the view\'s roads and deletes the rest. Use Wi-Fi.'**
  String get routingDownloadNote;

  /// No description provided for @routingDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete road data \"{name}\"?'**
  String routingDeleteConfirm(String name);

  /// No description provided for @bgNotificationNav.
  ///
  /// In en, this message translates to:
  /// **'Navigating: following your route.'**
  String get bgNotificationNav;

  /// No description provided for @errRouteNoLocation.
  ///
  /// In en, this message translates to:
  /// **'Your location is not available. Turn on location and try again.'**
  String get errRouteNoLocation;

  /// No description provided for @errRouteNoData.
  ///
  /// In en, this message translates to:
  /// **'No offline road data covers this route. Download road data or turn off \"Offline routing only\".'**
  String get errRouteNoData;

  /// No description provided for @errRouteNoRoadNear.
  ///
  /// In en, this message translates to:
  /// **'No road near the start or destination.'**
  String get errRouteNoRoadNear;

  /// No description provided for @errRouteNotFound.
  ///
  /// In en, this message translates to:
  /// **'No route found between these points.'**
  String get errRouteNotFound;

  /// No description provided for @errRouteOnlineFailed.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the online routing service.'**
  String get errRouteOnlineFailed;

  /// No description provided for @errRouteOnlineNoRoute.
  ///
  /// In en, this message translates to:
  /// **'The online routing service found no route.'**
  String get errRouteOnlineNoRoute;

  /// No description provided for @errRouteOnlineInvalid.
  ///
  /// In en, this message translates to:
  /// **'The online routing service returned invalid data.'**
  String get errRouteOnlineInvalid;

  /// No description provided for @errRouteAreaTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Area too large (at most 3° × 3°). Zoom in and try again.'**
  String get errRouteAreaTooLarge;

  /// No description provided for @errRouteEmptyArea.
  ///
  /// In en, this message translates to:
  /// **'No roads in this area.'**
  String get errRouteEmptyArea;

  /// No description provided for @errRouteNoRegion.
  ///
  /// In en, this message translates to:
  /// **'No downloadable region covers this area.'**
  String get errRouteNoRegion;

  /// No description provided for @errRouteDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed. Check the connection and try again.'**
  String get errRouteDownloadFailed;

  /// No description provided for @errRouteCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled.'**
  String get errRouteCancelled;

  /// No description provided for @errRoutePbfInvalid.
  ///
  /// In en, this message translates to:
  /// **'Not a valid .osm.pbf file.'**
  String get errRoutePbfInvalid;

  /// No description provided for @errRouteDataInvalid.
  ///
  /// In en, this message translates to:
  /// **'The road data file is damaged. Delete it and download again.'**
  String get errRouteDataInvalid;

  /// No description provided for @errRouteIo.
  ///
  /// In en, this message translates to:
  /// **'Cannot read or write road data on this device.'**
  String get errRouteIo;

  /// No description provided for @errRouteGeneric.
  ///
  /// In en, this message translates to:
  /// **'Routing error ({code})'**
  String errRouteGeneric(String code);

  /// No description provided for @aboutAndUpdates.
  ///
  /// In en, this message translates to:
  /// **'About & updates'**
  String get aboutAndUpdates;

  /// No description provided for @updVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String updVersion(String version);

  /// No description provided for @updVersionUnknown.
  ///
  /// In en, this message translates to:
  /// **'Version unknown'**
  String get updVersionUnknown;

  /// No description provided for @updCheckNow.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get updCheckNow;

  /// No description provided for @updChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get updChecking;

  /// No description provided for @updUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You have the latest version.'**
  String get updUpToDate;

  /// No description provided for @updAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get updAvailableTitle;

  /// No description provided for @updAvailable.
  ///
  /// In en, this message translates to:
  /// **'NexTAK {version} is available (you have {current}).'**
  String updAvailable(String version, String current);

  /// No description provided for @updDownloadInstall.
  ///
  /// In en, this message translates to:
  /// **'Download and install'**
  String get updDownloadInstall;

  /// No description provided for @updLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get updLater;

  /// No description provided for @updDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading… {percent}%'**
  String updDownloading(String percent);

  /// No description provided for @updDownloadingUnknown.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get updDownloadingUnknown;

  /// No description provided for @updInstall.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get updInstall;

  /// No description provided for @updInstalling.
  ///
  /// In en, this message translates to:
  /// **'Follow the Android installer to finish. NexTAK restarts after the update.'**
  String get updInstalling;

  /// No description provided for @updNeedsPermission.
  ///
  /// In en, this message translates to:
  /// **'Allow NexTAK to install apps in the screen that opened, then come back and tap Install.'**
  String get updNeedsPermission;

  /// No description provided for @updAutoCheck.
  ///
  /// In en, this message translates to:
  /// **'Check for updates when the app starts'**
  String get updAutoCheck;

  /// No description provided for @updAutoCheckHint.
  ///
  /// In en, this message translates to:
  /// **'Uses one small request to GitHub. Failures while offline are ignored.'**
  String get updAutoCheckHint;

  /// No description provided for @updLastChecked.
  ///
  /// In en, this message translates to:
  /// **'Last checked {time}'**
  String updLastChecked(String time);

  /// No description provided for @updReleaseNotes.
  ///
  /// In en, this message translates to:
  /// **'What\'s new'**
  String get updReleaseNotes;

  /// No description provided for @updSource.
  ///
  /// In en, this message translates to:
  /// **'Updates and source code: {url}'**
  String updSource(String url);

  /// No description provided for @updUnsupported.
  ///
  /// In en, this message translates to:
  /// **'In-app updates are only available on Android. Get new versions from {url}.'**
  String updUnsupported(String url);

  /// No description provided for @updLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open source licenses'**
  String get updLicenses;

  /// No description provided for @updErrNetwork.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach GitHub. Check the connection and try again.'**
  String get updErrNetwork;

  /// No description provided for @updErrNoRelease.
  ///
  /// In en, this message translates to:
  /// **'No release has been published yet.'**
  String get updErrNoRelease;

  /// No description provided for @updErrNoCompatibleBuild.
  ///
  /// In en, this message translates to:
  /// **'Version {version} has no build for this device.'**
  String updErrNoCompatibleBuild(String version);

  /// No description provided for @updErrNoChecksum.
  ///
  /// In en, this message translates to:
  /// **'This release has no checksum, so it will not be installed.'**
  String get updErrNoChecksum;

  /// No description provided for @updErrDownload.
  ///
  /// In en, this message translates to:
  /// **'Download failed. Check the connection and try again.'**
  String get updErrDownload;

  /// No description provided for @updErrHashMismatch.
  ///
  /// In en, this message translates to:
  /// **'The downloaded file is damaged or was altered. It was deleted; try again.'**
  String get updErrHashMismatch;

  /// No description provided for @updErrNotApk.
  ///
  /// In en, this message translates to:
  /// **'The downloaded file is not a valid NexTAK app.'**
  String get updErrNotApk;

  /// No description provided for @updErrWrongPackage.
  ///
  /// In en, this message translates to:
  /// **'The downloaded file is a different app. It was not installed.'**
  String get updErrWrongPackage;

  /// No description provided for @updErrNotNewer.
  ///
  /// In en, this message translates to:
  /// **'The downloaded version is not newer than the installed one.'**
  String get updErrNotNewer;

  /// No description provided for @updErrSignatureMismatch.
  ///
  /// In en, this message translates to:
  /// **'This copy of NexTAK was not signed with the release key (for example a test build), so Android cannot update it. Uninstall NexTAK once, then install the latest version from {url}. Settings and imported files are lost.'**
  String updErrSignatureMismatch(String url);

  /// No description provided for @updErrInstallFailed.
  ///
  /// In en, this message translates to:
  /// **'Cannot open the Android installer.'**
  String get updErrInstallFailed;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get languageSystem;

  /// No description provided for @languageSystemCurrent.
  ///
  /// In en, this message translates to:
  /// **'Follow system (now: {language})'**
  String languageSystemCurrent(String language);

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageTraditionalChinese.
  ///
  /// In en, this message translates to:
  /// **'繁體中文'**
  String get languageTraditionalChinese;

  /// No description provided for @languageNote.
  ///
  /// In en, this message translates to:
  /// **'Outgoing reports and messages to other TAK apps always use standard English abbreviations, whatever language you pick here.'**
  String get languageNote;

  /// No description provided for @errCotXml.
  ///
  /// In en, this message translates to:
  /// **'The CoT message is not valid XML.'**
  String get errCotXml;

  /// No description provided for @errCotMissingEvent.
  ///
  /// In en, this message translates to:
  /// **'The CoT message has no <event> element.'**
  String get errCotMissingEvent;

  /// No description provided for @errCotMissingAttribute.
  ///
  /// In en, this message translates to:
  /// **'The CoT message is missing a required field.'**
  String get errCotMissingAttribute;

  /// No description provided for @errCotMissingPoint.
  ///
  /// In en, this message translates to:
  /// **'The CoT message has no position (<point>).'**
  String get errCotMissingPoint;

  /// No description provided for @errCotInvalidValue.
  ///
  /// In en, this message translates to:
  /// **'The CoT message has an invalid value.'**
  String get errCotInvalidValue;

  /// No description provided for @errCotGeneric.
  ///
  /// In en, this message translates to:
  /// **'CoT error: {code}'**
  String errCotGeneric(String code);

  /// No description provided for @takTeam.
  ///
  /// In en, this message translates to:
  /// **'Team color'**
  String get takTeam;

  /// No description provided for @takRole.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get takRole;

  /// No description provided for @takTeamHint.
  ///
  /// In en, this message translates to:
  /// **'Shown to teammates in TAK apps and over Mesh. Use the same color as your team.'**
  String get takTeamHint;

  /// No description provided for @teamWhite.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get teamWhite;

  /// No description provided for @teamYellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get teamYellow;

  /// No description provided for @teamOrange.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get teamOrange;

  /// No description provided for @teamMagenta.
  ///
  /// In en, this message translates to:
  /// **'Magenta'**
  String get teamMagenta;

  /// No description provided for @teamRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get teamRed;

  /// No description provided for @teamMaroon.
  ///
  /// In en, this message translates to:
  /// **'Maroon'**
  String get teamMaroon;

  /// No description provided for @teamPurple.
  ///
  /// In en, this message translates to:
  /// **'Purple'**
  String get teamPurple;

  /// No description provided for @teamDarkBlue.
  ///
  /// In en, this message translates to:
  /// **'Dark Blue'**
  String get teamDarkBlue;

  /// No description provided for @teamBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get teamBlue;

  /// No description provided for @teamCyan.
  ///
  /// In en, this message translates to:
  /// **'Cyan'**
  String get teamCyan;

  /// No description provided for @teamTeal.
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get teamTeal;

  /// No description provided for @teamGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get teamGreen;

  /// No description provided for @teamDarkGreen.
  ///
  /// In en, this message translates to:
  /// **'Dark Green'**
  String get teamDarkGreen;

  /// No description provided for @teamBrown.
  ///
  /// In en, this message translates to:
  /// **'Brown'**
  String get teamBrown;

  /// No description provided for @roleTeamMember.
  ///
  /// In en, this message translates to:
  /// **'Team Member'**
  String get roleTeamMember;

  /// No description provided for @roleTeamLead.
  ///
  /// In en, this message translates to:
  /// **'Team Lead'**
  String get roleTeamLead;

  /// No description provided for @roleHq.
  ///
  /// In en, this message translates to:
  /// **'HQ'**
  String get roleHq;

  /// No description provided for @roleSniper.
  ///
  /// In en, this message translates to:
  /// **'Sniper'**
  String get roleSniper;

  /// No description provided for @roleMedic.
  ///
  /// In en, this message translates to:
  /// **'Medic'**
  String get roleMedic;

  /// No description provided for @roleForwardObserver.
  ///
  /// In en, this message translates to:
  /// **'Forward Observer'**
  String get roleForwardObserver;

  /// No description provided for @roleRto.
  ///
  /// In en, this message translates to:
  /// **'RTO (radio operator)'**
  String get roleRto;

  /// No description provided for @roleK9.
  ///
  /// In en, this message translates to:
  /// **'K9'**
  String get roleK9;

  /// No description provided for @unitTeamRole.
  ///
  /// In en, this message translates to:
  /// **'{team} · {role}'**
  String unitTeamRole(String team, String role);

  /// No description provided for @markerAddHere.
  ///
  /// In en, this message translates to:
  /// **'Add marker here'**
  String get markerAddHere;

  /// No description provided for @markerNew.
  ///
  /// In en, this message translates to:
  /// **'New marker'**
  String get markerNew;

  /// No description provided for @markerEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit marker'**
  String get markerEdit;

  /// No description provided for @markerName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get markerName;

  /// No description provided for @markerRemarks.
  ///
  /// In en, this message translates to:
  /// **'Remarks'**
  String get markerRemarks;

  /// No description provided for @markerSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get markerSave;

  /// No description provided for @markerFriendly.
  ///
  /// In en, this message translates to:
  /// **'Friendly'**
  String get markerFriendly;

  /// No description provided for @markerHostile.
  ///
  /// In en, this message translates to:
  /// **'Hostile'**
  String get markerHostile;

  /// No description provided for @markerNeutral.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get markerNeutral;

  /// No description provided for @markerUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get markerUnknown;

  /// No description provided for @markerDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}? It is also removed from teammates\' maps.'**
  String markerDeleteConfirm(String name);

  /// No description provided for @markerBy.
  ///
  /// In en, this message translates to:
  /// **'Placed by {callsign}'**
  String markerBy(String callsign);

  /// No description provided for @markerShared.
  ///
  /// In en, this message translates to:
  /// **'Shared with connected teammates'**
  String get markerShared;

  /// No description provided for @markerLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone; shared when you connect to a TAK Server or radio'**
  String get markerLocalOnly;

  /// No description provided for @navHereDrive.
  ///
  /// In en, this message translates to:
  /// **'Drive here'**
  String get navHereDrive;

  /// No description provided for @navHereWalk.
  ///
  /// In en, this message translates to:
  /// **'Walk here'**
  String get navHereWalk;

  /// No description provided for @exercise.
  ///
  /// In en, this message translates to:
  /// **'Exercise'**
  String get exercise;

  /// No description provided for @exerciseCreate.
  ///
  /// In en, this message translates to:
  /// **'Create exercise (I\'m the referee)'**
  String get exerciseCreate;

  /// No description provided for @exerciseJoin.
  ///
  /// In en, this message translates to:
  /// **'Scan to join an exercise'**
  String get exerciseJoin;

  /// No description provided for @exerciseName.
  ///
  /// In en, this message translates to:
  /// **'Exercise name'**
  String get exerciseName;

  /// No description provided for @exerciseReviveTime.
  ///
  /// In en, this message translates to:
  /// **'Revive time'**
  String get exerciseReviveTime;

  /// No description provided for @exerciseBleedOut.
  ///
  /// In en, this message translates to:
  /// **'Downed becomes KIA after'**
  String get exerciseBleedOut;

  /// No description provided for @exerciseBleedOutOff.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get exerciseBleedOutOff;

  /// No description provided for @exerciseCreateHint.
  ///
  /// In en, this message translates to:
  /// **'Revive and KIA times apply to everyone. Only this device can make referee calls.'**
  String get exerciseCreateHint;

  /// No description provided for @exerciseJoinQr.
  ///
  /// In en, this message translates to:
  /// **'Join QR code'**
  String get exerciseJoinQr;

  /// No description provided for @exerciseJoinQrHint.
  ///
  /// In en, this message translates to:
  /// **'Players scan this to join. Scanning it does not give referee rights.'**
  String get exerciseJoinQrHint;

  /// No description provided for @exerciseYouAreReferee.
  ///
  /// In en, this message translates to:
  /// **'You are the referee'**
  String get exerciseYouAreReferee;

  /// No description provided for @exerciseSettingsSummary.
  ///
  /// In en, this message translates to:
  /// **'Revive {revive} · KIA {bleed}'**
  String exerciseSettingsSummary(String revive, String bleed);

  /// No description provided for @exerciseMyState.
  ///
  /// In en, this message translates to:
  /// **'My status: {state}'**
  String exerciseMyState(String state);

  /// No description provided for @casualtyAlive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get casualtyAlive;

  /// No description provided for @casualtyDowned.
  ///
  /// In en, this message translates to:
  /// **'Downed'**
  String get casualtyDowned;

  /// No description provided for @casualtyReviving.
  ///
  /// In en, this message translates to:
  /// **'Being revived'**
  String get casualtyReviving;

  /// No description provided for @casualtyKia.
  ///
  /// In en, this message translates to:
  /// **'KIA'**
  String get casualtyKia;

  /// No description provided for @exerciseMarkDowned.
  ///
  /// In en, this message translates to:
  /// **'I\'m down'**
  String get exerciseMarkDowned;

  /// No description provided for @exerciseMarkDownedConfirm.
  ///
  /// In en, this message translates to:
  /// **'Mark yourself as downed? Only a teammate scanning your QR code or the referee can bring you back.'**
  String get exerciseMarkDownedConfirm;

  /// No description provided for @exerciseScanRevive.
  ///
  /// In en, this message translates to:
  /// **'Scan to revive a teammate'**
  String get exerciseScanRevive;

  /// No description provided for @exerciseReviveStarted.
  ///
  /// In en, this message translates to:
  /// **'Revive started: {time}'**
  String exerciseReviveStarted(String time);

  /// No description provided for @exerciseScanInvalid.
  ///
  /// In en, this message translates to:
  /// **'This is not a NexTAK revive QR code.'**
  String get exerciseScanInvalid;

  /// No description provided for @exerciseScanOther.
  ///
  /// In en, this message translates to:
  /// **'This teammate is in another exercise.'**
  String get exerciseScanOther;

  /// No description provided for @exerciseScanSelf.
  ///
  /// In en, this message translates to:
  /// **'You cannot revive yourself.'**
  String get exerciseScanSelf;

  /// No description provided for @exerciseScanNotAlive.
  ///
  /// In en, this message translates to:
  /// **'You must be active to revive others.'**
  String get exerciseScanNotAlive;

  /// No description provided for @exerciseNotJoined.
  ///
  /// In en, this message translates to:
  /// **'Join an exercise first.'**
  String get exerciseNotJoined;

  /// No description provided for @exerciseJoinInvalid.
  ///
  /// In en, this message translates to:
  /// **'This is not a NexTAK exercise QR code.'**
  String get exerciseJoinInvalid;

  /// No description provided for @exerciseLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave exercise'**
  String get exerciseLeave;

  /// No description provided for @exerciseLeaveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Leave the exercise? Your exercise status on this device is cleared.'**
  String get exerciseLeaveConfirm;

  /// No description provided for @exercisePlayers.
  ///
  /// In en, this message translates to:
  /// **'Players'**
  String get exercisePlayers;

  /// No description provided for @exerciseRefDown.
  ///
  /// In en, this message translates to:
  /// **'Mark downed'**
  String get exerciseRefDown;

  /// No description provided for @exerciseRefKia.
  ///
  /// In en, this message translates to:
  /// **'Mark KIA'**
  String get exerciseRefKia;

  /// No description provided for @exerciseRefRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get exerciseRefRestore;

  /// No description provided for @exerciseLog.
  ///
  /// In en, this message translates to:
  /// **'Log'**
  String get exerciseLog;

  /// No description provided for @exerciseLogRevive.
  ///
  /// In en, this message translates to:
  /// **'revive scan'**
  String get exerciseLogRevive;

  /// No description provided for @exerciseDownedTitle.
  ///
  /// In en, this message translates to:
  /// **'You are down'**
  String get exerciseDownedTitle;

  /// No description provided for @exerciseDownedHint.
  ///
  /// In en, this message translates to:
  /// **'Ask a teammate to scan this QR code. You are active again {time} after the scan.'**
  String exerciseDownedHint(String time);

  /// No description provided for @exerciseBleedOutIn.
  ///
  /// In en, this message translates to:
  /// **'KIA in {time}'**
  String exerciseBleedOutIn(String time);

  /// No description provided for @exerciseRevivingIn.
  ///
  /// In en, this message translates to:
  /// **'Active again in {time}'**
  String exerciseRevivingIn(String time);

  /// No description provided for @exerciseKiaHint.
  ///
  /// In en, this message translates to:
  /// **'Only the referee can bring you back.'**
  String get exerciseKiaHint;

  /// No description provided for @exerciseRescuing.
  ///
  /// In en, this message translates to:
  /// **'Reviving {name}: {time} left'**
  String exerciseRescuing(String name, String time);

  /// No description provided for @durationSeconds.
  ///
  /// In en, this message translates to:
  /// **'{count} s'**
  String durationSeconds(int count);

  /// No description provided for @exerciseMe.
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get exerciseMe;

  /// No description provided for @navLinks.
  ///
  /// In en, this message translates to:
  /// **'Links'**
  String get navLinks;

  /// No description provided for @navMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// No description provided for @markAtCrosshair.
  ///
  /// In en, this message translates to:
  /// **'Mark'**
  String get markAtCrosshair;

  /// No description provided for @locateMe.
  ///
  /// In en, this message translates to:
  /// **'My location'**
  String get locateMe;

  /// Tooltip of the map button that tilts the map to show 3D buildings
  ///
  /// In en, this message translates to:
  /// **'3D view (buildings show on OpenFreeMap Liberty; two-finger drag also tilts)'**
  String get view3d;

  /// No description provided for @view2d.
  ///
  /// In en, this message translates to:
  /// **'Flat view'**
  String get view2d;

  /// No description provided for @locationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No location fix yet. Check that location is on and allowed.'**
  String get locationUnavailable;

  /// No description provided for @devTools.
  ///
  /// In en, this message translates to:
  /// **'Developer tools'**
  String get devTools;

  /// No description provided for @devToolsNote.
  ///
  /// In en, this message translates to:
  /// **'Self-tests for troubleshooting. Not needed for normal use.'**
  String get devToolsNote;

  /// No description provided for @settingsLinks.
  ///
  /// In en, this message translates to:
  /// **'Links'**
  String get settingsLinks;

  /// No description provided for @settingsMap.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get settingsMap;

  /// No description provided for @updateAvailableShort.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get updateAvailableShort;

  /// No description provided for @meshNeedsRegionShort.
  ///
  /// In en, this message translates to:
  /// **'Connected, region not set'**
  String get meshNeedsRegionShort;

  /// No description provided for @linksNote.
  ///
  /// In en, this message translates to:
  /// **'TAK Server and Mesh can run at the same time. Teammates from both appear on the same map.'**
  String get linksNote;

  /// No description provided for @navCenterDrive.
  ///
  /// In en, this message translates to:
  /// **'Drive to crosshair'**
  String get navCenterDrive;

  /// No description provided for @navCenterWalk.
  ///
  /// In en, this message translates to:
  /// **'Walk to crosshair'**
  String get navCenterWalk;

  /// No description provided for @navToMarker.
  ///
  /// In en, this message translates to:
  /// **'Go to my marker'**
  String get navToMarker;

  /// No description provided for @navSettingsAndData.
  ///
  /// In en, this message translates to:
  /// **'Navigation settings and offline roads'**
  String get navSettingsAndData;

  /// No description provided for @emergency.
  ///
  /// In en, this message translates to:
  /// **'Emergency'**
  String get emergency;

  /// No description provided for @emergencyAlert911.
  ///
  /// In en, this message translates to:
  /// **'911 alert'**
  String get emergencyAlert911;

  /// No description provided for @emergencyInContact.
  ///
  /// In en, this message translates to:
  /// **'In contact'**
  String get emergencyInContact;

  /// No description provided for @emergencyRingTheBell.
  ///
  /// In en, this message translates to:
  /// **'Ring the bell'**
  String get emergencyRingTheBell;

  /// No description provided for @emergencyGeofence.
  ///
  /// In en, this message translates to:
  /// **'Geofence breached'**
  String get emergencyGeofence;

  /// No description provided for @emergencyCustom.
  ///
  /// In en, this message translates to:
  /// **'Emergency'**
  String get emergencyCustom;

  /// No description provided for @emergencyHint.
  ///
  /// In en, this message translates to:
  /// **'Press and hold to send. The alert repeats every 30 s with your position until you cancel it. ATAK teammates see it too.'**
  String get emergencyHint;

  /// No description provided for @emergencyActive.
  ///
  /// In en, this message translates to:
  /// **'Sending: {kind}'**
  String emergencyActive(String kind);

  /// No description provided for @emergencyCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel alert'**
  String get emergencyCancel;

  /// No description provided for @emergencyIncoming.
  ///
  /// In en, this message translates to:
  /// **'Teammate alerts'**
  String get emergencyIncoming;

  /// No description provided for @emergencyFrom.
  ///
  /// In en, this message translates to:
  /// **'{callsign}: {kind}'**
  String emergencyFrom(String callsign, String kind);

  /// No description provided for @emergencyNoLink.
  ///
  /// In en, this message translates to:
  /// **'Not connected. The alert is sent as soon as TAK Server or Mesh connects.'**
  String get emergencyNoLink;

  /// No description provided for @emergencyDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get emergencyDismiss;

  /// No description provided for @emergencyNone.
  ///
  /// In en, this message translates to:
  /// **'No alerts.'**
  String get emergencyNone;

  /// No description provided for @emergencyNotDelivered.
  ///
  /// In en, this message translates to:
  /// **'The alert reached no network. Mesh needs a TAK (V2) network; check the link.'**
  String get emergencyNotDelivered;

  /// No description provided for @emergencyNoPosition.
  ///
  /// In en, this message translates to:
  /// **'Position unknown'**
  String get emergencyNoPosition;

  /// No description provided for @missionTitle.
  ///
  /// In en, this message translates to:
  /// **'Mission'**
  String get missionTitle;

  /// No description provided for @missionNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started yet'**
  String get missionNotStarted;

  /// No description provided for @missionRunning.
  ///
  /// In en, this message translates to:
  /// **'Running · {remaining} left'**
  String missionRunning(String remaining);

  /// No description provided for @missionEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get missionEnded;

  /// No description provided for @missionFree.
  ///
  /// In en, this message translates to:
  /// **'No time limit (the referee has not started a mission)'**
  String get missionFree;

  /// No description provided for @missionScan.
  ///
  /// In en, this message translates to:
  /// **'Scan objective'**
  String get missionScan;

  /// No description provided for @missionScores.
  ///
  /// In en, this message translates to:
  /// **'Scores'**
  String get missionScores;

  /// No description provided for @missionClaimLine.
  ///
  /// In en, this message translates to:
  /// **'{name}: {who} (+{points})'**
  String missionClaimLine(String name, String who, int points);

  /// No description provided for @missionStart.
  ///
  /// In en, this message translates to:
  /// **'Start mission'**
  String get missionStart;

  /// No description provided for @missionEnd.
  ///
  /// In en, this message translates to:
  /// **'End mission'**
  String get missionEnd;

  /// No description provided for @missionLimit.
  ///
  /// In en, this message translates to:
  /// **'Time limit'**
  String get missionLimit;

  /// No description provided for @missionObjectives.
  ///
  /// In en, this message translates to:
  /// **'Objectives (print the QR codes and place them)'**
  String get missionObjectives;

  /// No description provided for @missionAddObjective.
  ///
  /// In en, this message translates to:
  /// **'Add objective'**
  String get missionAddObjective;

  /// No description provided for @missionObjectiveName.
  ///
  /// In en, this message translates to:
  /// **'Name (e.g. classified documents, capture the VIP)'**
  String get missionObjectiveName;

  /// No description provided for @missionPoints.
  ///
  /// In en, this message translates to:
  /// **'Points'**
  String get missionPoints;

  /// No description provided for @missionObjectiveQrHint.
  ///
  /// In en, this message translates to:
  /// **'Print this QR code or show it at the objective (or give it to the person to be captured). Players scan it to claim the objective.'**
  String get missionObjectiveQrHint;

  /// No description provided for @missionRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from list'**
  String get missionRemove;

  /// No description provided for @missionClaimed.
  ///
  /// In en, this message translates to:
  /// **'Claimed {name} (+{points})'**
  String missionClaimed(String name, int points);

  /// No description provided for @missionForged.
  ///
  /// In en, this message translates to:
  /// **'Not a valid objective for this exercise'**
  String get missionForged;

  /// No description provided for @missionNotStartedYet.
  ///
  /// In en, this message translates to:
  /// **'The mission has not started'**
  String get missionNotStartedYet;

  /// No description provided for @missionAlreadyEnded.
  ///
  /// In en, this message translates to:
  /// **'The mission has ended'**
  String get missionAlreadyEnded;

  /// No description provided for @missionAlreadyTaken.
  ///
  /// In en, this message translates to:
  /// **'This objective has already been claimed'**
  String get missionAlreadyTaken;

  /// No description provided for @missionLogClaim.
  ///
  /// In en, this message translates to:
  /// **'claimed {name}'**
  String missionLogClaim(String name);

  /// No description provided for @missionLogUpdate.
  ///
  /// In en, this message translates to:
  /// **'mission time updated'**
  String get missionLogUpdate;

  /// No description provided for @missionNoClaims.
  ///
  /// In en, this message translates to:
  /// **'No objective claimed yet'**
  String get missionNoClaims;

  /// No description provided for @missionClaimSent.
  ///
  /// In en, this message translates to:
  /// **'Sent. Waiting for the referee to confirm.'**
  String get missionClaimSent;

  /// No description provided for @missionPending.
  ///
  /// In en, this message translates to:
  /// **'{count} claim(s) waiting for the referee'**
  String missionPending(int count);

  /// No description provided for @missionLogApply.
  ///
  /// In en, this message translates to:
  /// **'requested {name}'**
  String missionLogApply(String name);

  /// No description provided for @importMapText.
  ///
  /// In en, this message translates to:
  /// **'Import from link or text'**
  String get importMapText;

  /// No description provided for @importMapTextSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Paste a link to a map source / map package, or the XML itself'**
  String get importMapTextSubtitle;

  /// No description provided for @importMapTextHint.
  ///
  /// In en, this message translates to:
  /// **'https://… or <customMapSource>…'**
  String get importMapTextHint;

  /// No description provided for @importMapQr.
  ///
  /// In en, this message translates to:
  /// **'Scan map source QR'**
  String get importMapQr;

  /// No description provided for @importMapQrSubtitle.
  ///
  /// In en, this message translates to:
  /// **'From a teammate\'s NexTAK, or a QR with a link'**
  String get importMapQrSubtitle;

  /// No description provided for @shareMapSource.
  ///
  /// In en, this message translates to:
  /// **'Share map source'**
  String get shareMapSource;

  /// No description provided for @shareMapSourceHint.
  ///
  /// In en, this message translates to:
  /// **'Teammates scan this in Base maps → Scan map source QR.'**
  String get shareMapSourceHint;

  /// No description provided for @shareMapSourceTooLong.
  ///
  /// In en, this message translates to:
  /// **'This source is too long for a QR code. Copy the XML and send it instead.'**
  String get shareMapSourceTooLong;

  /// No description provided for @copyXml.
  ///
  /// In en, this message translates to:
  /// **'Copy XML'**
  String get copyXml;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @errMapUrlFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not download from this link'**
  String get errMapUrlFailed;

  /// No description provided for @errMapUrlTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The file at this link is too large'**
  String get errMapUrlTooLarge;

  /// No description provided for @wipeTitle.
  ///
  /// In en, this message translates to:
  /// **'Wipe local data'**
  String get wipeTitle;

  /// No description provided for @wipeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Lost or handing over this phone: erase credentials and data'**
  String get wipeSubtitle;

  /// No description provided for @wipeIntro.
  ///
  /// In en, this message translates to:
  /// **'Erases everything NexTAK keeps on this phone, then closes the app:'**
  String get wipeIntro;

  /// No description provided for @wipeItemTak.
  ///
  /// In en, this message translates to:
  /// **'TAK Server settings, certificates and passwords'**
  String get wipeItemTak;

  /// No description provided for @wipeItemMesh.
  ///
  /// In en, this message translates to:
  /// **'Mesh radio settings and paired radio'**
  String get wipeItemMesh;

  /// No description provided for @wipeItemData.
  ///
  /// In en, this message translates to:
  /// **'Markers, exercise, emergency and navigation data, language and update settings'**
  String get wipeItemData;

  /// No description provided for @wipeItemIdentity.
  ///
  /// In en, this message translates to:
  /// **'Your device ID and callsign (teammates will see a new device next time)'**
  String get wipeItemIdentity;

  /// No description provided for @wipeIncludeMaps.
  ///
  /// In en, this message translates to:
  /// **'Also delete maps and road data'**
  String get wipeIncludeMaps;

  /// No description provided for @wipeIncludeMapsHint.
  ///
  /// In en, this message translates to:
  /// **'Imported maps, offline map areas and offline road data. Leave off to keep them for the next user.'**
  String get wipeIncludeMapsHint;

  /// No description provided for @wipeNote.
  ///
  /// In en, this message translates to:
  /// **'Chat history is not stored on the phone. Data already sent to the TAK Server or teammates cannot be recalled. Remove the phone\'s Bluetooth pairing with the radio in system settings.'**
  String get wipeNote;

  /// No description provided for @wipeStart.
  ///
  /// In en, this message translates to:
  /// **'Wipe and close app'**
  String get wipeStart;

  /// No description provided for @wipeRunning.
  ///
  /// In en, this message translates to:
  /// **'Wiping…'**
  String get wipeRunning;

  /// No description provided for @wipeConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Wipe local data?'**
  String get wipeConfirmTitle;

  /// No description provided for @wipeConfirmKeepMaps.
  ///
  /// In en, this message translates to:
  /// **'Credentials, passwords and all NexTAK data will be erased. Maps are kept. This cannot be undone.'**
  String get wipeConfirmKeepMaps;

  /// No description provided for @wipeConfirmAll.
  ///
  /// In en, this message translates to:
  /// **'Credentials, passwords, maps and all NexTAK data will be erased. This cannot be undone.'**
  String get wipeConfirmAll;

  /// No description provided for @wipeContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get wipeContinue;

  /// No description provided for @wipeFinalTitle.
  ///
  /// In en, this message translates to:
  /// **'Final confirmation'**
  String get wipeFinalTitle;

  /// No description provided for @wipeFinalBody.
  ///
  /// In en, this message translates to:
  /// **'Press and hold the button to wipe. The app closes when done.'**
  String get wipeFinalBody;

  /// No description provided for @wipeHold.
  ///
  /// In en, this message translates to:
  /// **'Hold to wipe'**
  String get wipeHold;

  /// No description provided for @keepStaleTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep stale units'**
  String get keepStaleTitle;

  /// No description provided for @keepStaleHint.
  ///
  /// In en, this message translates to:
  /// **'Units that stop updating fade out, then are removed after this time'**
  String get keepStaleHint;

  /// No description provided for @durationHours.
  ///
  /// In en, this message translates to:
  /// **'{n} h'**
  String durationHours(int n);

  /// No description provided for @unitUpdatedAgo.
  ///
  /// In en, this message translates to:
  /// **'Updated {minutes} min ago'**
  String unitUpdatedAgo(int minutes);

  /// No description provided for @unitStale.
  ///
  /// In en, this message translates to:
  /// **'Stale (last update {minutes} min ago)'**
  String unitStale(int minutes);

  /// No description provided for @coordDegrees.
  ///
  /// In en, this message translates to:
  /// **'Decimal degrees'**
  String get coordDegrees;

  /// No description provided for @coordDegreesMinutes.
  ///
  /// In en, this message translates to:
  /// **'Degrees, decimal minutes'**
  String get coordDegreesMinutes;

  /// No description provided for @coordDegreesMinutesSeconds.
  ///
  /// In en, this message translates to:
  /// **'Degrees, minutes, seconds'**
  String get coordDegreesMinutesSeconds;

  /// No description provided for @coordTwd97.
  ///
  /// In en, this message translates to:
  /// **'TWD97 (TM2)'**
  String get coordTwd97;

  /// No description provided for @coordFormat.
  ///
  /// In en, this message translates to:
  /// **'Coordinate format'**
  String get coordFormat;

  /// No description provided for @coordNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Not available at this location'**
  String get coordNotAvailable;

  /// No description provided for @crosshairCoordinates.
  ///
  /// In en, this message translates to:
  /// **'Crosshair coordinates (tap a row to display it)'**
  String get crosshairCoordinates;

  /// No description provided for @gotoCoordinate.
  ///
  /// In en, this message translates to:
  /// **'Go to coordinate'**
  String get gotoCoordinate;

  /// No description provided for @gotoCoordinateHint.
  ///
  /// In en, this message translates to:
  /// **'Lat/lon, MGRS, UTM or TWD97'**
  String get gotoCoordinateHint;

  /// No description provided for @gotoCoordinateInvalid.
  ///
  /// In en, this message translates to:
  /// **'Not a recognised coordinate'**
  String get gotoCoordinateInvalid;

  /// No description provided for @gotoAction.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get gotoAction;

  /// No description provided for @markHere.
  ///
  /// In en, this message translates to:
  /// **'Mark here'**
  String get markHere;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @tracks.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get tracks;

  /// No description provided for @tracksShowOnMap.
  ///
  /// In en, this message translates to:
  /// **'Show tracks on map'**
  String get tracksShowOnMap;

  /// No description provided for @tracksRetention.
  ///
  /// In en, this message translates to:
  /// **'Keep tracks for'**
  String get tracksRetention;

  /// No description provided for @tracksRetentionHint.
  ///
  /// In en, this message translates to:
  /// **'Your own track is kept across restarts; teammates\' tracks only while the app runs'**
  String get tracksRetentionHint;

  /// No description provided for @tracksEmpty.
  ///
  /// In en, this message translates to:
  /// **'No tracks yet. Your track is recorded while location is on; teammates\' tracks while connected.'**
  String get tracksEmpty;

  /// No description provided for @trackMine.
  ///
  /// In en, this message translates to:
  /// **'My track'**
  String get trackMine;

  /// No description provided for @trackSummary.
  ///
  /// In en, this message translates to:
  /// **'{km} km · {points} points'**
  String trackSummary(String km, int points);

  /// No description provided for @trackExport.
  ///
  /// In en, this message translates to:
  /// **'Export GPX'**
  String get trackExport;

  /// No description provided for @trackClear.
  ///
  /// In en, this message translates to:
  /// **'Clear track'**
  String get trackClear;

  /// No description provided for @trackExported.
  ///
  /// In en, this message translates to:
  /// **'Track exported'**
  String get trackExported;

  /// No description provided for @trackExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export the track'**
  String get trackExportFailed;

  /// No description provided for @measureFromHere.
  ///
  /// In en, this message translates to:
  /// **'Measure distance and bearing from here'**
  String get measureFromHere;

  /// No description provided for @measureInfo.
  ///
  /// In en, this message translates to:
  /// **'{distance} · {bearing} · walk {eta}'**
  String measureInfo(String distance, String bearing, String eta);

  /// No description provided for @measurePin.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get measurePin;

  /// No description provided for @measureRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get measureRemove;

  /// No description provided for @houndStart.
  ///
  /// In en, this message translates to:
  /// **'Track'**
  String get houndStart;

  /// No description provided for @houndStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get houndStop;

  /// No description provided for @houndLost.
  ///
  /// In en, this message translates to:
  /// **'{name}: position lost'**
  String houndLost(String name);

  /// No description provided for @houndNoFix.
  ///
  /// In en, this message translates to:
  /// **'{name}: no own position'**
  String houndNoFix(String name);

  /// No description provided for @houndArrived.
  ///
  /// In en, this message translates to:
  /// **'Arrived near {name}'**
  String houndArrived(String name);

  /// No description provided for @geofence.
  ///
  /// In en, this message translates to:
  /// **'Geofence'**
  String get geofence;

  /// No description provided for @geofences.
  ///
  /// In en, this message translates to:
  /// **'Geofences'**
  String get geofences;

  /// No description provided for @geofenceHowTo.
  ///
  /// In en, this message translates to:
  /// **'Long-press the map to create a circular geofence there, or draw a polygon point by point with the crosshair. You are alerted when you (or teammates) enter or leave.'**
  String get geofenceHowTo;

  /// No description provided for @geofenceDefaultName.
  ///
  /// In en, this message translates to:
  /// **'Geofence {n}'**
  String geofenceDefaultName(int n);

  /// No description provided for @fenceName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get fenceName;

  /// No description provided for @fenceRadius.
  ///
  /// In en, this message translates to:
  /// **'Radius'**
  String get fenceRadius;

  /// No description provided for @fenceTrigger.
  ///
  /// In en, this message translates to:
  /// **'Alert when'**
  String get fenceTrigger;

  /// No description provided for @fenceTriggerEnter.
  ///
  /// In en, this message translates to:
  /// **'Entering'**
  String get fenceTriggerEnter;

  /// No description provided for @fenceTriggerExit.
  ///
  /// In en, this message translates to:
  /// **'Leaving'**
  String get fenceTriggerExit;

  /// No description provided for @fenceTriggerBoth.
  ///
  /// In en, this message translates to:
  /// **'Entering or leaving'**
  String get fenceTriggerBoth;

  /// No description provided for @fenceMonitor.
  ///
  /// In en, this message translates to:
  /// **'Watch'**
  String get fenceMonitor;

  /// No description provided for @fenceMonitorSelf.
  ///
  /// In en, this message translates to:
  /// **'Only me'**
  String get fenceMonitorSelf;

  /// No description provided for @fenceMonitorEveryone.
  ///
  /// In en, this message translates to:
  /// **'Me and teammates'**
  String get fenceMonitorEveryone;

  /// No description provided for @fenceNotifyTeam.
  ///
  /// In en, this message translates to:
  /// **'Alert teammates'**
  String get fenceNotifyTeam;

  /// No description provided for @fenceNotifyTeamHint.
  ///
  /// In en, this message translates to:
  /// **'When you trigger it, teammates (NexTAK and ATAK) get a geofence alert'**
  String get fenceNotifyTeamHint;

  /// No description provided for @fenceCircle.
  ///
  /// In en, this message translates to:
  /// **'Circle {radius}'**
  String fenceCircle(String radius);

  /// No description provided for @fencePolygon.
  ///
  /// In en, this message translates to:
  /// **'Polygon, {n} points'**
  String fencePolygon(int n);

  /// No description provided for @fenceCircleHere.
  ///
  /// In en, this message translates to:
  /// **'Create circular geofence here'**
  String get fenceCircleHere;

  /// No description provided for @fencePolygonHere.
  ///
  /// In en, this message translates to:
  /// **'Draw polygon geofence from here'**
  String get fencePolygonHere;

  /// No description provided for @fenceDraft.
  ///
  /// In en, this message translates to:
  /// **'Geofence: {n} points. Move the crosshair and add points.'**
  String fenceDraft(int n);

  /// No description provided for @fenceAddPoint.
  ///
  /// In en, this message translates to:
  /// **'Add point'**
  String get fenceAddPoint;

  /// No description provided for @fenceFinish.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get fenceFinish;

  /// No description provided for @fenceYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get fenceYou;

  /// No description provided for @fenceEntered.
  ///
  /// In en, this message translates to:
  /// **'{who} entered {fence}'**
  String fenceEntered(String who, String fence);

  /// No description provided for @fenceExited.
  ///
  /// In en, this message translates to:
  /// **'{who} left {fence}'**
  String fenceExited(String who, String fence);

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @dataPackage.
  ///
  /// In en, this message translates to:
  /// **'Data package'**
  String get dataPackage;

  /// No description provided for @dataPackageHint.
  ///
  /// In en, this message translates to:
  /// **'Bundle markers and drawings into a TAK-compatible ZIP to hand to ATAK or teammates, or import one you received.'**
  String get dataPackageHint;

  /// No description provided for @dataPackageImport.
  ///
  /// In en, this message translates to:
  /// **'Import data package'**
  String get dataPackageImport;

  /// No description provided for @dataPackageName.
  ///
  /// In en, this message translates to:
  /// **'Package name'**
  String get dataPackageName;

  /// No description provided for @dataPackageNoMarkers.
  ///
  /// In en, this message translates to:
  /// **'No markers or drawings yet. Long-press the map to add one.'**
  String get dataPackageNoMarkers;

  /// No description provided for @dataPackageExport.
  ///
  /// In en, this message translates to:
  /// **'Export selected'**
  String get dataPackageExport;

  /// No description provided for @dataPackageExported.
  ///
  /// In en, this message translates to:
  /// **'Exported {count} items'**
  String dataPackageExported(int count);

  /// No description provided for @dataPackageExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create the data package'**
  String get dataPackageExportFailed;

  /// No description provided for @dataPackageNothing.
  ///
  /// In en, this message translates to:
  /// **'No markers or drawings found in this package ({skipped} items not supported)'**
  String dataPackageNothing(int skipped);

  /// No description provided for @dataPackageImportConfirm.
  ///
  /// In en, this message translates to:
  /// **'Import {markers} items? {skipped} items are not supported and will be skipped.'**
  String dataPackageImportConfirm(int markers, int skipped);

  /// No description provided for @importAction.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importAction;

  /// No description provided for @dataPackageImported.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} items'**
  String dataPackageImported(int count);

  /// No description provided for @dataPackageImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Not a readable data package'**
  String get dataPackageImportFailed;

  /// No description provided for @photoMarker.
  ///
  /// In en, this message translates to:
  /// **'Photo marker'**
  String get photoMarker;

  /// No description provided for @photoTake.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get photoTake;

  /// No description provided for @photoChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get photoChoose;

  /// No description provided for @photoFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not get the photo. Check camera and photo permissions.'**
  String get photoFailed;

  /// No description provided for @photoAtExif.
  ///
  /// In en, this message translates to:
  /// **'Placed at the photo\'s location'**
  String get photoAtExif;

  /// No description provided for @photoAtMe.
  ///
  /// In en, this message translates to:
  /// **'The photo has no location; placed at your position'**
  String get photoAtMe;

  /// No description provided for @photoAtCrosshair.
  ///
  /// In en, this message translates to:
  /// **'The photo has no location; placed at the crosshair'**
  String get photoAtCrosshair;

  /// No description provided for @markerPhotoAdd.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get markerPhotoAdd;

  /// No description provided for @markerPhotoReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace photo'**
  String get markerPhotoReplace;

  /// No description provided for @markerPhotoRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get markerPhotoRemove;

  /// No description provided for @markerPhotoRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this photo from the marker? The marker stays.'**
  String get markerPhotoRemoveConfirm;

  /// No description provided for @casualty.
  ///
  /// In en, this message translates to:
  /// **'Casualty report'**
  String get casualty;

  /// No description provided for @casualtyMine.
  ///
  /// In en, this message translates to:
  /// **'My casualties'**
  String get casualtyMine;

  /// No description provided for @casualtyReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get casualtyReceived;

  /// No description provided for @casualtyNew.
  ///
  /// In en, this message translates to:
  /// **'Add casualty'**
  String get casualtyNew;

  /// No description provided for @casualtyAddHere.
  ///
  /// In en, this message translates to:
  /// **'Add casualty here'**
  String get casualtyAddHere;

  /// No description provided for @casualtyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No casualties. Tap + to add one; only the evacuation category and litter/ambulatory are required.'**
  String get casualtyEmpty;

  /// No description provided for @casualtyReceivedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No casualty reports received. MIST and 9-Line messages from TAK chat or Mesh appear here.'**
  String get casualtyReceivedEmpty;

  /// No description provided for @casualtyNumber.
  ///
  /// In en, this message translates to:
  /// **'Casualty {n}'**
  String casualtyNumber(int n);

  /// No description provided for @casualtyNotSent.
  ///
  /// In en, this message translates to:
  /// **'Not sent'**
  String get casualtyNotSent;

  /// No description provided for @casualtySentAt.
  ///
  /// In en, this message translates to:
  /// **'Sent {time}'**
  String casualtySentAt(String time);

  /// No description provided for @casualtySend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get casualtySend;

  /// No description provided for @casualtySent.
  ///
  /// In en, this message translates to:
  /// **'Sent over TAK chat and Mesh (whichever is connected)'**
  String get casualtySent;

  /// No description provided for @casualtyNoLink.
  ///
  /// In en, this message translates to:
  /// **'Not connected to a TAK Server or Mesh radio. Saved on this phone.'**
  String get casualtyNoLink;

  /// No description provided for @casualtyIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Choose the evacuation category and litter/ambulatory first.'**
  String get casualtyIncomplete;

  /// No description provided for @casualtyTooLong.
  ///
  /// In en, this message translates to:
  /// **'Too long for one Mesh message. Remove some injuries or treatments.'**
  String get casualtyTooLong;

  /// No description provided for @casualtyDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this casualty? This does not notify anyone.'**
  String get casualtyDeleteConfirm;

  /// No description provided for @casualtyPrecedenceTitle.
  ///
  /// In en, this message translates to:
  /// **'Evacuation category'**
  String get casualtyPrecedenceTitle;

  /// No description provided for @casualtyTransportTitle.
  ///
  /// In en, this message translates to:
  /// **'Litter or ambulatory'**
  String get casualtyTransportTitle;

  /// No description provided for @casualtyMechanismTitle.
  ///
  /// In en, this message translates to:
  /// **'M · Mechanism'**
  String get casualtyMechanismTitle;

  /// No description provided for @casualtyInjuriesTitle.
  ///
  /// In en, this message translates to:
  /// **'I · Injuries'**
  String get casualtyInjuriesTitle;

  /// No description provided for @casualtySignsTitle.
  ///
  /// In en, this message translates to:
  /// **'S · Signs'**
  String get casualtySignsTitle;

  /// No description provided for @casualtyTreatmentTitle.
  ///
  /// In en, this message translates to:
  /// **'T · Treatment'**
  String get casualtyTreatmentTitle;

  /// No description provided for @casualtyRemarks.
  ///
  /// In en, this message translates to:
  /// **'Remarks'**
  String get casualtyRemarks;

  /// No description provided for @casualtyAddInjury.
  ///
  /// In en, this message translates to:
  /// **'Add injury'**
  String get casualtyAddInjury;

  /// No description provided for @casualtyEditInjury.
  ///
  /// In en, this message translates to:
  /// **'Injury'**
  String get casualtyEditInjury;

  /// No description provided for @casualtySide.
  ///
  /// In en, this message translates to:
  /// **'Side'**
  String get casualtySide;

  /// No description provided for @casualtyLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get casualtyLeft;

  /// No description provided for @casualtyRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get casualtyRight;

  /// No description provided for @casualtyRegionTitle.
  ///
  /// In en, this message translates to:
  /// **'Body region'**
  String get casualtyRegionTitle;

  /// No description provided for @casualtyInjuryKindTitle.
  ///
  /// In en, this message translates to:
  /// **'Wound'**
  String get casualtyInjuryKindTitle;

  /// No description provided for @casualtyOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get casualtyOther;

  /// No description provided for @casualtyOtherHint.
  ///
  /// In en, this message translates to:
  /// **'Short text in English'**
  String get casualtyOtherHint;

  /// No description provided for @casualtyAvpuTitle.
  ///
  /// In en, this message translates to:
  /// **'Consciousness (AVPU)'**
  String get casualtyAvpuTitle;

  /// No description provided for @casualtyBreathingTitle.
  ///
  /// In en, this message translates to:
  /// **'Breathing'**
  String get casualtyBreathingTitle;

  /// No description provided for @casualtyRadialTitle.
  ///
  /// In en, this message translates to:
  /// **'Radial pulse'**
  String get casualtyRadialTitle;

  /// No description provided for @casualtyRadialYes.
  ///
  /// In en, this message translates to:
  /// **'Present'**
  String get casualtyRadialYes;

  /// No description provided for @casualtyRadialNo.
  ///
  /// In en, this message translates to:
  /// **'Absent'**
  String get casualtyRadialNo;

  /// No description provided for @casualtyRr.
  ///
  /// In en, this message translates to:
  /// **'Resp. rate /min'**
  String get casualtyRr;

  /// No description provided for @casualtyHr.
  ///
  /// In en, this message translates to:
  /// **'Pulse /min'**
  String get casualtyHr;

  /// No description provided for @casualtyTqSite.
  ///
  /// In en, this message translates to:
  /// **'Tourniquet site'**
  String get casualtyTqSite;

  /// No description provided for @casualtyTqTime.
  ///
  /// In en, this message translates to:
  /// **'Applied {time}'**
  String casualtyTqTime(String time);

  /// No description provided for @casualtyNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get casualtyNone;

  /// No description provided for @casualtyFrom.
  ///
  /// In en, this message translates to:
  /// **'From {callsign}'**
  String casualtyFrom(String callsign);

  /// No description provided for @casualtyRaw.
  ///
  /// In en, this message translates to:
  /// **'Original text'**
  String get casualtyRaw;

  /// No description provided for @casualtyMist.
  ///
  /// In en, this message translates to:
  /// **'MIST {seq}/{total}'**
  String casualtyMist(int seq, int total);

  /// No description provided for @nineLine.
  ///
  /// In en, this message translates to:
  /// **'9-Line MEDEVAC'**
  String get nineLine;

  /// No description provided for @nineLineSendFirst.
  ///
  /// In en, this message translates to:
  /// **'Send lines 1–5'**
  String get nineLineSendFirst;

  /// No description provided for @nineLineCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel request'**
  String get nineLineCancel;

  /// No description provided for @nineLineCancelConfirm.
  ///
  /// In en, this message translates to:
  /// **'Send a cancel for this 9-Line to everyone?'**
  String get nineLineCancelConfirm;

  /// No description provided for @nineLineCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancel sent'**
  String get nineLineCancelled;

  /// No description provided for @nineLineCreated.
  ///
  /// In en, this message translates to:
  /// **'Request time {time}'**
  String nineLineCreated(String time);

  /// No description provided for @nineLineLine.
  ///
  /// In en, this message translates to:
  /// **'Line {n}'**
  String nineLineLine(int n);

  /// No description provided for @nineLine1.
  ///
  /// In en, this message translates to:
  /// **'Pickup location (MGRS)'**
  String get nineLine1;

  /// No description provided for @nineLine1Here.
  ///
  /// In en, this message translates to:
  /// **'Use my position'**
  String get nineLine1Here;

  /// No description provided for @nineLine2Freq.
  ///
  /// In en, this message translates to:
  /// **'Frequency'**
  String get nineLine2Freq;

  /// No description provided for @nineLine2Call.
  ///
  /// In en, this message translates to:
  /// **'Call sign'**
  String get nineLine2Call;

  /// No description provided for @nineLine3.
  ///
  /// In en, this message translates to:
  /// **'Patients by category'**
  String get nineLine3;

  /// No description provided for @nineLine4.
  ///
  /// In en, this message translates to:
  /// **'Special equipment'**
  String get nineLine4;

  /// No description provided for @nineLine5.
  ///
  /// In en, this message translates to:
  /// **'Litter / ambulatory'**
  String get nineLine5;

  /// No description provided for @nineLine6War.
  ///
  /// In en, this message translates to:
  /// **'Security at pickup'**
  String get nineLine6War;

  /// No description provided for @nineLine6Peace.
  ///
  /// In en, this message translates to:
  /// **'Number and type of wound'**
  String get nineLine6Peace;

  /// No description provided for @nineLine7.
  ///
  /// In en, this message translates to:
  /// **'Pickup marking'**
  String get nineLine7;

  /// No description provided for @nineLine8.
  ///
  /// In en, this message translates to:
  /// **'Patient nationality and status'**
  String get nineLine8;

  /// No description provided for @nineLine9War.
  ///
  /// In en, this message translates to:
  /// **'CBRN contamination'**
  String get nineLine9War;

  /// No description provided for @nineLine9Peace.
  ///
  /// In en, this message translates to:
  /// **'Terrain and obstacles'**
  String get nineLine9Peace;

  /// No description provided for @nineLineCounted.
  ///
  /// In en, this message translates to:
  /// **'From your casualty list'**
  String get nineLineCounted;

  /// No description provided for @casualtySettings.
  ///
  /// In en, this message translates to:
  /// **'Casualty report settings'**
  String get casualtySettings;

  /// No description provided for @casualtyZulu.
  ///
  /// In en, this message translates to:
  /// **'Send times in Zulu (UTC)'**
  String get casualtyZulu;

  /// No description provided for @casualtyZuluHint.
  ///
  /// In en, this message translates to:
  /// **'Off: local time zone letter (for example H for UTC+8). Zones that are not whole hours always use Z.'**
  String get casualtyZuluHint;

  /// No description provided for @casualtyPeacetime.
  ///
  /// In en, this message translates to:
  /// **'Peacetime 9-Line'**
  String get casualtyPeacetime;

  /// No description provided for @casualtyPeacetimeHint.
  ///
  /// In en, this message translates to:
  /// **'Lines 6 and 9 become wound type and terrain text instead of security and CBRN.'**
  String get casualtyPeacetimeHint;

  /// No description provided for @casualtyDefaultFreq.
  ///
  /// In en, this message translates to:
  /// **'Default frequency (line 2)'**
  String get casualtyDefaultFreq;

  /// No description provided for @casualtyDefaultCall.
  ///
  /// In en, this message translates to:
  /// **'Default call sign (line 2)'**
  String get casualtyDefaultCall;

  /// No description provided for @casualtyPrecedence.
  ///
  /// In en, this message translates to:
  /// **'{code, select, urgent{Urgent} urgentSurgical{Urgent surgical} priority{Priority} routine{Routine} convenience{Convenience} other{{code}}}'**
  String casualtyPrecedence(String code);

  /// No description provided for @casualtyTransport.
  ///
  /// In en, this message translates to:
  /// **'{code, select, litter{Litter} ambulatory{Ambulatory} other{{code}}}'**
  String casualtyTransport(String code);

  /// No description provided for @casualtyMechanism.
  ///
  /// In en, this message translates to:
  /// **'{code, select, GSW{Gunshot} BLAST{Blast} FRAG{Fragment} MVC{Vehicle crash} FALL{Fall} BURN{Burn} BLUNT{Blunt} STAB{Stab} CRUSH{Crush} other{{code}}}'**
  String casualtyMechanism(String code);

  /// No description provided for @casualtyRegion.
  ///
  /// In en, this message translates to:
  /// **'{code, select, HEAD{Head} FACE{Face} NECK{Neck} CHEST{Chest} ABD{Abdomen} PELV{Pelvis} UARM{Upper arm} FARM{Forearm} HAND{Hand} THIGH{Thigh} LEG{Lower leg} FOOT{Foot} UBACK{Upper back} LBACK{Lower back} BUTT{Buttock} other{{code}}}'**
  String casualtyRegion(String code);

  /// No description provided for @casualtyInjury.
  ///
  /// In en, this message translates to:
  /// **'{code, select, BLEED{Bleeding} GSW{Gunshot} AMP{Amputation} FX{Fracture} BURN{Burn} LAC{Laceration} PEN{Penetrating} CONT{Contusion} PAIN{Pain} other{{code}}}'**
  String casualtyInjury(String code);

  /// No description provided for @casualtyTreatment.
  ///
  /// In en, this message translates to:
  /// **'{code, select, TQ{Tourniquet} PD{Pressure dressing} HEMO{Hemostatic} NPA{NPA airway} CS{Chest seal} NDC{Needle decompression} IVIO{IV / IO} TXA{TXA} PAINMED{Pain medication} ABX{Antibiotics} HYPO{Hypothermia prevention} other{{code}}}'**
  String casualtyTreatment(String code);

  /// No description provided for @casualtyAvpu.
  ///
  /// In en, this message translates to:
  /// **'{code, select, alert{Alert} voice{Voice} pain{Pain} unresponsive{Unresponsive} other{{code}}}'**
  String casualtyAvpu(String code);

  /// No description provided for @casualtyBreathing.
  ///
  /// In en, this message translates to:
  /// **'{code, select, normal{Normal} labored{Labored} absent{None} other{{code}}}'**
  String casualtyBreathing(String code);

  /// No description provided for @nineLineEquipment.
  ///
  /// In en, this message translates to:
  /// **'{code, select, A{None} B{Hoist} C{Extraction} D{Ventilator} other{{code}}}'**
  String nineLineEquipment(String code);

  /// No description provided for @nineLineSecurity.
  ///
  /// In en, this message translates to:
  /// **'{code, select, N{No enemy} P{Possible enemy} E{Enemy, approach with caution} X{Armed escort required} other{{code}}}'**
  String nineLineSecurity(String code);

  /// No description provided for @nineLineMarking.
  ///
  /// In en, this message translates to:
  /// **'{code, select, A{Panels} B{Pyrotechnic} C{Smoke} D{None} E{Other} other{{code}}}'**
  String nineLineMarking(String code);

  /// No description provided for @nineLineNationality.
  ///
  /// In en, this message translates to:
  /// **'{code, select, A{Our military} B{Our civilian} C{Other military} D{Other civilian} E{EPW / detainee} other{{code}}}'**
  String nineLineNationality(String code);

  /// No description provided for @nineLineCbrn.
  ///
  /// In en, this message translates to:
  /// **'{code, select, N{Nuclear} B{Biological} C{Chemical} other{{code}}}'**
  String nineLineCbrn(String code);

  /// No description provided for @shapes.
  ///
  /// In en, this message translates to:
  /// **'Drawings'**
  String get shapes;

  /// No description provided for @shapeDrawHere.
  ///
  /// In en, this message translates to:
  /// **'Draw from here'**
  String get shapeDrawHere;

  /// No description provided for @shapeLine.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get shapeLine;

  /// No description provided for @shapePolygon.
  ///
  /// In en, this message translates to:
  /// **'Polygon'**
  String get shapePolygon;

  /// No description provided for @shapeRectangle.
  ///
  /// In en, this message translates to:
  /// **'Rectangle'**
  String get shapeRectangle;

  /// No description provided for @shapeCircle.
  ///
  /// In en, this message translates to:
  /// **'Circle'**
  String get shapeCircle;

  /// No description provided for @shapeName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get shapeName;

  /// No description provided for @shapeColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get shapeColor;

  /// No description provided for @shapeFill.
  ///
  /// In en, this message translates to:
  /// **'Fill (semi-transparent)'**
  String get shapeFill;

  /// No description provided for @shapeRadius.
  ///
  /// In en, this message translates to:
  /// **'radius {m} m'**
  String shapeRadius(int m);

  /// No description provided for @shapePoints.
  ///
  /// In en, this message translates to:
  /// **'{n} points'**
  String shapePoints(int n);

  /// No description provided for @shapeMine.
  ///
  /// In en, this message translates to:
  /// **'Mine'**
  String get shapeMine;

  /// No description provided for @shapeTeammate.
  ///
  /// In en, this message translates to:
  /// **'Teammate'**
  String get shapeTeammate;

  /// No description provided for @shapeFromTeam.
  ///
  /// In en, this message translates to:
  /// **'From teammates'**
  String get shapeFromTeam;

  /// No description provided for @shapeShowReceived.
  ///
  /// In en, this message translates to:
  /// **'Show teammates\' drawings'**
  String get shapeShowReceived;

  /// No description provided for @shapesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No drawings yet. Long-press the map and choose \"Draw from here\".'**
  String get shapesEmpty;

  /// No description provided for @shapeHideLocal.
  ///
  /// In en, this message translates to:
  /// **'Remove from my map'**
  String get shapeHideLocal;

  /// No description provided for @shapeDraftPoints.
  ///
  /// In en, this message translates to:
  /// **'{kind}: {n} points. Move the crosshair and add points.'**
  String shapeDraftPoints(String kind, int n);

  /// No description provided for @shapeDraftSize.
  ///
  /// In en, this message translates to:
  /// **'{kind}: move the crosshair to the other corner or the edge.'**
  String shapeDraftSize(String kind);

  /// No description provided for @shapeAddPoint.
  ///
  /// In en, this message translates to:
  /// **'Add point'**
  String get shapeAddPoint;

  /// No description provided for @shapeFinish.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get shapeFinish;

  /// No description provided for @shapeNew.
  ///
  /// In en, this message translates to:
  /// **'New drawing'**
  String get shapeNew;

  /// No description provided for @shapeDefaultName.
  ///
  /// In en, this message translates to:
  /// **'{kind} {n}'**
  String shapeDefaultName(String kind, int n);

  /// No description provided for @shapeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Not enough points for this shape'**
  String get shapeInvalid;

  /// No description provided for @rangeRings.
  ///
  /// In en, this message translates to:
  /// **'Range rings'**
  String get rangeRings;

  /// No description provided for @rangeRingsHere.
  ///
  /// In en, this message translates to:
  /// **'Range rings from here'**
  String get rangeRingsHere;

  /// No description provided for @rangeRingCount.
  ///
  /// In en, this message translates to:
  /// **'{n} rings'**
  String rangeRingCount(int n);

  /// No description provided for @rangeRingSpacing.
  ///
  /// In en, this message translates to:
  /// **'Spacing'**
  String get rangeRingSpacing;

  /// No description provided for @rangeRingBearingLines.
  ///
  /// In en, this message translates to:
  /// **'Bearing lines every 45° (bullseye)'**
  String get rangeRingBearingLines;

  /// No description provided for @rangeRingFollowSelf.
  ///
  /// In en, this message translates to:
  /// **'Center on me (follows my position)'**
  String get rangeRingFollowSelf;

  /// No description provided for @rangeRingInfo.
  ///
  /// In en, this message translates to:
  /// **'Range rings: {spacing} × {n} (outer {outer})'**
  String rangeRingInfo(String spacing, int n, String outer);

  /// No description provided for @rangeRingRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get rangeRingRemove;

  /// No description provided for @rangeRingsClear.
  ///
  /// In en, this message translates to:
  /// **'Remove all range rings'**
  String get rangeRingsClear;

  /// No description provided for @alertChannelEmergency.
  ///
  /// In en, this message translates to:
  /// **'Emergency alerts'**
  String get alertChannelEmergency;

  /// No description provided for @alertChannelGeofence.
  ///
  /// In en, this message translates to:
  /// **'Geofence alerts'**
  String get alertChannelGeofence;

  /// No description provided for @alertChannelChat.
  ///
  /// In en, this message translates to:
  /// **'Chat messages'**
  String get alertChannelChat;

  /// No description provided for @alertEmergencyBody.
  ///
  /// In en, this message translates to:
  /// **'{callsign} needs help. Open NexTAK to see the location.'**
  String alertEmergencyBody(String callsign);

  /// No description provided for @alertChatRoomTitle.
  ///
  /// In en, this message translates to:
  /// **'{callsign} in All Chat Rooms'**
  String alertChatRoomTitle(String callsign);

  /// No description provided for @alertChatMore.
  ///
  /// In en, this message translates to:
  /// **'{title} ({count} messages)'**
  String alertChatMore(String title, int count);

  /// No description provided for @alertGeofenceBody.
  ///
  /// In en, this message translates to:
  /// **'{callsign} crossed a geofence. Open NexTAK to see the location.'**
  String alertGeofenceBody(String callsign);

  /// No description provided for @routePlans.
  ///
  /// In en, this message translates to:
  /// **'Routes'**
  String get routePlans;

  /// No description provided for @routePlansEmpty.
  ///
  /// In en, this message translates to:
  /// **'No routes yet. Long-press the map and choose \"Plan a route from here\", or import a data package that contains routes.'**
  String get routePlansEmpty;

  /// No description provided for @routePlanHere.
  ///
  /// In en, this message translates to:
  /// **'Plan a route from here'**
  String get routePlanHere;

  /// No description provided for @routePlanName.
  ///
  /// In en, this message translates to:
  /// **'Route name'**
  String get routePlanName;

  /// No description provided for @routePlanNew.
  ///
  /// In en, this message translates to:
  /// **'New route'**
  String get routePlanNew;

  /// No description provided for @routePlanDefaultName.
  ///
  /// In en, this message translates to:
  /// **'Route {count}'**
  String routePlanDefaultName(int count);

  /// No description provided for @routePlanShare.
  ///
  /// In en, this message translates to:
  /// **'Share with team'**
  String get routePlanShare;

  /// No description provided for @routePlanShareOffline.
  ///
  /// In en, this message translates to:
  /// **'Connect to a TAK Server or radio first'**
  String get routePlanShareOffline;

  /// No description provided for @routePlanNavigate.
  ///
  /// In en, this message translates to:
  /// **'Navigate to the end point'**
  String get routePlanNavigate;

  /// No description provided for @routePlanShowOnMap.
  ///
  /// In en, this message translates to:
  /// **'Show on map'**
  String get routePlanShowOnMap;

  /// No description provided for @routePlanPoints.
  ///
  /// In en, this message translates to:
  /// **'{count} points'**
  String routePlanPoints(int count);

  /// No description provided for @routePlanShared.
  ///
  /// In en, this message translates to:
  /// **'Shared'**
  String get routePlanShared;

  /// No description provided for @routePlanDraft.
  ///
  /// In en, this message translates to:
  /// **'Route: {count} points'**
  String routePlanDraft(int count);

  /// No description provided for @routePlanSharedToast.
  ///
  /// In en, this message translates to:
  /// **'Route shared over {count} link(s)'**
  String routePlanSharedToast(int count);

  /// No description provided for @routePlanSaved.
  ///
  /// In en, this message translates to:
  /// **'Route saved'**
  String get routePlanSaved;

  /// No description provided for @nightMode.
  ///
  /// In en, this message translates to:
  /// **'Night mode (red)'**
  String get nightMode;

  /// No description provided for @nightModeHint.
  ///
  /// In en, this message translates to:
  /// **'Turns the whole screen dark red so it is easier on night vision and less visible'**
  String get nightModeHint;

  /// No description provided for @rollCall.
  ///
  /// In en, this message translates to:
  /// **'Roll call'**
  String get rollCall;

  /// No description provided for @rollCallHint.
  ///
  /// In en, this message translates to:
  /// **'Ask everyone in All Chat Rooms to report. Teammates reply with one tap; ATAK users see the message and can reply \"OK\".'**
  String get rollCallHint;

  /// No description provided for @rollCallStart.
  ///
  /// In en, this message translates to:
  /// **'Start a roll call'**
  String get rollCallStart;

  /// No description provided for @rollCallOffline.
  ///
  /// In en, this message translates to:
  /// **'Connect to a TAK Server or radio first'**
  String get rollCallOffline;

  /// No description provided for @rollCallNone.
  ///
  /// In en, this message translates to:
  /// **'No roll call yet.'**
  String get rollCallNone;

  /// No description provided for @rollCallBy.
  ///
  /// In en, this message translates to:
  /// **'Roll call by {who} at {time}'**
  String rollCallBy(String who, String time);

  /// No description provided for @rollCallAnswered.
  ///
  /// In en, this message translates to:
  /// **'{answered} of {total} replied'**
  String rollCallAnswered(int answered, int total);

  /// No description provided for @rollCallOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get rollCallOk;

  /// No description provided for @rollCallNeedSupport.
  ///
  /// In en, this message translates to:
  /// **'Need support'**
  String get rollCallNeedSupport;

  /// No description provided for @rollCallHurt.
  ///
  /// In en, this message translates to:
  /// **'Hurt'**
  String get rollCallHurt;

  /// No description provided for @rollCallNoReply.
  ///
  /// In en, this message translates to:
  /// **'No reply'**
  String get rollCallNoReply;

  /// No description provided for @rollCallIncoming.
  ///
  /// In en, this message translates to:
  /// **'{who} started a roll call'**
  String rollCallIncoming(String who);

  /// No description provided for @rollCallReplyOk.
  ///
  /// In en, this message translates to:
  /// **'Reply OK'**
  String get rollCallReplyOk;

  /// No description provided for @aar.
  ///
  /// In en, this message translates to:
  /// **'After-action review'**
  String get aar;

  /// No description provided for @aarHint.
  ///
  /// In en, this message translates to:
  /// **'Record positions, All Chat Rooms messages and emergency alerts during an operation, then replay them on the map. Recordings stay on this phone.'**
  String get aarHint;

  /// No description provided for @aarStart.
  ///
  /// In en, this message translates to:
  /// **'Start recording'**
  String get aarStart;

  /// No description provided for @aarStop.
  ///
  /// In en, this message translates to:
  /// **'Stop recording ({elapsed})'**
  String aarStop(String elapsed);

  /// No description provided for @aarName.
  ///
  /// In en, this message translates to:
  /// **'Recording name'**
  String get aarName;

  /// No description provided for @aarDefaultName.
  ///
  /// In en, this message translates to:
  /// **'Operation {date}'**
  String aarDefaultName(String date);

  /// No description provided for @aarEmpty.
  ///
  /// In en, this message translates to:
  /// **'No recordings yet.'**
  String get aarEmpty;

  /// No description provided for @aarLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open this recording'**
  String get aarLoadFailed;

  /// No description provided for @aarNoEvents.
  ///
  /// In en, this message translates to:
  /// **'No chat or alerts yet at this time.'**
  String get aarNoEvents;

  /// No description provided for @aarAlert.
  ///
  /// In en, this message translates to:
  /// **'{callsign}: {kind}'**
  String aarAlert(String callsign, String kind);

  /// No description provided for @aarAlertCancelled.
  ///
  /// In en, this message translates to:
  /// **'{callsign} cancelled the alert'**
  String aarAlertCancelled(String callsign);

  /// No description provided for @routePlanFollow.
  ///
  /// In en, this message translates to:
  /// **'Follow and report checkpoints'**
  String get routePlanFollow;

  /// No description provided for @routePlanFollowHint.
  ///
  /// In en, this message translates to:
  /// **'Each point is a checkpoint; reaching one sends a message to All Chat Rooms'**
  String get routePlanFollowHint;

  /// No description provided for @routePlanFollowStop.
  ///
  /// In en, this message translates to:
  /// **'Stop following'**
  String get routePlanFollowStop;

  /// No description provided for @routePlanCheckpointReached.
  ///
  /// In en, this message translates to:
  /// **'Checkpoint {index} of {name} reached.{reported}'**
  String routePlanCheckpointReached(int index, String name, String reported);

  /// No description provided for @routePlanEndReached.
  ///
  /// In en, this message translates to:
  /// **'End of {name} reached.{reported}'**
  String routePlanEndReached(String name, String reported);

  /// No description provided for @routePlanReported.
  ///
  /// In en, this message translates to:
  /// **' Reported to team.'**
  String get routePlanReported;

  /// No description provided for @chatReceiptDelivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get chatReceiptDelivered;

  /// No description provided for @chatReceiptRead.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get chatReceiptRead;

  /// No description provided for @losHere.
  ///
  /// In en, this message translates to:
  /// **'Line of sight from me to here'**
  String get losHere;

  /// No description provided for @losTitle.
  ///
  /// In en, this message translates to:
  /// **'Line of sight'**
  String get losTitle;

  /// No description provided for @losObserverHeight.
  ///
  /// In en, this message translates to:
  /// **'My height above ground (m)'**
  String get losObserverHeight;

  /// No description provided for @losTargetHeight.
  ///
  /// In en, this message translates to:
  /// **'Target height above ground (m)'**
  String get losTargetHeight;

  /// No description provided for @losRecalculate.
  ///
  /// In en, this message translates to:
  /// **'Recalculate'**
  String get losRecalculate;

  /// No description provided for @losCalculating.
  ///
  /// In en, this message translates to:
  /// **'Calculating…'**
  String get losCalculating;

  /// No description provided for @losDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading elevation data {done} / {total}'**
  String losDownloading(int done, int total);

  /// No description provided for @losVisible.
  ///
  /// In en, this message translates to:
  /// **'Visible: nothing blocks the line of sight.'**
  String get losVisible;

  /// No description provided for @losBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked by terrain at {distance} from you.'**
  String losBlocked(String distance);

  /// No description provided for @losSummary.
  ///
  /// In en, this message translates to:
  /// **'Distance {distance}. Ground: you {observer} m, target {target} m. Lowest clearance {clearance} m.'**
  String losSummary(String distance, int observer, int target, int clearance);

  /// No description provided for @losNote.
  ///
  /// In en, this message translates to:
  /// **'Elevation is about 30 m resolution and partly includes trees and buildings. Use the result as a guide only. Downloaded areas work offline.'**
  String get losNote;

  /// No description provided for @losErrorDownload.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download elevation data. Connect to the internet once for this area, then try again.'**
  String get losErrorDownload;

  /// No description provided for @losErrorTooFar.
  ///
  /// In en, this message translates to:
  /// **'Too far. Line of sight works up to 50 km.'**
  String get losErrorTooFar;

  /// No description provided for @losErrorMissing.
  ///
  /// In en, this message translates to:
  /// **'Elevation data for this area is missing.'**
  String get losErrorMissing;

  /// No description provided for @losErrorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Line of sight failed ({code}).'**
  String losErrorUnknown(String code);

  /// No description provided for @losNeedFix.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your location.'**
  String get losNeedFix;

  /// No description provided for @losDownloadTitle.
  ///
  /// In en, this message translates to:
  /// **'Download elevation data?'**
  String get losDownloadTitle;

  /// No description provided for @losDownloadBody.
  ///
  /// In en, this message translates to:
  /// **'This needs {count} elevation tiles from Terrain Tiles on AWS (Amazon S3). The download reveals the areas around you and the target to that server. After that, this area works offline.'**
  String losDownloadBody(int count);

  /// No description provided for @losDownloadOk.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get losDownloadOk;

  /// No description provided for @losErrorTooManyTiles.
  ///
  /// In en, this message translates to:
  /// **'This needs too much elevation data at once. Pick a closer point.'**
  String get losErrorTooManyTiles;

  /// No description provided for @losCancelled.
  ///
  /// In en, this message translates to:
  /// **'Not downloaded. Analyse again when you want to download this area.'**
  String get losCancelled;

  /// No description provided for @viewshedHere.
  ///
  /// In en, this message translates to:
  /// **'Viewshed from here'**
  String get viewshedHere;

  /// No description provided for @viewshedTitle.
  ///
  /// In en, this message translates to:
  /// **'Viewshed'**
  String get viewshedTitle;

  /// No description provided for @viewshedRadius.
  ///
  /// In en, this message translates to:
  /// **'Radius'**
  String get viewshedRadius;

  /// No description provided for @viewshedObserverHeight.
  ///
  /// In en, this message translates to:
  /// **'Observer height above ground (m)'**
  String get viewshedObserverHeight;

  /// No description provided for @viewshedRun.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get viewshedRun;

  /// No description provided for @viewshedCalculating.
  ///
  /// In en, this message translates to:
  /// **'Calculating viewshed…'**
  String get viewshedCalculating;

  /// No description provided for @viewshedResult.
  ///
  /// In en, this message translates to:
  /// **'Viewshed {radius}: {percent}% visible (green visible, red hidden).'**
  String viewshedResult(String radius, int percent);

  /// No description provided for @viewshedClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get viewshedClear;

  /// No description provided for @viewshedErrorTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Radius too large. Viewshed works up to 10 km.'**
  String get viewshedErrorTooLarge;

  /// No description provided for @viewshedErrorArea.
  ///
  /// In en, this message translates to:
  /// **'Viewshed isn\'t available this close to the map edge or the 180° meridian.'**
  String get viewshedErrorArea;

  /// No description provided for @exposureHere.
  ///
  /// In en, this message translates to:
  /// **'Check route exposure from here'**
  String get exposureHere;

  /// No description provided for @exposurePickRoute.
  ///
  /// In en, this message translates to:
  /// **'Which route should be checked from this observation point?'**
  String get exposurePickRoute;

  /// No description provided for @exposureCalculating.
  ///
  /// In en, this message translates to:
  /// **'Checking route exposure…'**
  String get exposureCalculating;

  /// No description provided for @exposureResult.
  ///
  /// In en, this message translates to:
  /// **'{route}: {length} ({percent}%) can be seen from that point (red).'**
  String exposureResult(String route, String length, int percent);

  /// No description provided for @exposureNone.
  ///
  /// In en, this message translates to:
  /// **'{route}: no part can be seen from that point.'**
  String exposureNone(String route);

  /// No description provided for @exposureOutOfRange.
  ///
  /// In en, this message translates to:
  /// **'Parts more than 50 km away were not checked.'**
  String get exposureOutOfRange;

  /// No description provided for @exportMapFile.
  ///
  /// In en, this message translates to:
  /// **'Export map file'**
  String get exportMapFile;

  /// No description provided for @exportMapDone.
  ///
  /// In en, this message translates to:
  /// **'Map file saved'**
  String get exportMapDone;

  /// No description provided for @exportMapFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the map file'**
  String get exportMapFailed;

  /// No description provided for @exportMapMissing.
  ///
  /// In en, this message translates to:
  /// **'The map file is missing'**
  String get exportMapMissing;

  /// No description provided for @exportMapUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Saving large files is not supported on this device'**
  String get exportMapUnsupported;

  /// No description provided for @losSummaryPoints.
  ///
  /// In en, this message translates to:
  /// **'Distance {distance}. Ground: start {observer} m, end {target} m. Lowest clearance {clearance} m.'**
  String losSummaryPoints(
    String distance,
    int observer,
    int target,
    int clearance,
  );

  /// No description provided for @losHeightDiff.
  ///
  /// In en, this message translates to:
  /// **'Height difference: end is {diff} m from the start over {distance}.'**
  String losHeightDiff(String diff, String distance);

  /// No description provided for @elevationHere.
  ///
  /// In en, this message translates to:
  /// **'Elevation here'**
  String get elevationHere;

  /// No description provided for @elevationResult.
  ///
  /// In en, this message translates to:
  /// **'Elevation about {m} m'**
  String elevationResult(int m);

  /// No description provided for @elevationFromYou.
  ///
  /// In en, this message translates to:
  /// **'{diff} m compared with you'**
  String elevationFromYou(String diff);

  /// No description provided for @elevationNoData.
  ///
  /// In en, this message translates to:
  /// **'No elevation data for this point'**
  String get elevationNoData;

  /// No description provided for @elevationLooking.
  ///
  /// In en, this message translates to:
  /// **'Looking up elevation…'**
  String get elevationLooking;

  /// No description provided for @measureProfile.
  ///
  /// In en, this message translates to:
  /// **'Elevation profile and height difference'**
  String get measureProfile;

  /// No description provided for @losBlockedPoints.
  ///
  /// In en, this message translates to:
  /// **'Blocked by terrain at {distance} from the start.'**
  String losBlockedPoints(String distance);

  /// No description provided for @hlzHere.
  ///
  /// In en, this message translates to:
  /// **'Helicopter landing zone check'**
  String get hlzHere;

  /// No description provided for @hlzTitle.
  ///
  /// In en, this message translates to:
  /// **'Helicopter landing zone'**
  String get hlzTitle;

  /// No description provided for @hlzDiameter.
  ///
  /// In en, this message translates to:
  /// **'Landing zone diameter'**
  String get hlzDiameter;

  /// No description provided for @hlzCalculating.
  ///
  /// In en, this message translates to:
  /// **'Checking slope…'**
  String get hlzCalculating;

  /// No description provided for @hlzSuitable.
  ///
  /// In en, this message translates to:
  /// **'Suitable: slope 7° or less'**
  String get hlzSuitable;

  /// No description provided for @hlzCaution.
  ///
  /// In en, this message translates to:
  /// **'Caution: slope 7–15°, landing may be difficult'**
  String get hlzCaution;

  /// No description provided for @hlzUnsuitable.
  ///
  /// In en, this message translates to:
  /// **'Unsuitable: slope over 15°'**
  String get hlzUnsuitable;

  /// No description provided for @hlzSummary.
  ///
  /// In en, this message translates to:
  /// **'Max slope {max}°, average {mean}°. Height range {relief} m. Elevation {elevation} m.'**
  String hlzSummary(String max, String mean, int relief, int elevation);

  /// No description provided for @hlzNote.
  ///
  /// In en, this message translates to:
  /// **'Elevation data has about {spacing} m resolution and cannot see trees, wires, rocks or buildings. Check the site before landing.'**
  String hlzNote(int spacing);

  /// No description provided for @hlzMark.
  ///
  /// In en, this message translates to:
  /// **'Mark as landing zone'**
  String get hlzMark;

  /// No description provided for @creditsTitle.
  ///
  /// In en, this message translates to:
  /// **'Open source & data sources'**
  String get creditsTitle;

  /// No description provided for @creditsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Map, road and elevation data credits, licenses'**
  String get creditsSubtitle;

  /// No description provided for @creditsIntro.
  ///
  /// In en, this message translates to:
  /// **'NexTAK is open source and uses these data sources. The small ⓘ on the map shows the current map\'s credit.'**
  String get creditsIntro;

  /// No description provided for @creditUsageOsm.
  ///
  /// In en, this message translates to:
  /// **'Map data, roads and place names'**
  String get creditUsageOsm;

  /// No description provided for @creditUsageBasemap.
  ///
  /// In en, this message translates to:
  /// **'Built-in map and offline map download'**
  String get creditUsageBasemap;

  /// No description provided for @creditUsageRouting.
  ///
  /// In en, this message translates to:
  /// **'Online routes when there is no offline road data'**
  String get creditUsageRouting;

  /// No description provided for @creditUsageRoadData.
  ///
  /// In en, this message translates to:
  /// **'Offline road data download'**
  String get creditUsageRoadData;

  /// No description provided for @creditUsageTerrain.
  ///
  /// In en, this message translates to:
  /// **'Elevation for line of sight, viewshed, route exposure, elevation and landing zone checks'**
  String get creditUsageTerrain;

  /// No description provided for @creditsImported.
  ///
  /// In en, this message translates to:
  /// **'Map sources you imported'**
  String get creditsImported;

  /// No description provided for @creditsLicensesHint.
  ///
  /// In en, this message translates to:
  /// **'Licenses of the open-source software in the app'**
  String get creditsLicensesHint;

  /// No description provided for @navPointer.
  ///
  /// In en, this message translates to:
  /// **'Direction arrow'**
  String get navPointer;

  /// No description provided for @navPointerNext.
  ///
  /// In en, this message translates to:
  /// **'Next turn'**
  String get navPointerNext;

  /// No description provided for @navPointerNorthUp.
  ///
  /// In en, this message translates to:
  /// **'North up (no compass)'**
  String get navPointerNorthUp;

  /// No description provided for @navPointerLabel.
  ///
  /// In en, this message translates to:
  /// **'Arrow pointing {deg} degrees'**
  String navPointerLabel(int deg);

  /// No description provided for @toolbarEdit.
  ///
  /// In en, this message translates to:
  /// **'Customize toolbar'**
  String get toolbarEdit;

  /// No description provided for @toolbarReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get toolbarReset;

  /// No description provided for @toolbarPinned.
  ///
  /// In en, this message translates to:
  /// **'On the toolbar ({n}/{max})'**
  String toolbarPinned(int n, int max);

  /// No description provided for @toolbarPinnedHint.
  ///
  /// In en, this message translates to:
  /// **'Always visible. Drag to reorder.'**
  String get toolbarPinnedHint;

  /// No description provided for @toolbarInMore.
  ///
  /// In en, this message translates to:
  /// **'In More'**
  String get toolbarInMore;

  /// No description provided for @toolbarFull.
  ///
  /// In en, this message translates to:
  /// **'The toolbar is full. Remove one first.'**
  String get toolbarFull;

  /// No description provided for @toolbarPin.
  ///
  /// In en, this message translates to:
  /// **'Add to toolbar'**
  String get toolbarPin;

  /// No description provided for @toolbarUnpin.
  ///
  /// In en, this message translates to:
  /// **'Move to More'**
  String get toolbarUnpin;

  /// No description provided for @panelOpacity.
  ///
  /// In en, this message translates to:
  /// **'Panel transparency'**
  String get panelOpacity;

  /// No description provided for @panelClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get panelClose;

  /// No description provided for @panelExpand.
  ///
  /// In en, this message translates to:
  /// **'Open full screen'**
  String get panelExpand;

  /// Short label under the basemap map button
  ///
  /// In en, this message translates to:
  /// **'Layers'**
  String get mapBtnLayers;

  /// Short label under the locate-me map button
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get mapBtnLocate;

  /// Status bar word after TAK/Mesh: connected
  ///
  /// In en, this message translates to:
  /// **'on'**
  String get linkShortOn;

  /// Status bar word: not connected
  ///
  /// In en, this message translates to:
  /// **'off'**
  String get linkShortOff;

  /// Status bar word: connecting or retrying
  ///
  /// In en, this message translates to:
  /// **'…'**
  String get linkShortWait;

  /// Status bar word: Mesh needs region setup
  ///
  /// In en, this message translates to:
  /// **'setup'**
  String get linkShortSetup;

  /// More menu section title
  ///
  /// In en, this message translates to:
  /// **'Comms'**
  String get toolGroupComms;

  /// More menu section title
  ///
  /// In en, this message translates to:
  /// **'Map & markers'**
  String get toolGroupMap;

  /// More menu section title
  ///
  /// In en, this message translates to:
  /// **'Ops & exercise'**
  String get toolGroupOps;

  /// More menu section title
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get toolGroupSystem;

  /// Short label under the locate button while following my position
  ///
  /// In en, this message translates to:
  /// **'Follow'**
  String get mapBtnFollow;

  /// Short label under the locate button while the map rotates with my heading
  ///
  /// In en, this message translates to:
  /// **'Heading'**
  String get mapBtnHeading;

  /// Short label under the compass button
  ///
  /// In en, this message translates to:
  /// **'N'**
  String get mapBtnNorth;

  /// Tooltip of the locate button in follow mode
  ///
  /// In en, this message translates to:
  /// **'Following my position (tap again to rotate the map with my heading)'**
  String get followTip;

  /// Tooltip of the locate button in heading-up mode
  ///
  /// In en, this message translates to:
  /// **'Map turns with my heading (tap to return to north up)'**
  String get headingTip;

  /// Tooltip of the compass button
  ///
  /// In en, this message translates to:
  /// **'Turn the map back to north up'**
  String get northUpTip;

  /// Snackbar when heading-up mode cannot start
  ///
  /// In en, this message translates to:
  /// **'This phone has no compass sensor; the map stays north up and follows your position.'**
  String get headingUnavailable;

  /// Tool name: global search
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// Search field hint
  ///
  /// In en, this message translates to:
  /// **'Name, callsign or coordinates'**
  String get searchHint;

  /// Tooltip of the clear button in search
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get searchClear;

  /// Search found nothing
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get searchEmpty;

  /// Search with empty query and no items
  ///
  /// In en, this message translates to:
  /// **'Nothing on the map yet. Type coordinates to jump there.'**
  String get searchNothing;

  /// Search result kind
  ///
  /// In en, this message translates to:
  /// **'Coordinates'**
  String get searchKindCoordinate;

  /// Search result kind
  ///
  /// In en, this message translates to:
  /// **'Teammate'**
  String get searchKindContact;

  /// Search result kind
  ///
  /// In en, this message translates to:
  /// **'Marker'**
  String get searchKindMarker;

  /// Search result kind
  ///
  /// In en, this message translates to:
  /// **'Drawing'**
  String get searchKindShape;

  /// Search result kind
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get searchKindRoute;

  /// Search result kind
  ///
  /// In en, this message translates to:
  /// **'Geofence'**
  String get searchKindFence;

  /// Tool and page title: list of teammates
  ///
  /// In en, this message translates to:
  /// **'Team list'**
  String get roster;

  /// Roster with no teammates
  ///
  /// In en, this message translates to:
  /// **'No teammates yet. Connect to a TAK Server or Mesh radio to see your team.'**
  String get rosterEmpty;

  /// Unit sheet action
  ///
  /// In en, this message translates to:
  /// **'Direct message'**
  String get unitDirectMessage;

  /// Unit sheet action
  ///
  /// In en, this message translates to:
  /// **'Navigate here'**
  String get unitNavigateTo;

  /// Roster header
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 teammate} other{{n} teammates}}'**
  String rosterCount(int n);

  /// Radial menu short label: add marker
  ///
  /// In en, this message translates to:
  /// **'Mark'**
  String get radialMarker;

  /// Radial menu short label: draw shape
  ///
  /// In en, this message translates to:
  /// **'Draw'**
  String get radialShape;

  /// Radial menu short label: range rings
  ///
  /// In en, this message translates to:
  /// **'Rings'**
  String get radialRings;

  /// Radial menu short label: measure
  ///
  /// In en, this message translates to:
  /// **'Measure'**
  String get radialMeasure;

  /// Radial menu short label: line of sight
  ///
  /// In en, this message translates to:
  /// **'Line of sight'**
  String get radialLos;

  /// Radial menu short label: walking navigation
  ///
  /// In en, this message translates to:
  /// **'Walk here'**
  String get radialWalk;

  /// Long-press sheet section
  ///
  /// In en, this message translates to:
  /// **'Mark & draw'**
  String get lpGroupMark;

  /// Long-press sheet section
  ///
  /// In en, this message translates to:
  /// **'Measure & terrain'**
  String get lpGroupMeasure;

  /// Long-press sheet section
  ///
  /// In en, this message translates to:
  /// **'Navigate'**
  String get lpGroupNav;

  /// Layer toggles title in the layers sheet
  ///
  /// In en, this message translates to:
  /// **'Show on map'**
  String get mapLayers;

  /// Layer toggle
  ///
  /// In en, this message translates to:
  /// **'Teammates'**
  String get layerTeammates;

  /// Layer toggle
  ///
  /// In en, this message translates to:
  /// **'Markers'**
  String get layerMarkers;

  /// Layer toggle
  ///
  /// In en, this message translates to:
  /// **'Drawings & fences'**
  String get layerDrawings;

  /// Layer toggle
  ///
  /// In en, this message translates to:
  /// **'Routes & tracks'**
  String get layerRoutes;

  /// Hint shown while selecting an offline download area
  ///
  /// In en, this message translates to:
  /// **'Move and zoom the map, drag the corners to set the area to download'**
  String get areaSelectHint;

  /// Button to continue after selecting the download area
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get areaSelectNext;

  /// Tooltip: navigate back along own track
  ///
  /// In en, this message translates to:
  /// **'Go back along this track'**
  String get backtrack;

  /// Name of the route created for going back along the track
  ///
  /// In en, this message translates to:
  /// **'Return {time}'**
  String backtrackName(String time);

  /// Caption under the route guide arrow
  ///
  /// In en, this message translates to:
  /// **'CP {n}/{total} · {name}'**
  String routeGuideCaption(int n, int total, String name);

  /// No description provided for @zoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get zoomIn;

  /// No description provided for @zoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get zoomOut;

  /// No description provided for @noGpsFix.
  ///
  /// In en, this message translates to:
  /// **'NO GPS'**
  String get noGpsFix;

  /// No description provided for @noGpsFixTip.
  ///
  /// In en, this message translates to:
  /// **'No location yet. Tap to locate me.'**
  String get noGpsFixTip;

  /// No description provided for @speedKmh.
  ///
  /// In en, this message translates to:
  /// **'{v} km/h'**
  String speedKmh(String v);

  /// No description provided for @altitudeM.
  ///
  /// In en, this message translates to:
  /// **'{v} m'**
  String altitudeM(String v);

  /// No description provided for @accuracyM.
  ///
  /// In en, this message translates to:
  /// **'±{v} m'**
  String accuracyM(String v);

  /// No description provided for @headingTrue.
  ///
  /// In en, this message translates to:
  /// **'{v}°T'**
  String headingTrue(String v);

  /// No description provided for @toolbarAtBottom.
  ///
  /// In en, this message translates to:
  /// **'Toolbar at the bottom (portrait)'**
  String get toolbarAtBottom;

  /// No description provided for @toolbarAtBottomHint.
  ///
  /// In en, this message translates to:
  /// **'Off: top right like ATAK. On: bottom row for one-handed use.'**
  String get toolbarAtBottomHint;

  /// No description provided for @quickStatus.
  ///
  /// In en, this message translates to:
  /// **'Quick status'**
  String get quickStatus;

  /// No description provided for @quickStatusHint.
  ///
  /// In en, this message translates to:
  /// **'One tap sends it to All Chat Rooms as a short English code; ATAK users see it too and can type the same words.'**
  String get quickStatusHint;

  /// No description provided for @qsOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get qsOk;

  /// No description provided for @qsMoving.
  ///
  /// In en, this message translates to:
  /// **'Moving'**
  String get qsMoving;

  /// No description provided for @qsHolding.
  ///
  /// In en, this message translates to:
  /// **'Holding'**
  String get qsHolding;

  /// No description provided for @qsNeedSupport.
  ///
  /// In en, this message translates to:
  /// **'Need support'**
  String get qsNeedSupport;

  /// No description provided for @qsContact.
  ///
  /// In en, this message translates to:
  /// **'Contact'**
  String get qsContact;

  /// No description provided for @qsRtb.
  ///
  /// In en, this message translates to:
  /// **'Returning (RTB)'**
  String get qsRtb;

  /// No description provided for @quickStatusSent.
  ///
  /// In en, this message translates to:
  /// **'Sent: {status}'**
  String quickStatusSent(String status);

  /// No description provided for @room.
  ///
  /// In en, this message translates to:
  /// **'Room'**
  String get room;

  /// No description provided for @roomJoinHint.
  ///
  /// In en, this message translates to:
  /// **'Scan the QR code from the organizer or a teammate. No account needed.'**
  String get roomJoinHint;

  /// No description provided for @roomCallsign.
  ///
  /// In en, this message translates to:
  /// **'Callsign'**
  String get roomCallsign;

  /// No description provided for @roomCallsignHint.
  ///
  /// In en, this message translates to:
  /// **'Shown to your side and the organizer'**
  String get roomCallsignHint;

  /// No description provided for @roomScan.
  ///
  /// In en, this message translates to:
  /// **'Scan entry code'**
  String get roomScan;

  /// No description provided for @roomEntering.
  ///
  /// In en, this message translates to:
  /// **'Entering…'**
  String get roomEntering;

  /// No description provided for @roomLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave room'**
  String get roomLeave;

  /// No description provided for @roomLeaveConfirm.
  ///
  /// In en, this message translates to:
  /// **'You will need a new entry code to come back.'**
  String get roomLeaveConfirm;

  /// No description provided for @roomStandby.
  ///
  /// In en, this message translates to:
  /// **'Standby'**
  String get roomStandby;

  /// No description provided for @roomActive.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get roomActive;

  /// No description provided for @roomNoSide.
  ///
  /// In en, this message translates to:
  /// **'Waiting for a side'**
  String get roomNoSide;

  /// No description provided for @roomOrganizer.
  ///
  /// In en, this message translates to:
  /// **'Organizer'**
  String get roomOrganizer;

  /// No description provided for @roomSide.
  ///
  /// In en, this message translates to:
  /// **'Side'**
  String get roomSide;

  /// No description provided for @roomState.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get roomState;

  /// No description provided for @roomVenue.
  ///
  /// In en, this message translates to:
  /// **'Venue'**
  String get roomVenue;

  /// No description provided for @roomConnection.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get roomConnection;

  /// No description provided for @roomPrivacy.
  ///
  /// In en, this message translates to:
  /// **'In rooms opened by a venue, the organizer sees every side\'s positions and messages, including direct messages.'**
  String get roomPrivacy;

  /// No description provided for @roomSideCleared.
  ///
  /// In en, this message translates to:
  /// **'Positions and messages from your previous side are cleared when you switch sides.'**
  String get roomSideCleared;

  /// No description provided for @roomLastServer.
  ///
  /// In en, this message translates to:
  /// **'Entering a room disconnects the TAK Server.'**
  String get roomLastServer;

  /// No description provided for @errTakInRoom.
  ///
  /// In en, this message translates to:
  /// **'Leave the room before connecting to a TAK Server'**
  String get errTakInRoom;

  /// No description provided for @errRoomNotACode.
  ///
  /// In en, this message translates to:
  /// **'This is not an entry code'**
  String get errRoomNotACode;

  /// No description provided for @errRoomCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'This code is no longer valid. Ask the organizer for a new one.'**
  String get errRoomCodeInvalid;

  /// No description provided for @errRoomCodeUsed.
  ///
  /// In en, this message translates to:
  /// **'This code was already used on another phone'**
  String get errRoomCodeUsed;

  /// No description provided for @errRoomEnded.
  ///
  /// In en, this message translates to:
  /// **'This session has ended'**
  String get errRoomEnded;

  /// No description provided for @errRoomFull.
  ///
  /// In en, this message translates to:
  /// **'The room is full'**
  String get errRoomFull;

  /// No description provided for @errRoomRemoved.
  ///
  /// In en, this message translates to:
  /// **'The organizer removed you from the room'**
  String get errRoomRemoved;

  /// No description provided for @errRoomReplaced.
  ///
  /// In en, this message translates to:
  /// **'Your entry moved to another phone'**
  String get errRoomReplaced;

  /// No description provided for @errRoomUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'Your entry is no longer valid'**
  String get errRoomUnauthorized;

  /// No description provided for @errRoomServer.
  ///
  /// In en, this message translates to:
  /// **'The room service is not responding. Try again.'**
  String get errRoomServer;

  /// No description provided for @lobby.
  ///
  /// In en, this message translates to:
  /// **'Lobby'**
  String get lobby;

  /// No description provided for @lobbyServer.
  ///
  /// In en, this message translates to:
  /// **'Lobby address'**
  String get lobbyServer;

  /// No description provided for @lobbyLogin.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get lobbyLogin;

  /// No description provided for @lobbyLoginHint.
  ///
  /// In en, this message translates to:
  /// **'3–32 letters, digits, . _ or -'**
  String get lobbyLoginHint;

  /// No description provided for @lobbyPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get lobbyPassword;

  /// No description provided for @lobbyPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'At least 10 characters'**
  String get lobbyPasswordHint;

  /// No description provided for @lobbySignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get lobbySignIn;

  /// No description provided for @lobbyRegister.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get lobbyRegister;

  /// No description provided for @lobbyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'I already have an account'**
  String get lobbyHaveAccount;

  /// No description provided for @lobbySignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get lobbySignOut;

  /// No description provided for @lobbyDeleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get lobbyDeleteAccount;

  /// No description provided for @lobbyDeleteAccountConfirm.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone. You can still enter rooms with an entry code.'**
  String get lobbyDeleteAccountConfirm;

  /// No description provided for @lobbyIntro.
  ///
  /// In en, this message translates to:
  /// **'Sign in to see venues and how full their rooms are. You don\'t need an account to enter with an entry code.'**
  String get lobbyIntro;

  /// No description provided for @lobbyRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get lobbyRefresh;

  /// No description provided for @lobbyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No venues yet'**
  String get lobbyEmpty;

  /// No description provided for @lobbyNoRooms.
  ///
  /// In en, this message translates to:
  /// **'No open rooms'**
  String get lobbyNoRooms;

  /// No description provided for @lobbyList.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get lobbyList;

  /// No description provided for @lobbyMap.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get lobbyMap;

  /// No description provided for @lobbyScanHint.
  ///
  /// In en, this message translates to:
  /// **'Get an entry code from the venue\'s front desk'**
  String get lobbyScanHint;

  /// No description provided for @lobbyMyVenues.
  ///
  /// In en, this message translates to:
  /// **'Venues I manage'**
  String get lobbyMyVenues;

  /// No description provided for @lobbyAddVenue.
  ///
  /// In en, this message translates to:
  /// **'Register a venue'**
  String get lobbyAddVenue;

  /// No description provided for @venueFee.
  ///
  /// In en, this message translates to:
  /// **'Fee'**
  String get venueFee;

  /// No description provided for @venueRules.
  ///
  /// In en, this message translates to:
  /// **'Rules'**
  String get venueRules;

  /// No description provided for @venueIntro.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get venueIntro;

  /// No description provided for @venueRooms.
  ///
  /// In en, this message translates to:
  /// **'Rooms'**
  String get venueRooms;

  /// No description provided for @venueNavigate.
  ///
  /// In en, this message translates to:
  /// **'Navigate'**
  String get venueNavigate;

  /// No description provided for @venueName.
  ///
  /// In en, this message translates to:
  /// **'Venue name'**
  String get venueName;

  /// No description provided for @venueArea.
  ///
  /// In en, this message translates to:
  /// **'Area'**
  String get venueArea;

  /// No description provided for @venuePosition.
  ///
  /// In en, this message translates to:
  /// **'Position (latitude, longitude)'**
  String get venuePosition;

  /// No description provided for @venuePositionInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter latitude and longitude, for example 25.03, 121.56'**
  String get venuePositionInvalid;

  /// No description provided for @venueReverify.
  ///
  /// In en, this message translates to:
  /// **'Changing the name or position requires verification again.'**
  String get venueReverify;

  /// No description provided for @venuePending.
  ///
  /// In en, this message translates to:
  /// **'Waiting for verification. Rooms can be opened once verified.'**
  String get venuePending;

  /// No description provided for @venueStaff.
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get venueStaff;

  /// No description provided for @venueStaffAdd.
  ///
  /// In en, this message translates to:
  /// **'Add staff'**
  String get venueStaffAdd;

  /// No description provided for @venueStaffHint.
  ///
  /// In en, this message translates to:
  /// **'Staff can issue codes and manage rooms and players.'**
  String get venueStaffHint;

  /// No description provided for @venueOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get venueOwner;

  /// No description provided for @venueRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get venueRemove;

  /// No description provided for @venueTabCodes.
  ///
  /// In en, this message translates to:
  /// **'Codes'**
  String get venueTabCodes;

  /// No description provided for @venueTabRooms.
  ///
  /// In en, this message translates to:
  /// **'Rooms'**
  String get venueTabRooms;

  /// No description provided for @venueTabPlayers.
  ///
  /// In en, this message translates to:
  /// **'Players'**
  String get venueTabPlayers;

  /// No description provided for @venueTabReport.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get venueTabReport;

  /// No description provided for @venueNoSession.
  ///
  /// In en, this message translates to:
  /// **'Open a room first'**
  String get venueNoSession;

  /// No description provided for @codeStart.
  ///
  /// In en, this message translates to:
  /// **'Start issuing'**
  String get codeStart;

  /// No description provided for @codeStop.
  ///
  /// In en, this message translates to:
  /// **'Stop issuing'**
  String get codeStop;

  /// No description provided for @codeHint.
  ///
  /// In en, this message translates to:
  /// **'One code per player. The next code appears once this one is used.'**
  String get codeHint;

  /// No description provided for @codeReplace.
  ///
  /// In en, this message translates to:
  /// **'Void and replace'**
  String get codeReplace;

  /// No description provided for @codeEntered.
  ///
  /// In en, this message translates to:
  /// **'Entered'**
  String get codeEntered;

  /// No description provided for @codeReissue.
  ///
  /// In en, this message translates to:
  /// **'New code for a new phone'**
  String get codeReissue;

  /// No description provided for @codeReissueHint.
  ///
  /// In en, this message translates to:
  /// **'The old phone is disconnected when the new one enters. The headcount doesn\'t change.'**
  String get codeReissueHint;

  /// No description provided for @sessionNew.
  ///
  /// In en, this message translates to:
  /// **'Open a room'**
  String get sessionNew;

  /// No description provided for @sessionName.
  ///
  /// In en, this message translates to:
  /// **'Room name'**
  String get sessionName;

  /// No description provided for @sessionCapacity.
  ///
  /// In en, this message translates to:
  /// **'Player limit'**
  String get sessionCapacity;

  /// No description provided for @sessionSides.
  ///
  /// In en, this message translates to:
  /// **'Sides, separated by commas'**
  String get sessionSides;

  /// No description provided for @sessionSidesDefault.
  ///
  /// In en, this message translates to:
  /// **'Red, Blue'**
  String get sessionSidesDefault;

  /// No description provided for @sessionStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get sessionStart;

  /// No description provided for @sessionPause.
  ///
  /// In en, this message translates to:
  /// **'Back to standby'**
  String get sessionPause;

  /// No description provided for @sessionEnd.
  ///
  /// In en, this message translates to:
  /// **'End room'**
  String get sessionEnd;

  /// No description provided for @sessionEndConfirm.
  ///
  /// In en, this message translates to:
  /// **'Everyone is disconnected and unused codes stop working. This cannot be undone.'**
  String get sessionEndConfirm;

  /// No description provided for @sessionOrganize.
  ///
  /// In en, this message translates to:
  /// **'Enter as organizer'**
  String get sessionOrganize;

  /// No description provided for @sessionInRoom.
  ///
  /// In en, this message translates to:
  /// **'Leave the current room first'**
  String get sessionInRoom;

  /// No description provided for @sessionEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get sessionEnded;

  /// No description provided for @playerSplit.
  ///
  /// In en, this message translates to:
  /// **'Suggest sides'**
  String get playerSplit;

  /// No description provided for @playerSplitTitle.
  ///
  /// In en, this message translates to:
  /// **'Suggested sides'**
  String get playerSplitTitle;

  /// No description provided for @playerSplitHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a player to change sides. Nothing changes until you apply.'**
  String get playerSplitHint;

  /// No description provided for @playerSplitNone.
  ///
  /// In en, this message translates to:
  /// **'Everyone already has a side'**
  String get playerSplitNone;

  /// No description provided for @playerApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get playerApply;

  /// No description provided for @playerRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from room'**
  String get playerRemove;

  /// No description provided for @playerRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'They are disconnected and need a new entry code to return.'**
  String get playerRemoveConfirm;

  /// No description provided for @playerMove.
  ///
  /// In en, this message translates to:
  /// **'Move to {side}'**
  String playerMove(String side);

  /// No description provided for @playerOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get playerOffline;

  /// No description provided for @playerNone.
  ///
  /// In en, this message translates to:
  /// **'No players yet'**
  String get playerNone;

  /// No description provided for @reportIssued.
  ///
  /// In en, this message translates to:
  /// **'Issued'**
  String get reportIssued;

  /// No description provided for @reportVoided.
  ///
  /// In en, this message translates to:
  /// **'Voided'**
  String get reportVoided;

  /// No description provided for @reportWaiting.
  ///
  /// In en, this message translates to:
  /// **'Unused'**
  String get reportWaiting;

  /// No description provided for @reportHint.
  ///
  /// In en, this message translates to:
  /// **'Issued = entered + voided + unused'**
  String get reportHint;

  /// No description provided for @errLobbyServer.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid https address'**
  String get errLobbyServer;

  /// No description provided for @errLoginFailed.
  ///
  /// In en, this message translates to:
  /// **'Wrong account or password'**
  String get errLoginFailed;

  /// No description provided for @errLoginTaken.
  ///
  /// In en, this message translates to:
  /// **'This account name is taken'**
  String get errLoginTaken;

  /// No description provided for @errTooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in 15 minutes.'**
  String get errTooManyAttempts;

  /// No description provided for @errSignInAgain.
  ///
  /// In en, this message translates to:
  /// **'Please sign in again'**
  String get errSignInAgain;

  /// No description provided for @errVenueForbidden.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have permission for this'**
  String get errVenueForbidden;

  /// No description provided for @errVenueInput.
  ///
  /// In en, this message translates to:
  /// **'Check the fields and try again'**
  String get errVenueInput;

  /// No description provided for @errVenueNotFound.
  ///
  /// In en, this message translates to:
  /// **'Not found'**
  String get errVenueNotFound;

  /// No description provided for @errVenueNotVerified.
  ///
  /// In en, this message translates to:
  /// **'The venue is not verified yet'**
  String get errVenueNotVerified;

  /// No description provided for @errTooManyRooms.
  ///
  /// In en, this message translates to:
  /// **'The venue has reached its limit of open rooms'**
  String get errTooManyRooms;

  /// No description provided for @errLastOwner.
  ///
  /// In en, this message translates to:
  /// **'A venue needs at least one owner'**
  String get errLastOwner;

  /// No description provided for @demoSession.
  ///
  /// In en, this message translates to:
  /// **'Practice session'**
  String get demoSession;

  /// No description provided for @demoStart.
  ///
  /// In en, this message translates to:
  /// **'Try the practice session'**
  String get demoStart;

  /// No description provided for @demoHint.
  ///
  /// In en, this message translates to:
  /// **'Teammates here are simulated. Nothing leaves this phone.'**
  String get demoHint;

  /// No description provided for @demoLeaveConfirm.
  ///
  /// In en, this message translates to:
  /// **'The practice session will close.'**
  String get demoLeaveConfirm;

  /// No description provided for @demoHello.
  ///
  /// In en, this message translates to:
  /// **'Welcome. Long-press a message to reply or react.'**
  String get demoHello;

  /// No description provided for @demoMarker.
  ///
  /// In en, this message translates to:
  /// **'Rally point'**
  String get demoMarker;

  /// No description provided for @demoMarkerPlaced.
  ///
  /// In en, this message translates to:
  /// **'I placed a rally point. Tap the note to see it on the map.'**
  String get demoMarkerPlaced;

  /// No description provided for @demoReply.
  ///
  /// In en, this message translates to:
  /// **'Copy that'**
  String get demoReply;

  /// No description provided for @errRoomKey.
  ///
  /// In en, this message translates to:
  /// **'The encryption key does not match. Ask the host for a new link.'**
  String get errRoomKey;

  /// No description provided for @errSessionsOff.
  ///
  /// In en, this message translates to:
  /// **'This server does not allow players to open sessions'**
  String get errSessionsOff;

  /// No description provided for @errServerBusy.
  ///
  /// In en, this message translates to:
  /// **'The server is full. Try again later.'**
  String get errServerBusy;

  /// No description provided for @errRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again later.'**
  String get errRateLimited;

  /// No description provided for @errTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The file is too large, or the session has used up its space'**
  String get errTooLarge;

  /// No description provided for @errNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'Only the host can do this'**
  String get errNotAllowed;

  /// No description provided for @errBadRequest.
  ///
  /// In en, this message translates to:
  /// **'Check what you entered and try again'**
  String get errBadRequest;

  /// No description provided for @errMemberGone.
  ///
  /// In en, this message translates to:
  /// **'This person already left'**
  String get errMemberGone;

  /// No description provided for @errRequestDenied.
  ///
  /// In en, this message translates to:
  /// **'The host did not accept your request'**
  String get errRequestDenied;

  /// No description provided for @errDemoMesh.
  ///
  /// In en, this message translates to:
  /// **'Disconnect the mesh radio before starting the practice session'**
  String get errDemoMesh;

  /// No description provided for @playJoin.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get playJoin;

  /// No description provided for @playJoinFrom.
  ///
  /// In en, this message translates to:
  /// **'You are invited to a session on {server}'**
  String playJoinFrom(String server);

  /// No description provided for @playPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste invite link'**
  String get playPaste;

  /// No description provided for @playNew.
  ///
  /// In en, this message translates to:
  /// **'Open a session'**
  String get playNew;

  /// No description provided for @playName.
  ///
  /// In en, this message translates to:
  /// **'Session name'**
  String get playName;

  /// No description provided for @playServer.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get playServer;

  /// No description provided for @playOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get playOpen;

  /// No description provided for @playOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening…'**
  String get playOpening;

  /// No description provided for @playPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Positions, messages, photos and voice are encrypted on the phones. The server cannot read them. Anyone with the invite link can join.'**
  String get playPrivacy;

  /// No description provided for @playLeaveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Messages and photos from this session will be deleted from this phone. You need the invite link to come back.'**
  String get playLeaveConfirm;

  /// No description provided for @playAlreadyInside.
  ///
  /// In en, this message translates to:
  /// **'Leave this room first, then open the invite link again.'**
  String get playAlreadyInside;

  /// No description provided for @playWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the host to accept…'**
  String get playWaiting;

  /// No description provided for @playStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get playStart;

  /// No description provided for @playPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get playPause;

  /// No description provided for @playStandbyHint.
  ///
  /// In en, this message translates to:
  /// **'Positions are not shared until the session starts. Chat works now.'**
  String get playStandbyHint;

  /// No description provided for @playActiveHint.
  ///
  /// In en, this message translates to:
  /// **'Everyone is sharing their position.'**
  String get playActiveHint;

  /// No description provided for @playInvite.
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get playInvite;

  /// No description provided for @playInviteHint.
  ///
  /// In en, this message translates to:
  /// **'Teammates scan this or open the link. No account needed.'**
  String get playInviteHint;

  /// No description provided for @playShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get playShare;

  /// No description provided for @playShareText.
  ///
  /// In en, this message translates to:
  /// **'Join my NexTAK session: {link}'**
  String playShareText(String link);

  /// No description provided for @playCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get playCopy;

  /// No description provided for @playLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get playLinkCopied;

  /// No description provided for @playNewLink.
  ///
  /// In en, this message translates to:
  /// **'Replace invite link'**
  String get playNewLink;

  /// No description provided for @playNewLinkConfirm.
  ///
  /// In en, this message translates to:
  /// **'The old link and QR code stop working. People already inside stay.'**
  String get playNewLinkConfirm;

  /// No description provided for @playPublic.
  ///
  /// In en, this message translates to:
  /// **'Show in the lobby'**
  String get playPublic;

  /// No description provided for @playPublicHint.
  ///
  /// In en, this message translates to:
  /// **'Signed-in players see the name and headcount. You approve each request.'**
  String get playPublicHint;

  /// No description provided for @playPublicSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in to the lobby on the same server first.'**
  String get playPublicSignIn;

  /// No description provided for @playPublicConfirm.
  ///
  /// In en, this message translates to:
  /// **'This name is shown to everyone in the lobby and is not encrypted.'**
  String get playPublicConfirm;

  /// No description provided for @playPublicTitle.
  ///
  /// In en, this message translates to:
  /// **'Public name'**
  String get playPublicTitle;

  /// No description provided for @playPublish.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get playPublish;

  /// No description provided for @playHostOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the host can post'**
  String get playHostOnly;

  /// No description provided for @playHostOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Applies to All Chat Rooms. Groups and direct messages still work.'**
  String get playHostOnlyHint;

  /// No description provided for @playEnd.
  ///
  /// In en, this message translates to:
  /// **'End session'**
  String get playEnd;

  /// No description provided for @playEndConfirm.
  ///
  /// In en, this message translates to:
  /// **'Everyone is disconnected and the session cannot be reopened.'**
  String get playEndConfirm;

  /// No description provided for @playRequest.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to join'**
  String playRequest(String name);

  /// No description provided for @playAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get playAccept;

  /// No description provided for @playDeny.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get playDeny;

  /// No description provided for @playMembers.
  ///
  /// In en, this message translates to:
  /// **'Members ({count})'**
  String playMembers(int count);

  /// No description provided for @playYou.
  ///
  /// In en, this message translates to:
  /// **'you'**
  String get playYou;

  /// No description provided for @playHost.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get playHost;

  /// No description provided for @playOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get playOnline;

  /// No description provided for @playOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get playOffline;

  /// No description provided for @playKick.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get playKick;

  /// No description provided for @playKickConfirm.
  ///
  /// In en, this message translates to:
  /// **'{name} is removed, that phone cannot rejoin, and the invite link is replaced.'**
  String playKickConfirm(String name);

  /// No description provided for @playHandOver.
  ///
  /// In en, this message translates to:
  /// **'Make host'**
  String get playHandOver;

  /// No description provided for @playHandOverConfirm.
  ///
  /// In en, this message translates to:
  /// **'{name} becomes the host and you become a regular member.'**
  String playHandOverConfirm(String name);

  /// No description provided for @readyOk.
  ///
  /// In en, this message translates to:
  /// **'This phone is ready'**
  String get readyOk;

  /// No description provided for @readyTitle.
  ///
  /// In en, this message translates to:
  /// **'Fix these before you play'**
  String get readyTitle;

  /// No description provided for @readyLocation.
  ///
  /// In en, this message translates to:
  /// **'Location is not allowed'**
  String get readyLocation;

  /// No description provided for @readyPrecise.
  ///
  /// In en, this message translates to:
  /// **'Only approximate location is allowed'**
  String get readyPrecise;

  /// No description provided for @readyGps.
  ///
  /// In en, this message translates to:
  /// **'Location is turned off'**
  String get readyGps;

  /// No description provided for @readyNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off'**
  String get readyNotifications;

  /// No description provided for @readyBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery optimization may stop sharing in the background'**
  String get readyBattery;

  /// No description provided for @readyPowerSave.
  ///
  /// In en, this message translates to:
  /// **'Battery saver is on'**
  String get readyPowerSave;

  /// No description provided for @chatPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get chatPhoto;

  /// No description provided for @chatVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get chatVoice;

  /// No description provided for @chatTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get chatTakePhoto;

  /// No description provided for @chatPickPhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get chatPickPhoto;

  /// No description provided for @chatPhotoFailed.
  ///
  /// In en, this message translates to:
  /// **'This photo cannot be sent'**
  String get chatPhotoFailed;

  /// No description provided for @chatMicDenied.
  ///
  /// In en, this message translates to:
  /// **'The microphone is not available. Check the permission.'**
  String get chatMicDenied;

  /// No description provided for @chatVoiceDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard recording'**
  String get chatVoiceDiscard;

  /// No description provided for @chatMediaFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load. Tap to retry.'**
  String get chatMediaFailed;

  /// No description provided for @chatNewMarker.
  ///
  /// In en, this message translates to:
  /// **'New marker: {name}'**
  String chatNewMarker(String name);

  /// No description provided for @chatRetry.
  ///
  /// In en, this message translates to:
  /// **'Not sent. Tap to retry.'**
  String get chatRetry;

  /// No description provided for @chatPending.
  ///
  /// In en, this message translates to:
  /// **'Sending'**
  String get chatPending;

  /// No description provided for @chatSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get chatSent;

  /// No description provided for @chatHostOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the host can post here'**
  String get chatHostOnly;

  /// No description provided for @chatReply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get chatReply;

  /// No description provided for @chatCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get chatCopy;

  /// No description provided for @chatPin.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get chatPin;

  /// No description provided for @chatUnpin.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get chatUnpin;

  /// No description provided for @chatNewGroup.
  ///
  /// In en, this message translates to:
  /// **'New group'**
  String get chatNewGroup;

  /// No description provided for @chatGroupName.
  ///
  /// In en, this message translates to:
  /// **'Group name'**
  String get chatGroupName;

  /// No description provided for @chatGroupCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get chatGroupCreate;

  /// No description provided for @chatGroupSize.
  ///
  /// In en, this message translates to:
  /// **'{count} members'**
  String chatGroupSize(int count);

  /// No description provided for @unitBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery {percent}%'**
  String unitBattery(int percent);

  /// No description provided for @rosterNoPosition.
  ///
  /// In en, this message translates to:
  /// **'No position yet'**
  String get rosterNoPosition;

  /// No description provided for @lobbyPlayerSessions.
  ///
  /// In en, this message translates to:
  /// **'Opened by players'**
  String get lobbyPlayerSessions;

  /// No description provided for @lobbyRequestJoin.
  ///
  /// In en, this message translates to:
  /// **'Ask to join'**
  String get lobbyRequestJoin;

  /// No description provided for @lobbyRequestJoinHint.
  ///
  /// In en, this message translates to:
  /// **'The host decides who can join. NexTAK does not verify who opened this session.'**
  String get lobbyRequestJoinHint;

  /// No description provided for @alertJoinRequest.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to join your session'**
  String alertJoinRequest(String name);

  /// No description provided for @lobbyLeaveRoomFirst.
  ///
  /// In en, this message translates to:
  /// **'Leave the current room first'**
  String get lobbyLeaveRoomFirst;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hant':
            return AppLocalizationsZhHant();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
