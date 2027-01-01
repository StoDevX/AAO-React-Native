# The list of the app's App Intents, which iOS reads to learn what Siri and
# Spotlight can ask it. Xcode writes one from the constants that the compiler
# found in the code; without it iOS says that the app "is not present".
#
# x86sim's own tool for this refuses an IndexedEntity.
{
  runCommand,
  app-code,
  app-sources,
  re-appintentsmetadataprocessor,
}:
runCommand "app-intents" { nativeBuildInputs = [ re-appintentsmetadataprocessor ]; } ''
  mkdir $out
  ls ${app-code}/constants/*.swiftconstvalues >constants
  find ${app-sources}/AllAboutAnything ${app-sources}/AppIntents -name '*.swift' | sort >sources
  # It asks for the toolchain, the SDK and the app's identifier, and uses none of
  # them; the version of Xcode it only writes down.
  appintentsmetadataprocessor --output $out --module-name AllAboutAnything \
    --toolchain-dir /none --sdk-root /none --bundle-identifier none --xcode-version 27 \
    --platform-family iOS --deployment-target 27.0 --target-triple arm64-apple-ios27.0-simulator \
    --source-file-list sources --swift-const-vals-list constants \
    --force --compile-time-extraction --deployment-aware-processing
  grep -q CheckHoursIntent $out/Metadata.appintents/extract.actionsdata
''
