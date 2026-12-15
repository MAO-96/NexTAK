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
  /// **'Offline areas of {name} are used automatically when there is no network.'**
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
