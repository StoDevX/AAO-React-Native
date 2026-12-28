.tap do |spec|
  # Added by nix/ios/project.nix: Nix compiled this module, so CocoaPods links
  # that library and keeps only the headers, and the app finds its Swift
  # interface in swift-modules/. With nothing at all to compile CocoaPods would
  # leave the pod out, hence the empty file.
  spec.source_files = Array(spec.attributes_hash['source_files']) + ['Empty.cxx']
  spec.exclude_files = Array(spec.attributes_hash['exclude_files']) + ['**/*.{c,cc,cpp,m,mm,swift}']
  spec.vendored_libraries = "lib#{spec.name}Nix.a"
  # CocoaPods offers a pod's headers to Swift if it has Swift of its own, or asks.
  spec.pod_target_xcconfig = (spec.attributes_hash['pod_target_xcconfig'] || {}).merge('DEFINES_MODULE' => 'YES')
  spec.user_target_xcconfig = (spec.attributes_hash['user_target_xcconfig'] || {}).merge(
    'SWIFT_INCLUDE_PATHS' => '$(inherited) "${PODS_ROOT}/../../swift-modules"'
  )
end
