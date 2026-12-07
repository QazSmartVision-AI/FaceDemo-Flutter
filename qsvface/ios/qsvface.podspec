# CocoaPods support (Flutter uses Swift Package Manager by default: see qsvface/Package.swift).
Pod::Spec.new do |s|
  s.name             = 'qsvface'
  s.version          = '1.0.0'
  s.summary          = 'Face SDK for Flutter: face detection, liveness and face recognition on the device.'
  s.homepage         = 'https://qazsmartvision.com/face-sdk'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'QazSmartVision.AI' => 'info@qazsmartvision.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'qsvface/Sources/qsvface/**/*.swift'
  s.resource_bundles = { 'qsvface_privacy' => ['qsvface/Sources/qsvface/PrivacyInfo.xcprivacy'] }
  s.vendored_frameworks = 'qsvface/Frameworks/QSVFace.xcframework'
  s.dependency 'Flutter'
  s.platform = :ios, '16.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version = '5.0'
end
