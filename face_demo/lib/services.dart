import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'face_sdk.dart';

import 'face_store.dart';
import 'licenses.dart';

/// The shared SDK instance and enrolled-face store.
class Services {
  static Future<QsvFace>? _sdk;
  static Future<FaceStore>? _store;

  /// Face Demo Pro links Face SDK Pro, which adds face attributes. Set by [init].
  static bool isPro = false;

  /// Reads which SDK edition this app links. Call once before runApp.
  static Future<void> init() async {
    isPro = await QsvFace.linkedEdition() == FaceSdkEdition.pro;
  }

  /// The SDK, created on first use with this app's license. QsvFace runs its calls off the UI
  /// thread, and one instance serves every screen. Throws FaceException if the license can't
  /// be used.
  static Future<QsvFace> sdk() => _sdk ??= () async {
        return QsvFace.create(Licenses.forApp(await QsvFace.applicationId()));
      }()
          .catchError((Object e) {
        _sdk = null; // try again next time
        throw e;
      });

  /// The enrolled-face store, loaded on first use.
  static Future<FaceStore> store() => _store ??= () async {
        final dir = await getApplicationSupportDirectory();
        return FaceStore.open(Directory('${dir.path}/faces'));
      }();
}
