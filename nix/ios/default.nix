# The toolchain that builds the iOS app on Linux, from x86sim's release and the
# sources it pins (tools/dev/pins.toml inside it).
{
  pkgs,
  nix2container,
  xcode-xip,
  xcode-version,
}:
pkgs.lib.makeScope pkgs.newScope (self: {
  inherit nix2container xcode-xip xcode-version;

  # The app to build, as APP_VARIANT names it
  variant = "aao";

  x86sim-appimage = pkgs.fetchurl {
    url = "https://github.com/x86sim/x86sim/releases/download/v0.21.0/x86sim-0.21.0-x86_64.AppImage";
    hash = "sha256-dXuU2r43XhiuhJBKatV9gjswH6bvRotYiehy5BDTqL4=";
  };
  x86sim = pkgs.appimageTools.extract {
    pname = "x86sim";
    version = "0.21.0";
    src = self.x86sim-appimage;
  };
  x86sim-cli = self.callPackage ./x86sim-cli.nix { };

  swift = self.callPackage ./swift.nix { };
  swift-env = self.callPackage ./swift-env.nix { };
  # What x86sim itself runs in: the same, with the tools its commands call.
  x86sim-env = self.callPackage ./swift-env.nix {
    name = "x86sim-env";
    extraPackages = pkgs: [
      pkgs.python3
      pkgs.rsync
      pkgs.file
      pkgs.jq
      pkgs.unzip
      pkgs.zip
      pkgs.which
      pkgs.procps
      pkgs.iproute2
      pkgs.util-linux
      pkgs.libx11
      pkgs.libxrandr
      pkgs.libxext
      # For asset catalogs holding SVG, PDF and HEIC images
      pkgs.librsvg
      pkgs.poppler-utils
      pkgs.libheif
    ];
  };
  swift-dependencies = self.callPackage ./swift-dependencies.nix { };
  swiftPackage = self.callPackage ./swift-package.nix { };
  xtool = self.callPackage ./xtool.nix { };
  macros = self.callPackage ./macros.nix { };
  actool = self.callPackage ./actool.nix { };
  expo-macros = self.callPackage ./expo-macros.nix { };
  toolchain = self.callPackage ./toolchain.nix { };
  simulator-sdk = self.callPackage ./simulator-sdk.nix { };
  # What compiles and links the app itself. The full Swift, above, makes tools.
  swift-compiler = self.callPackage ./swift-compiler.nix { };
  compiler-env = self.callPackage ./swift-env.nix {
    name = "compiler-env";
    swift = self.swift-compiler;
    # What the compiler and CocoaPods' Ruby link to
    onlyLibraries = pkgs: [
      pkgs.curl
      pkgs.libuuid
      pkgs.libxml2
      pkgs.sqlite
      pkgs.zlib
      pkgs.zstd
    ];
  };
  ios-env = self.callPackage ./ios-env.nix { };
  image = self.callPackage ./image.nix { };
  app-packages = self.callPackage ./app-packages.nix { };
  npm-packages = self.callPackage ./npm-packages.nix { };
  project = self.callPackage ./project.nix { };
  react-native-prebuilt = self.callPackage ./pods/react-native-prebuilt.nix { };
  codegen = self.callPackage ./pods/codegen.nix { };
  generated-objects = self.callPackage ./pods/generated.nix { };
  npm-package = self.callPackage ./pods/npm-package.nix { };
  podspec = self.callPackage ./pods/podspec.nix { };
  pod-headers = self.callPackage ./pods/headers.nix { };
  pod = self.callPackage ./pods/pod.nix { };
  # Each needs only an entry here; the project and the app read the list.
  native-pods = [
    self.pod-screens
    self.pod-markdown
    self.pod-worklets
    self.pod-reanimated
    self.pod-maplibre
    self.pod-gesture-handler
    self.pod-safe-area-context
    self.pod-webview
    self.pod-netinfo
    self.pod-masked-view
    self.pod-zeroconf
    self.pod-keychain
    self.pod-restart
    self.pod-change-icon
    self.pod-worklets-adapter
  ];
  pod-screens = self.pod {
    name = "RNScreens";
    npm = "react-native-screens";
    generate = {
      library = "rnscreens";
      sources = "src/fabric";
    };
    environment.RNS_GAMMA_ENABLED = "1";
    sharedObjCxx = [
      "React/RCTViewComponentView.h"
      "react/renderer/components/rnscreens/ComponentDescriptors.h"
      "react/renderer/components/rnscreens/RCTComponentViewHelpers.h"
    ];
    sharedCxx = [ "react/renderer/components/rnscreens/ComponentDescriptors.h" ];
  };
  pod-worklets = self.pod {
    name = "RNWorklets";
    npm = "react-native-worklets";
    generate = {
      library = "rnworklets";
      sources = "src/specs";
    };
    sharedObjCxx = [ "React/RCTBridgeModule.h" ];
    sharedCxx = [ "jsi/jsi.h" ];
  };
  pod-reanimated = self.pod {
    name = "RNReanimated";
    npm = "react-native-reanimated";
    npmDependencies = [
      "react-native-worklets"
    ];
    generate = {
      library = "rnreanimated";
      sources = "src/specs";
    };
    uses = [ self.pod-worklets ];
    sharedObjCxx = [ "react/renderer/uimanager/UIManager.h" ];
    sharedCxx = [ "react/renderer/uimanager/UIManager.h" ];
  };
  app-binaries = self.callPackage ./pods/app-binaries.nix { };
  framework = self.callPackage ./pods/framework.nix { };
  framework-info = self.callPackage ./pods/framework-info.nix { };
  sd-web-image = self.callPackage ./pods/sd-web-image.nix { };
  expo-core = self.callPackage ./pods/expo-core.nix { };
  expo-modules-jsi = self.callPackage ./pods/expo-modules-jsi.nix { };
  maplibre-framework = self.callPackage ./pods/maplibre-framework.nix { };
  pod-maplibre = self.pod {
    name = "MapLibreReactNative";
    npm = "@maplibre/maplibre-react-native";
    generate = {
      library = "MapLibreReactNativeSpec";
      sources = "src";
    };
    frameworks = [ self.maplibre-framework ];
    modules = true;
    sharedObjCxx = [
      "MapLibre/MapLibre.h"
      "React/RCTViewComponentView.h"
      "react/renderer/components/MapLibreReactNativeSpec/ComponentDescriptors.h"
      "react/renderer/components/MapLibreReactNativeSpec/RCTComponentViewHelpers.h"
    ];
  };
  pod-gesture-handler = self.pod {
    name = "RNGestureHandler";
    npm = "react-native-gesture-handler";
    npmDependencies = [ "react-native-worklets" ];
    generate = {
      library = "rngesturehandler_codegen";
      sources = "src/specs";
    };
    uses = [ self.pod-worklets ];
    sharedObjCxx = [ "React/RCTViewComponentView.h" ];
  };
  pod-safe-area-context = self.pod {
    name = "react-native-safe-area-context";
    npm = "react-native-safe-area-context";
    generate = {
      library = "safeareacontext";
      sources = "src/specs";
    };
    sharedObjCxx = [ "React/RCTViewComponentView.h" ];
    sharedCxx = [ "react/renderer/core/ConcreteComponentDescriptor.h" ];
  };
  pod-markdown = self.pod {
    name = "ReactNativeEnrichedMarkdown";
    npm = "react-native-enriched-markdown";
    generate = {
      library = "EnrichedMarkdownTextSpec";
      sources = "src";
    };
    sharedObjCxx = [
      "React/RCTViewComponentView.h"
      "react/renderer/components/EnrichedMarkdownTextSpec/ComponentDescriptors.h"
      "react/renderer/components/EnrichedMarkdownTextSpec/RCTComponentViewHelpers.h"
    ];
  };
  pod-webview = self.pod {
    name = "react-native-webview";
    npm = "react-native-webview";
    generate = {
      library = "RNCWebViewSpec";
      sources = "src";
    };
  };
  pod-netinfo = self.pod {
    name = "react-native-netinfo";
    npm = "@react-native-community/netinfo";
    generate = {
      library = "RNCNetInfoSpec";
      sources = "src/internal";
    };
  };
  pod-masked-view = self.pod {
    name = "RNCMaskedView";
    npm = "@react-native-masked-view/masked-view";
  };
  pod-zeroconf = self.pod {
    name = "react-native-zeroconf";
    npm = "react-native-zeroconf";
  };
  pod-keychain = self.pod {
    name = "RNKeychain";
    npm = "react-native-keychain";
    generate = {
      library = "RNKeychainSpec";
      sources = "src";
    };
  };
  pod-restart = self.pod {
    name = "RestartNewArch";
    npm = "react-native-restart-newarch";
    generate = {
      library = "RNRestartSpec";
      sources = "src";
    };
  };
  pod-change-icon = self.pod {
    name = "react-native-change-icon";
    npm = "react-native-change-icon";
    generate = {
      library = "RNChangeIconSpec";
      sources = ".";
    };
  };
  pod-worklets-adapter = self.pod {
    name = "ExpoModulesWorkletsAdapter";
    npm = "expo-modules-core";
    npmDependencies = [ "react-native-worklets" ];
    uses = [ self.pod-worklets ];
    frameworks = [ self.expo-core ];
    includes = [ "${self.expo-modules-jsi}/include/Headers" ];
  };
  prebuilt-package = self.callPackage ./packages/prebuilt.nix { };
  package-resources = self.callPackage ./packages/resources.nix { };
  # Likewise for Swift packages.
  native-packages = [
    self.package-debug-swift
    self.package-kickstart
  ];
  package-debug-swift = self.prebuilt-package {
    package = "DebugSwift";
    modules = [
      {
        name = "DebugSwift";
        path = "DebugSwift";
      }
    ];
    resources = "DebugSwift/Resources";
  };
  package-kickstart = self.prebuilt-package {
    package = "KickstartSDK";
    product = "KickstartSignal";
    modules = [
      {
        name = "KickstartShared";
        path = "Sources/KickstartShared";
      }
      {
        name = "KickstartSignal";
        path = "Sources/KickstartSignal";
      }
    ];
    resources = "Sources/KickstartSignal/Resources";
  };
  swift-module = self.callPackage ./pods/swift-module.nix { };
  expo-module = self.callPackage ./expo-module.nix { };
  expo-frameworks = pkgs.lib.recurseIntoAttrs (self.callPackage ./expo-frameworks.nix { });
  expo-modules = pkgs.lib.recurseIntoAttrs (self.callPackage ./expo-modules.nix { });
  other-modules = pkgs.lib.recurseIntoAttrs (self.callPackage ./other-modules.nix { });
  # The app's own, by module name
  swift-modules = pkgs.lib.recurseIntoAttrs (self.callPackage ./swift-modules.nix { });
  app = self.callPackage ./app.nix { };
  app-code = self.callPackage ./app-code.nix { };
  app-intents = self.callPackage ./app-intents.nix { };
  app-frameworks = self.callPackage ./app-frameworks.nix { };
  app-resources = self.callPackage ./app-resources.nix { };
  app-sources = self.callPackage ./app-sources.nix { };
  launch-screen = self.callPackage ./launch-screen.nix { };
  icons = self.callPackage ./icons.nix { };
  uitests = self.callPackage ./uitests.nix { };
  javascript = self.callPackage ./javascript.nix { };
  simulator-app = self.callPackage ./simulator-app.nix { };
  run-uitests = self.callPackage ./run-uitests.nix { };
  # The same for an app built elsewhere, which $UITEST_APP names
  run-uitests-on = self.run-uitests.override { simulator-app = null; };
  pod-downloads = import ./pod-downloads.nix {
    inherit (pkgs)
      lib
      fetchurl
      runCommand
      unzip
      ;
  };
  cocoapods = self.callPackage ./cocoapods.nix { };
  iphone-python = self.callPackage ./iphone-python.nix { };

  inherit (self.callPackage ./downloads.nix { })
    rcodesign
    ipsw
    sweetpad
    portable-ruby
    swift-frontend
    ;
})
