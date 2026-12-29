# Expo's own modules, each compiled by itself. The first few hold some C or
# Objective-C, which their Swift uses; the rest hold nothing but Swift. A
# module's podspec gives the files; its version comes from pnpm-lock.yaml.
{
  lib,
  jq,
  npm-package,
  runCommand,
  pod-screens,
  podspec,
  swift-module,
}:
let
  # The pods that some of them import
  pods.ExpoRouter = [ pod-screens ];

  # Where a podspec is, when it is not in ios/
  folders.Expo = "";
  folders.ExpoLogBox = "";

  # What a podspec copies in beside it as it loads
  sources.ExpoSQLite =
    package:
    runCommand "expo-sqlite-sources" { } ''
      cp -r ${package}/ios $out
      chmod u+w $out
      cp ${package}/vendor/sqlite3/sqlite3.{c,h} $out/
      # Expo renames SQLite's functions, as AsyncStorage brings a copy of its own,
      # but not its three variables.
      sed -E -i "s/\bsqlite3_(version|temp_directory|data_directory)\b/exsqlite3_\1/g" $out/sqlite3.{c,h}
    '';

  build =
    mixed: name: npm:
    let
      folder = folders.${name} or "/ios";
      spec = podspec {
        inherit name npm;
        podspec = "${lib.removePrefix "/" "${folder}/${name}.podspec"}";
      };
    in
    swift-module {
      inherit name;
      src = (sources.${name} or (package: "${package}${folder}")) (npm-package npm);
      sources = "${lib.getExe jq} -r '[.parts[].sources[] | select(endswith(\".swift\"))] | unique[]' ${spec}";
      installed = "$(realpath -e node_modules/${npm} || realpath -e node_modules/.pnpm/node_modules/${npm})${folder}";
      ios = "16.4";
      # The rest say 5.9, which Xcode takes as 5.
      swiftVersion = if name == "Expo" then "6" else "5";
      implicitImports = [ "UIKit" ];
      pods = pods.${name} or [ ];
      spec = if mixed then spec else null;
    };
in
lib.mapAttrs (build true) {
  EXConstants = "expo-constants";
  Expo = "expo";
  ExpoApplication = "expo-application";
  ExpoAudio = "expo-audio";
  ExpoLogBox = "@expo/log-box";
  ExpoSQLite = "expo-sqlite";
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
  ExpoStatusBar = "expo-status-bar";
  ExpoSymbols = "expo-symbols";
  ExpoWebBrowser = "expo-web-browser";
}
