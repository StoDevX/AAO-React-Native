# Other people's modules that mix Swift with Objective-C, each compiled by
# itself. A module's podspec gives the files; its version comes from
# pnpm-lock.yaml.
{
  lib,
  jq,
  npm-package,
  pod-downloads,
  podspec,
  runCommand,
  swift-module,
}:
let
  simulator = "ios-arm64_x86_64-simulator";
  sentry = pod-downloads.SENTRY_XCFRAMEWORK_CACHE_DIR;
  # The rest of it, for Apple's other systems, is nine tenths of the size.
  sentry-framework = runCommand "sentry-framework" { } ''
    mkdir -p $out/Sentry.xcframework
    cp -r ${sentry}/${sentry.version}/Sentry.xcframework/${simulator} $out/Sentry.xcframework/
  '';
in
lib.mapAttrs
  (
    name:
    {
      npm,
      generate,
      frameworks,
      environment ? { },
    }:
    let
      package = npm-package npm;
      spec = podspec { inherit name npm environment; };
    in
    swift-module {
      inherit name spec;
      src = package;
      sources = "${lib.getExe jq} -r '[.parts[].sources[] | select(endswith(\".swift\"))] | unique[]' ${spec}";
      installed = "$(realpath -e node_modules/${npm} || realpath -e node_modules/.pnpm/node_modules/${npm})";
      ios = "16.4";
      generate = generate // {
        inherit package;
      };
      frameworks = map (framework: "${framework}/${simulator}") (frameworks package);
    }
  )
  {
    AsyncStorage = {
      npm = "@react-native-async-storage/async-storage";
      generate = {
        library = "AsyncStorageSpec";
        sources = "src";
      };
      frameworks = package: [ "${package}/apple-frameworks/SharedAsyncStorage.xcframework" ];
    };
    RNSentry = {
      npm = "@sentry/react-native";
      generate = {
        library = "RNSentrySpec";
        sources = "src";
      };
      # Its podspec fetches Sentry unless it finds it here.
      environment = {
        inherit (pod-downloads) SENTRY_XCFRAMEWORK_CACHE_DIR;
      };
      frameworks = _: [ "${sentry-framework}/Sentry.xcframework" ];
    };
  }
