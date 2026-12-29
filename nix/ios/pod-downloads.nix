# The prebuilt frameworks `pod install` would download, as the variables that
# hand it local copies instead. Every other pod comes from node_modules.
#
# The versions follow pnpm-lock.yaml: react-native's own, the Hermes that
# react-native names in sdks/hermes-engine/version.properties, and the
# sentry-cocoa that @sentry/react-native names in scripts/sentry_utils.rb.
{
  fetchurl,
  runCommand,
  unzip,
}:
let
  reactNative = "0.88.2";
  hermes = "260318099.0.5";
  sentry = "9.30.1";

  maven = "https://repo.reactnative.dev/maven2/com/facebook";
  artifacts = "${maven}/react/react-native-artifacts/${reactNative}/react-native-artifacts-${reactNative}";

  sentryZip = fetchurl {
    url = "https://github.com/getsentry/sentry-cocoa/releases/download/${sentry}/Sentry.xcframework.zip";
    hash = "sha256-v2vCMIufHRHMDVrVoyTb4wCvo3yDkYCey23TdY+nKOI=";
  };
in
{
  RCT_TESTONLY_RNCORE_TARBALL_PATH = fetchurl {
    url = "${artifacts}-reactnative-core-debug.tar.gz";
    hash = "sha256-LWXtvVKY362GufR+FJ3DdWDsZVWVJ4su/ujZ5kCxALc=";
  };
  RCT_USE_LOCAL_RN_DEP = fetchurl {
    url = "${artifacts}-reactnative-dependencies-debug.tar.gz";
    hash = "sha256-M33t3Rar8qlpjgyWFnELVdXAltpadN/BbvZcy6MKTVA=";
  };
  HERMES_ENGINE_TARBALL_PATH = fetchurl {
    url = "${maven}/hermes/hermes-ios/${hermes}/hermes-ios-${hermes}-hermes-ios-debug.tar.gz";
    hash = "sha256-ySwUemaOM0mwQfJ+RXhZ6A1QUS3Aqk2SQZh7TGRnViU=";
  };
  SENTRY_XCFRAMEWORK_CACHE_DIR = runCommand "sentry-xcframeworks" { nativeBuildInputs = [ unzip ]; passthru.version = sentry; } ''
    mkdir -p $out/${sentry}
    unzip -q ${sentryZip} -d $out/${sentry}
  '';
}
