# The resources of the Swift packages the app uses, as the bundles SwiftPM would
# make of them. x86sim compiles their strings, so this needs all of the
# toolchain, and is apart from app.nix so that linking the app does not.
{
  lib,
  runCommand,
  ios-env,
  native-packages,
  toolchain,
  x86sim-env,
}:
let
  # As project.nix has it: Nix's sandbox has no lookup service for ios-env to hide.
  sandboxed-ios-env = ios-env.override { environment = x86sim-env; };
in
runCommand "swift-package-resources" { nativeBuildInputs = [ sandboxed-ios-env ]; } ''
  export IOS_HOME="$TMPDIR/ios-home"
  mkdir $out
  ${lib.concatMapStrings (package: ''
    resources="$out/${package.bundle}.bundle"
    cp -r ${package}/Resources "$resources"
    chmod -R u+w "$resources"
    find "$resources" -name '*.xcstrings' | while read -r strings; do
      ios-env ${toolchain}/.swiftpm/swift-sdks/darwin.artifactbundle/Developer/Platforms/iPhoneSimulator.platform/Developer/usr/bin/xcstringstool \
        compile --output-directory "$resources" "$strings" </dev/null
      rm "$strings"
    done
    cat >"$resources/Info.plist" <<'PLIST'
    ${lib.generators.toPlist { escape = true; } {
      CFBundleDevelopmentRegion = "en";
      CFBundleIdentifier = "${lib.toLower package.package}.resources";
      CFBundleInfoDictionaryVersion = "6.0";
      CFBundleName = package.bundle;
      CFBundlePackageType = "BNDL";
      CFBundleSupportedPlatforms = [ "iPhoneSimulator" ];
      MinimumOSVersion = "15.0";
    }}
    PLIST
  '') native-packages}
''
