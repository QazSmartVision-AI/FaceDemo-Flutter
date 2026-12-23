<div align="center">

<img src="https://github.com/user-attachments/assets/68c41b0f-2298-420b-b847-31165faaa502" alt="QazSmartVision.AI" width="480">

# Face SDK — Flutter samples

**Face detection, face sharpness, passive liveness and face recognition for Flutter, on Android and iOS.**<br>
**Face SDK Pro** adds face attribute analysis. Everything runs on the device, with no network connection.

![Flutter](https://img.shields.io/badge/Flutter-3.50%2B-02569B?logo=flutter&logoColor=white)
![Android 7.0+](https://img.shields.io/badge/Android-7.0%2B%20(API%2024)-3DDC84?logo=android&logoColor=white)
![iOS 16+](https://img.shields.io/badge/iOS-16%2B-000000?logo=apple&logoColor=white)
![On-device](https://img.shields.io/badge/runs-100%25%20on--device-success)

[Sample apps](#sample-apps) · [SDK editions](#sdk-editions) · [Build and run](#build-and-run) · [Using the SDK](#using-the-sdk-in-your-app) · [Licenses](#licenses)

</div>

## Sample app screenshots

<p align="center">
  <a href="https://github.com/user-attachments/assets/b6e38496-fb37-43be-a431-814100a86ef7"><img src="https://github.com/user-attachments/assets/b6e38496-fb37-43be-a431-814100a86ef7" width="24%" 
  alt="Home"></a>
  <a href="https://github.com/user-attachments/assets/445e9266-2214-499d-ac1a-68bed3b86bbb"><img src="https://github.com/user-attachments/assets/445e9266-2214-499d-ac1a-68bed3b86bbb" width="24%" 
  alt="Enroll"></a>
  <a href="https://github.com/user-attachments/assets/7ea9efa7-92b3-4957-9e48-7dbd846261a6"><img src="https://github.com/user-attachments/assets/7ea9efa7-92b3-4957-9e48-7dbd846261a6" width="24%" alt="Identify"></a>
  <a href="https://github.com/user-attachments/assets/f9ca379a-3b99-404b-b3fc-d52dd58477cd"><img src="https://github.com/user-attachments/assets/f9ca379a-3b99-404b-b3fc-d52dd58477cd" width="24%" 
  alt="Quickstart"></a><br>
  <em>The sample app’s Home, Enroll, Identify, and Quickstart screens.</em>
</p>

## Sample apps

This repository contains two Flutter plugins, one per SDK edition, each with the prebuilt SDK
inside it, and the Face Demo sample app, in a **Basic** and a **Pro** version.

```text
FaceDemo-Flutter/
├── qsvface/                 Face SDK plugin: Dart API, Android AAR, iOS XCFramework
├── qsvface_pro/             Face SDK Pro plugin: the same Dart API, plus face attributes
├── face_demo/               Face Demo (uses qsvface)
└── face_demo_pro/           Face Demo Pro (uses qsvface_pro)
```

Both plugins have the same Dart API, so a Basic app and its Pro version share the same code.
The only differences are `lib/face_sdk.dart`, which exports the plugin, and the Quickstart's attribute step.

**Face Demo:** enroll faces from the camera or the gallery, identify from a photo or the live
camera, and browse or delete enrolled faces.

The Face Demo live camera has two modes. **Stop on match** (the default) stops as soon as a
live, enrolled person is recognized and shows the camera face next to the enrolled photo, with
the match score, liveness and sharpness. **Real-time** keeps identifying every frame. Each
frame is identified on its own, so a person is recognized from the first frame that matches.
Every screen shows the face's liveness and sharpness.

The Pro app also shows face attributes on the enroll, identify and live camera screens in Face
Demo.

## SDK editions

| | Face SDK (Basic) | Face SDK Pro |
| --- | :---: | :---: |
| Face detection with bounding boxes | ✓ | ✓ |
| Face sharpness score (OFIQ, 0–100) | ✓ | ✓ |
| Passive liveness (anti-spoofing) score | ✓ | ✓ |
| Face templates and 1:1 verification | ✓ | ✓ |
| Face attributes: head pose (yaw, pitch, roll), estimated age, gender, mask, glasses, eye state, facial expression | — | ✓ |
| Sample app | `face_demo` | `face_demo_pro` |

There is no separate call for 1:N identification. Compare a template with each stored
template using `FaceTemplate.verify`, then keep the highest scores. Face Demo shows how.

## Requirements

- Flutter 3.50 or later
- Android: Android 7.0 (API 24) or later, on ARM devices and on x86 and x86_64 emulators
- iOS: Xcode 15 or later, and an iPhone or iPad with iOS 16 or later, or the iOS Simulator on an Apple silicon Mac

## Build and run

Open an app's folder and run it:

```sh
cd face_demo_pro                # or face_demo
flutter run
```

**Android** needs nothing else.

**iOS** needs signing, once per app. Open `ios/Runner.xcworkspace` in Xcode, select the
**Runner** target, open **Signing & Capabilities**, and:

- Set **Team** to your Apple developer team.
- Add a suffix of your own to the **Bundle Identifier**, such as
  `ai.qazsmartvision.facedemo.acme`. A bundle identifier can belong to only one team, so the
  samples need their own. The included iOS sample licenses cover the identifiers below with any
  suffix.

To build from Xcode instead of `flutter run`, first run `flutter build ios --config-only` in
the app's folder, and again after each `flutter pub get`. It sets up Flutter's generated Swift
package for iOS 16, which the SDK needs; without it, Xcode reports that the package product
"requires minimum platform version 16.0".

| App folder | Edition | Android application ID | iOS bundle identifier |
| --- | --- | --- | --- |
| `face_demo` | Face SDK | `ai.qazsmartvision.facedemo` | `ai.qazsmartvision.facedemo` + your suffix |
| `face_demo_pro` | Face SDK Pro | `ai.qazsmartvision.facedemo.pro` | `ai.qazsmartvision.facedemo.pro` + your suffix |

## Using the SDK in your app

### 1. Add the plugin

Copy the plugin for your edition into your project and add it to `pubspec.yaml`:

```yaml
dependencies:
  qsvface_pro:              # Face SDK Pro; for Face SDK use qsvface
    path: qsvface_pro
```

That's all the plugin needs. The SDK comes with it, on both platforms. Like any app, also set:

- **iOS:** the deployment target to iOS 16 or later (**Runner** target, **General**), and
  `NSCameraUsageDescription` and `NSPhotoLibraryUsageDescription` in `Info.plist` if you use
  the camera or the photo library.
- **Android:** the `CAMERA` permission in `AndroidManifest.xml` if you use the camera.

### 2. Call the SDK

Create one `QsvFace` and reuse it. Creating it checks the license and loads the models, which
takes a few hundred milliseconds. Every call runs on a background thread, so the UI stays
responsive.

```dart
import 'package:qsvface_pro/qsvface_pro.dart';   // or qsvface/qsvface.dart

final qsv = await QsvFace.create(license);              // throws FaceException

final image = await FaceImage.fromFile(path);           // applies EXIF orientation
final faces = await qsv.detect(image);                  // largest face first
final face = faces.first;
final sharpness = face.sharpness;                       // 0..100, higher is sharper

final liveness = await qsv.checkLiveness(image, face);
final live = liveness.score >= 0.5;                     // your threshold

final template = await qsv.extractTemplate(image, face);
final score = FaceTemplate.verify(template, enrolledTemplate);
final samePerson = score >= 0.80;                       // your threshold

// Face SDK Pro only
final attributes = await qsv.analyzeAttributes(image, face);
final yaw = attributes.yaw;                             // degrees
final age = attributes.ageYears.round();

await image.dispose();                                  // images live on the native side
```

- **Images.** `FaceImage.fromFile` and `FaceImage.fromBytes` decode a photo and apply its
  orientation. `FaceImage.fromCameraFrame` wraps a frame from the `camera` package; it expects
  the rotation and mirroring that make the frame upright and unmirrored (see
  `face_demo/lib/camera_frames.dart`). Call `dispose()` when you're done with an image.
- **Scores.** The SDK returns scores, and your app chooses the thresholds. The samples use 0.5
  for liveness and 0.80 for a match (`config.dart` in Face Demo).
- **Sharpness.** `Face.sharpness` is 0 to 100, higher is sharper. It measures blur only, not
  pose, lighting or occlusion.
- **Storing templates.** Save `template.bytes` and load it with `FaceTemplate.fromBytes`. Face
  Demo stores enrolled faces this way in `face_store.dart`.

### Face attributes (Pro only)

| Property | Meaning |
| --- | --- |
| `yaw`, `pitch`, `roll` | Head pose in degrees. `yaw` is positive when the face turns toward the image's right, `pitch` when looking up, `roll` when tilted counterclockwise in the image. |
| `ageYears` | Estimated age in years |
| `gender`, `femaleScore` | `Gender.female` or `Gender.male`, decided at a 0.5 threshold, and the score behind it |
| `hasMask`, `maskScore` | Whether the person wears a face mask |
| `hasGlasses`, `glassesScore` | Whether the person wears glasses |
| `isImageLeftEyeOpen`, `isImageRightEyeOpen` and closure scores | Eye state. Left and right refer to the input image, not the person. |
| `emotion`, `emotionScore()` | Most likely expression: angry, disgusted, scared, happy, neutral, sad or surprised, and the score for each |

## Licenses

The SDK needs a license to run. Pass it to `QsvFace.create` as a string that starts with
`QSVL1.`. Each license covers one SDK edition (Face SDK or Face SDK Pro), one platform, and
one or more application IDs (Android) or bundle identifiers (iOS). The sample apps include
development licenses, so they run as soon as you build them, but those licenses don't unlock
your own app.

### Get a license

Licenses are per platform. If you ship on both Android and iOS, get one license for each.

**Free 30-day trial (self-service).** Sign up at [lic.qazsmartvision.com](https://lic.qazsmartvision.com/)
with your company name and work email. The sign-in code arrives by email. Then:

1. Choose **Face SDK** or **Face SDK Pro**, and **Android** or **iOS**.
2. Enter your application ID or bundle identifier, for example `com.yourcompany.yourapp`. You
   can enter several, one per line or separated by commas, or a prefix ending in `.*` to cover
   every ID under it.
3. Click **Generate trial license**. The key appears in a dialog. Copy it, and it stays under
   **License history**. Download the `.txt` file if you prefer.

Android application IDs use only letters, digits and underscores, and each part starts with a
letter, so a hyphen is rejected. iOS bundle identifiers use letters, digits, hyphens and dots,
and must not contain underscores. Use the identifiers from your project's Android
`applicationId` and iOS bundle identifier.

**Perpetual license (paid).** For a license with no expiry date, or for longer terms, email
[info@qazsmartvision.com](mailto:info@qazsmartvision.com) with your company, the platforms you need,
and your application IDs. Our team issues the license after payment.

If the license check fails, `QsvFace.create` throws a `FaceException`, and its `code` tells you why:

| `FaceException.code` | Cause |
| --- | --- |
| `licenseInvalid` | The license is missing or malformed, is for another platform, or doesn't cover this SDK edition. |
| `licenseAppMismatch` | The license doesn't cover this app's application ID or bundle identifier. |
| `licenseExpired` | The license has expired. |

## Support

Questions about the SDK, licenses or the samples: [info@qazsmartvision.com](mailto:info@qazsmartvision.com).
