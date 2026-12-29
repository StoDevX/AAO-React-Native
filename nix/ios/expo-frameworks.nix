# The modules Expo publishes ready made, which CocoaPods has the app embed as
# frameworks, compiled from their npm packages instead
#
# To use the ones Expo publishes again, should an update break these, change
# both of these files. Expo's cannot be mixed with ours: they are compiled
# against each other.
#
# 1. In app-frameworks.nix, take sd-web-image and expo-frameworks out of
#    `compiled`. The app then embeds what CocoaPods found in the npm packages.
# 2. In pods/expo-core.nix, unpack Expo's core, which every module is compiled
#    against, in place of compiling it:
#
#      { npm-package, runCommand }:
#      runCommand "expo-core" { } ''
#        mkdir $out
#        for name in ExpoModulesCore ExpoModulesWorklets; do
#          tar xzf ${npm-package "expo-modules-core"}/prebuilds/output/debug/xcframeworks/$name.tar.gz
#          cp -r $name.xcframework/ios-arm64_x86_64-simulator/$name.framework $out/
#        done
#      ''
#
# This file, sd-web-image.nix and framework.nix are then unused. Keep
# expo-modules-jsi.nix: Expo ships only the headers of that one.
{
  expo-core,
  expo-module,
  framework,
  npm-package,
  sd-web-image,
}:
{
  ExpoFont = framework {
    module = expo-module {
      name = "ExpoFont";
      npm = "expo-font";
      mixed = false;
    };
    links = [ expo-core ];
  };
  ExpoFileSystem = framework {
    module = expo-module {
      name = "ExpoFileSystem";
      npm = "expo-file-system";
    };
    links = [ expo-core ];
    resources = [ "${npm-package "expo-file-system"}/ios/PrivacyInfo.xcprivacy" ];
  };
  ExpoImageManipulator = framework {
    module = expo-module {
      name = "ExpoImageManipulator";
      npm = "expo-image-manipulator";
      mixed = false;
      options.frameworks = [ sd-web-image ];
    };
    links = [
      expo-core
      sd-web-image
    ];
  };
}
