# The prebuilt frameworks `pod install` would download, as the variables that
# hand it local copies instead. Every other pod comes from node_modules.
#
# The versions follow pnpm-lock.yaml: react-native's own, the Hermes that
# react-native names in sdks/hermes-engine/version.properties, and the
# sentry-cocoa that @sentry/react-native names in its podspec. After any of
# them moves, run `mise run update-nix`.
{
  lib,
  fetchurl,
  runCommand,
  unzip,
}:
let
  pins = (lib.importJSON ../pins.json).downloads;
  fetch =
    name: url:
    fetchurl {
      url = url pins.${name}.version;
      inherit (pins.${name}) hash;
    };

  maven = "https://repo.reactnative.dev/maven2/com/facebook";
  artifacts =
    version: "${maven}/react/react-native-artifacts/${version}/react-native-artifacts-${version}";
  sentry = pins.sentry-cocoa.version;
in
{
  RCT_TESTONLY_RNCORE_TARBALL_PATH = fetch "react-native" (
    version: "${artifacts version}-reactnative-core-debug.tar.gz"
  );
  RCT_USE_LOCAL_RN_DEP = fetch "react-native-dependencies" (
    version: "${artifacts version}-reactnative-dependencies-debug.tar.gz"
  );
  HERMES_ENGINE_TARBALL_PATH = fetch "hermes" (
    version: "${maven}/hermes/hermes-ios/${version}/hermes-ios-${version}-hermes-ios-debug.tar.gz"
  );
  SENTRY_XCFRAMEWORK_CACHE_DIR =
    runCommand "sentry-xcframeworks"
      {
        nativeBuildInputs = [ unzip ];
        passthru.version = sentry;
      }
      ''
        mkdir -p $out/${sentry}
        unzip -q ${
          fetch "sentry-cocoa" (
            version:
            "https://github.com/getsentry/sentry-cocoa/releases/download/${version}/Sentry.xcframework.zip"
          )
        } -d $out/${sentry}
      '';
}
