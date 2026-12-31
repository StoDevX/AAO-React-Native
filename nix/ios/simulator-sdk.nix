# The part of the toolchain that compiles and links for the simulator, laid out
# as the toolchain is. It is a seventh of the size, so whoever has the rest of a
# build in a cache fetches this in place of the SDKs of Apple's other systems
# and x86sim's tools. Apple's license covers it as it does the toolchain: it
# must never be pushed to a public binary cache.
{
  removeReferencesTo,
  runCommand,
  swift,
  toolchain,
}:
runCommand "ios-simulator-sdk-${toolchain.version}"
  {
    nativeBuildInputs = [ removeReferencesTo ];
    disallowedReferences = [
      swift
      toolchain
    ];
  }
  ''
    from=${toolchain}/.swiftpm/swift-sdks/darwin.artifactbundle
    to=$out/.swiftpm/swift-sdks/darwin.artifactbundle
    libraries=Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib
    simulator=Developer/Platforms/iPhoneSimulator.platform
    mkdir -p $to/$libraries/swift "$(dirname $to/$simulator)"
    cp -a $from/{toolset,OpenAppleMacrosServer,OpenAppleMacrosPlugins} $to/
    cp -a $from/$simulator $to/$simulator
    cp -a $from/$libraries/clang $to/$libraries/
    cp -a $from/$libraries/swift/{apinotes,clang,iphonesimulator} $to/$libraries/swift/
    chmod -R u+w $out

    # These are x86sim's commands, which need all of the toolchain.
    find $to/$simulator/Developer/usr/bin -mindepth 1 ! -name swift-plugin-server -delete

    # Swift looks for Apple's macros under the iPhone, for the simulator too.
    iphone=$to/Developer/Platforms/iPhoneOS.platform/Developer/usr
    mkdir -p $iphone/bin $iphone/lib/swift/host
    ln -s ../../../../../../OpenAppleMacrosServer $iphone/bin/swift-plugin-server
    ln -s ../../../../../../../../OpenAppleMacrosPlugins $iphone/lib/swift/host/plugins

    # It holds the paths of what it was compiled from, and reads none of them.
    remove-references-to -t ${swift} $to/OpenAppleMacrosServer
  ''
