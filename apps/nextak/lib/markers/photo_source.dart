import 'package:image_picker/image_picker.dart';

import '../src/rust/api/datapackage.dart' as rust;

/// 照片來源（ROADMAP 1.13）：相機或相簿。測試可換成假的。
abstract class PhotoSource {
  /// 這台裝置能不能拍照（Windows 等沒有相機介面時為 false）。
  bool get canTakePhoto;

  /// 拍照或從相簿選一張；回傳暫存檔路徑，取消為 null。
  Future<String?> pick({required bool camera});

  /// 照片的拍攝位置（JPEG EXIF GPS）；沒有時為 null。
  Future<(double, double)?> location(String path);
}

class DevicePhotoSource implements PhotoSource {
  DevicePhotoSource();

  final _picker = ImagePicker();

  @override
  bool get canTakePhoto => _picker.supportsImageSource(ImageSource.camera);

  @override
  Future<String?> pick({required bool camera}) async {
    final f = await _picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      // 縮小以便存檔與打包；Android 縮圖時保留 EXIF 拍攝位置。
      maxWidth: 2560,
      maxHeight: 2560,
      imageQuality: 85,
    );
    return f?.path;
  }

  @override
  Future<(double, double)?> location(String path) async {
    final p = await rust.photoGps(path: path);
    return p == null ? null : (p.lat, p.lon);
  }
}
