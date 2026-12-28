# Expo's own modules, each compiled by itself. The first few hold a little
# Objective-C, which their Swift uses; the rest hold nothing but Swift. A
# module's podspec gives the files; its version comes from pnpm-lock.yaml.
{
  lib,
  jq,
  npm-package,
  pod-screens,
  podspec,
  swift-module,
}:
let
  # The pods that some of them import
  pods.ExpoRouter = [ pod-screens ];

  build =
    mixed: name: npm:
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
      pods = pods.${name} or [ ];
      spec = if mixed then spec else null;
    };
in
lib.mapAttrs (build true) {
  ExpoApplication = "expo-application";
  ExpoAudio = "expo-audio";
  ExpoUI = "@expo/ui";
}
// lib.mapAttrs (build false) {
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
  ExpoRouter = "expo-router";
  ExpoSymbols = "expo-symbols";
  ExpoWebBrowser = "expo-web-browser";
}
