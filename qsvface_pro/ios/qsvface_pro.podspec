# CocoaPods support (Flutter uses Swift Package Manager by default: see qsvface_pro/Package.swift).
Pod::Spec.new do |s|
  s.name             = 'qsvface_pro'
  s.version          = '1.0.0'
  s.summary          = 'Face SDK Pro for Flutter: face detection, liveness and face recognition on the device.'
  s.homepage         = 'https://qazsmartvision.com/face-sdk'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'QazSmartVision.AI' => 'info@qazsmartvision.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'qsvface_pro/Sources/qsvface_pro/**/*.swift'
  s.resource_bundles = { 'qsvface_pro_privacy' => ['qsvface_pro/Sources/qsvface_pro/PrivacyInfo.xcprivacy'] }
  s.vendored_frameworks = 'qsvface_pro/Frameworks/QSVFacePro.xcframework'
  s.dependency 'Flutter'
  s.platform = :ios, '16.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version = '5.0'
end
