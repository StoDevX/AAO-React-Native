# The app's own Swift, with the list of modules Expo generates for it, and the
# lists of modules and views that React Native does.
{
  lib,
  runCommand,
  app-frameworks,
  expo-modules,
  native-packages,
  pod-screens,
  other-modules,
  app-sources,
  react-native-prebuilt,
  swift-compiler,
  compiler-env,
  swift-module,
  swift-modules,
  simulator-sdk,
}:
let
  generated = "${app-sources}/build/generated/ios";
  sdk = "${simulator-sdk}/.swiftpm/swift-sdks/darwin.artifactbundle/Developer/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator.sdk";

  modules = lib.filter lib.isDerivation (
    lib.concatMap lib.attrValues [
      swift-modules
      expo-modules
      other-modules
    ]
  );

  # React Native's lists, as a pod: ReactAppDependencyProvider hands over what
  # is in ReactCodegen.
  provider = {
    podName = "ReactAppDependencyProvider";
    headers = runCommand "headers-react-app-dependency-provider" { } ''
      mkdir -p $out/pods/ReactAppDependencyProvider $out/pods/ReactCodegen
      ln -s ${generated}/ReactAppDependencyProvider/*.h $out/pods/ReactAppDependencyProvider/
      ln -s ${generated}/ReactCodegen/*.h $out/pods/ReactCodegen/
      echo '#import <ReactAppDependencyProvider/RCTAppDependencyProvider.h>' >$out/public.h
    '';
  };
  providerObjects =
    runCommand "react-app-dependency-provider" { nativeBuildInputs = [ compiler-env ]; }
      ''
        export HOME="$TMPDIR"
        mkdir $out
        for file in ${generated}/ReactAppDependencyProvider/*.mm ${generated}/ReactCodegen/*.mm; do
          compiler-env ${swift-compiler}/usr/bin/clang -target arm64-apple-ios15.1-simulator -isysroot ${sdk} \
            -std=c++20 -stdlib=libc++ -O0 -g -w -DDEBUG=1 -DCOCOAPODS=1 -DRCT_REMOVE_LEGACY_ARCH=1 \
            -fobjc-arc -fobjc-abi-version=2 -fobjc-legacy-dispatch -DOBJC_OLD_DISPATCH_PROTOTYPES=0 \
            -include ${sdk}/System/Library/Frameworks/UIKit.framework/Headers/UIKit.h \
            -I${provider.headers}/pods -I${react-native-prebuilt}/headers -I${react-native-prebuilt}/dependency-headers \
            -F${react-native-prebuilt} -c "$file" -o "$out/$(basename "$file").o"
        done
      '';
in
swift-module {
  name = "AllAboutAnything";
  src = app-sources;
  sources = "find AllAboutAnything AppIntents 'Pods/Target Support Files/Pods-AllAboutAnything' -name '*.swift' | sort";
  installed = null;
  # As app.config.ts has it
  ios = "27.0";
  frameworks = [ app-frameworks ];
  # Those that the modules import, and with them the app
  pods = [
    pod-screens
    provider
  ]
  ++ lib.concatMap (module: module.pod) modules;
  uses = modules ++ native-packages;
  # What Xcode gathers for the list of App Intents (see app-intents.nix)
  constantsOf = [
    "AppIntent"
    "EntityQuery"
    "AppEntity"
    "TransientAppEntity"
    "AppEnum"
    "AppShortcutProviding"
    "AppShortcutsProvider"
    "AnyResolverProviding"
    "AppIntentsPackage"
    "AppUnionValue"
    "DynamicOptionsProvider"
    "IndexedEntity"
    "_IntentValueRepresentable"
    "_AssistantIntentsProvider"
    "AssistantSchemaIntent"
    "AssistantSchemaEntity"
    "AssistantSchemaEnum"
    "_GenerativeFunctionExtractable"
    "IntentValueQuery"
    "Resolver"
  ];
}
// {
  inherit providerObjects;
}
