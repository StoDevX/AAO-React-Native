.tap do |spec|
  # Added by nix/ios/project.nix: Nix compiled this module, so CocoaPods links
  # that library, and the app finds its Swift interface in swift-modules/. With
  # nothing at all to compile CocoaPods would leave the pod out, hence the empty
  # file.
  spec.source_files = 'Empty.cxx'
  spec.vendored_libraries = "lib#{spec.name}Nix.a"
  spec.user_target_xcconfig = { 'SWIFT_INCLUDE_PATHS' => '$(inherited) "${PODS_ROOT}/../../swift-modules"' }
end
