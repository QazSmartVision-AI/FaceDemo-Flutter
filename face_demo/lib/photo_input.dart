import 'face_sdk.dart';

import 'config.dart';

/// A photo to enroll or identify: a file from the gallery, or a frame from the camera.
class PhotoInput {
  const PhotoInput.file(String this.path)
      : image = null,
        mirrored = false;

  /// A camera frame. [mirrored] is true for the front camera: the face crop and attributes
  /// are shown mirrored, like the preview.
  const PhotoInput.camera(FaceImage this.image, {required this.mirrored}) : path = null;

  final String? path;
  final FaceImage? image;
  final bool mirrored;

  /// The image for the SDK. The caller disposes it.
  Future<FaceImage> open() async =>
      image ?? await FaceImage.fromFile(path!, maxEdge: Config.maxImageEdge);
}
