import 'package:image_picker/image_picker.dart';

import '../constants/app_constants.dart';

/// Image picking with the free-tier limits from spec §4:
/// compressed (quality 70), max width 1200px, gallery only in v1.
/// Returns null when the user cancels — never throws for a cancel.
class ImageHelpers {
  static final ImagePicker _picker = ImagePicker();

  static Future<XFile?> pickImageFromGallery() async {
    try {
      return await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: AppConstants.imageQuality,
        maxWidth: AppConstants.imageMaxWidth,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<XFile?> pickImageFromCamera() async {
    try {
      return await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: AppConstants.imageQuality,
        maxWidth: AppConstants.imageMaxWidth,
      );
    } catch (_) {
      return null;
    }
  }
}
