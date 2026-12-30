# Links a module from swift-module.nix into a framework of its own, laid out as
# the ready-made one that its project publishes, which CocoaPods has the app
# embed.
{
  lib,
  app-binaries,
  expo-modules-jsi,
  framework-info,
  runCommand,
  swift-compiler,
  compiler-env,
  simulator-sdk,
}:
{
  module,
  # Folders of other frameworks it links to, besides React Native's and Expo's
  # bridge to JavaScript
  links ? [ ],
  # Files that go beside its binary
  resources ? [ ],
}:
let
  name = module.podName;
  inherit (module) ios;
  bundle = "${simulator-sdk}/.swiftpm/swift-sdks/darwin.artifactbundle";
  sdk = "${bundle}/Developer/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator.sdk";
  swiftResources = "${bundle}/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift";

  folders = [
    app-binaries
    expo-modules-jsi
  ]
  ++ links;
in
runCommand "framework-${name}" { nativeBuildInputs = [ compiler-env ]; } ''
  export HOME="$TMPDIR"
  framework=$out/${name}.framework
  mkdir -p $framework/Headers $framework/Modules
  frameworks=()
  for found in ${toString (map (folder: "${folder}/*.framework") folders)}; do
    frameworks+=(-framework "$(basename "$found" .framework)")
  done
  compiler-env ${swift-compiler}/usr/bin/clang -target arm64-apple-ios${ios}-simulator -dynamiclib -isysroot ${sdk} \
    -resource-dir ${swiftResources}/clang -fuse-ld=lld --ld-path=${bundle}/toolset/bin/ld64.lld \
    -install_name @rpath/${name}.framework/${name} -Xlinker -rpath -Xlinker /usr/lib/swift \
    -L${swiftResources}/iphonesimulator -L${sdk}/usr/lib/swift -fobjc-link-runtime -lc++ \
    ${lib.concatMapStringsSep " " (folder: "-F${folder}") folders} "''${frameworks[@]}" \
    -Xlinker -force_load -Xlinker ${module}/lib${name}.a -o $framework/${name}

  cp ${framework-info name ios} $framework/Info.plist
  ${lib.concatMapStrings (file: "cp ${file} $framework/\n") resources}
  cp -r ${module}/${name}.swiftmodule $framework/Modules/
  cp ${module}/${name}-Swift.h $framework/Headers/
  {
    echo 'framework module ${name} {'
    ${lib.concatMapStrings (pod: ''
      # A framework's headers are in one folder, whatever folder the podspec names.
      find -L ${pod.headers}/pods/${name} -name '*.h' -exec cp -L {} $framework/Headers/ ';'
      sed -E 's|<${name}/.*/|<${name}/|' ${pod.headers}/public.h >$framework/Headers/${name}_umbrella.h
      echo '  umbrella header "${name}_umbrella.h"'
    '') module.pod}
    echo '  header "${name}-Swift.h"'
    echo '  export *'
    echo '}'
  } >$framework/Modules/module.modulemap
''
