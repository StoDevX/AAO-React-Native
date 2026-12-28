# Expo's own modules that hold nothing but Swift, each compiled by itself. Its
# podspec gives the files; the package's version comes from pnpm-lock.yaml.
{
  lib,
  jq,
  npm-package,
  podspec,
  swift-module,
}:
let
  build =
    name: npm:
    let
      spec = podspec {
        inherit name npm;
        podspec = "ios/${name}.podspec";
      };
    in
    swift-module {
      inherit name;
      src = "${npm-package npm}/ios";
      sources = "${lib.getExe jq} -r '[.parts[].sources[] | select(endswith(\".swift\"))] | unique[]' ${spec}";
      installed = "$(realpath -e node_modules/${npm} || realpath -e node_modules/.pnpm/node_modules/${npm})/ios";
      ios = "16.4";
      implicitImports = [ "UIKit" ];
    };
in
lib.mapAttrs build {
  ExpoAsset = "expo-asset";
  ExpoCalendar = "expo-calendar";
  ExpoClipboard = "expo-clipboard";
  ExpoCrypto = "expo-crypto";
  ExpoDevice = "expo-device";
  ExpoDomWebView = "@expo/dom-webview";
  ExpoGlassEffect = "expo-glass-effect";
  ExpoImagePicker = "expo-image-picker";
  ExpoKeepAwake = "expo-keep-awake";
  ExpoLinking = "expo-linking";
  ExpoLocalization = "expo-localization";
  ExpoMailComposer = "expo-mail-composer";
  ExpoNotifications = "expo-notifications";
  ExpoSymbols = "expo-symbols";
  ExpoWebBrowser = "expo-web-browser";
}
