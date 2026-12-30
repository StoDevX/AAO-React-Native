# The launch screen, compiled by x86sim's ibtool in the two steps Xcode takes.
{
  runCommand,
  ios-env,
  project,
  toolchain,
  x86sim-env,
}:
let
  # As project.nix has it: Nix's sandbox has no lookup service for ios-env to hide.
  sandboxed-ios-env = ios-env.override { environment = x86sim-env; };
in
runCommand "launch-screen" { nativeBuildInputs = [ sandboxed-ios-env ]; } ''
  export IOS_HOME="$TMPDIR/ios-home"
  mkdir $out compiled
  ibtool() {
    ios-env ${toolchain}/.swiftpm/swift-sdks/darwin.artifactbundle/Developer/Platforms/iPhoneSimulator.platform/Developer/usr/bin/ibtool \
      --errors --warnings --notices --module AllAboutAnything --target-device iphone --target-device ipad \
      --minimum-deployment-target 27.0 --output-format human-readable-text "$@"
  }
  ibtool --output-partial-info-plist "$PWD/partial.plist" --auto-activate-custom-fonts \
    ${project}/ios/AllAboutAnything/SplashScreen.storyboard --compilation-directory "$PWD/compiled"
  ibtool --link $out "$PWD/compiled/SplashScreen.storyboardc"
  [ -d $out/SplashScreen.storyboardc ]
''
