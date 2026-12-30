# The Info.plist of a framework for the simulator
{ lib }:
name: ios:
builtins.toFile "Info.plist" (
  lib.generators.toPlist { escape = true; } {
    CFBundleExecutable = name;
    CFBundleIdentifier = name;
    CFBundleInfoDictionaryVersion = "6.0";
    CFBundleName = name;
    CFBundlePackageType = "FMWK";
    CFBundleShortVersionString = "1.0";
    CFBundleSupportedPlatforms = [ "iPhoneSimulator" ];
    CFBundleVersion = "1";
    MinimumOSVersion = ios;
  }
)
