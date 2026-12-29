# The modules Expo publishes ready made, which CocoaPods has the app embed as
# frameworks, compiled from their npm packages instead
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
