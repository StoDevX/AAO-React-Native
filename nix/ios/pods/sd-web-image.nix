# SDWebImage and its WebP coder, which ExpoImageManipulator uses, as frameworks.
# Expo names their versions in expo-image-manipulator's spm.config.json; after
# they move, run `mise run update-nix`.
{
  lib,
  fetchurl,
  framework-info,
  libwebp,
  runCommand,
  swift-compiler,
  compiler-env,
  simulator-sdk,
}:
let
  pins = (lib.importJSON ../../pins.json).downloads;
  sources = lib.genAttrs [ "SDWebImage" "SDWebImageWebPCoder" ] (
    name:
    fetchurl {
      url = "https://github.com/SDWebImage/${name}/archive/refs/tags/${pins.${name}.version}.tar.gz";
      inherit (pins.${name}) hash;
    }
  );

  bundle = "${simulator-sdk}/.swiftpm/swift-sdks/darwin.artifactbundle";
  sdk = "${bundle}/Developer/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator.sdk";
  clangResources = "${bundle}/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/clang";
  ios = "16.4";
  clang = "${swift-compiler}/usr/bin/clang -target arm64-apple-ios${ios}-simulator -isysroot ${sdk} -resource-dir ${clangResources}";

  build =
    {
      name,
      # Shell that lists its files, and its public headers
      files,
      headers,
      umbrella,
      flags ? "",
      # Folders of the frameworks it links to
      links ? [ ],
      passthru ? { },
    }:
    runCommand "framework-${name}"
      {
        nativeBuildInputs = [ compiler-env ];
        inherit passthru;
      }
      ''
        export HOME="$TMPDIR"
        mkdir source objects
        tar xzf ${sources.${name}} -C source --strip-components=1
        framework=$out/${name}.framework
        mkdir -p $framework/Headers $framework/Modules
        cp ${headers} $framework/Headers/
        echo 'framework module ${name} { umbrella header "${umbrella}" export * }' >$framework/Modules/module.modulemap
        cp ${framework-info name ios} $framework/Info.plist

        # Its Objective-C imports modules, which also say what it links to.
        cat >compile <<'COMPILE'
        case "$1" in *.m) objc="-fobjc-arc -fmodules -fmodules-cache-path=$TMPDIR/modules" ;; *) objc= ;; esac
        ${clang} -O2 -g -w $objc ${flags} ${lib.concatMapStringsSep " " (folder: "-F${folder}") links} \
          -c "$1" -o "objects/$(echo "$1" | tr / _).o"
        COMPILE
        (${files}) | compiler-env xargs -P "$NIX_BUILD_CORES" -n 1 bash -e compile
        compiler-env ${clang} -dynamiclib -fuse-ld=lld --ld-path=${bundle}/toolset/bin/ld64.lld \
          -install_name @rpath/${name}.framework/${name} -fobjc-link-runtime \
          ${lib.concatMapStringsSep " " (folder: "-F${folder}") links} \
          objects/*.o -o $framework/${name}
      '';

  sd-web-image = build {
    name = "SDWebImage";
    files = "find source/SDWebImage/Core source/SDWebImage/Private -name '*.m' | sort";
    headers = "source/SDWebImage/Core/*.h source/WebImage/SDWebImage.h";
    umbrella = "SDWebImage.h";
    flags = "-Isource/SDWebImage/Core -Isource/SDWebImage/Private -Isource/WebImage";
  };
  webp-coder = build {
    name = "SDWebImageWebPCoder";
    files = ''
      ln -s ${webp} libwebp
      find source/SDWebImageWebPCoder/Classes -name '*.m'
      find -L libwebp/src libwebp/sharpyuv -name '*.c' | sort
    '';
    headers = "source/SDWebImageWebPCoder/{Classes,Module}/*.h";
    umbrella = "SDWebImageWebPCoder.h";
    flags = "-DSD_WEBP=1 -Isource/SDWebImageWebPCoder/Classes -Isource/SDWebImageWebPCoder/Private -I${webp} -I${webp}/include";
    links = [ sd-web-image ];
  };
  # Google's own source, with its headers where the coder looks for them
  webp = runCommand "libwebp-source" { } ''
    mkdir -p $out/include/libwebp
    cp -r ${libwebp.src}/{src,sharpyuv} $out/
    cp $out/src/webp/*.h $out/include/libwebp/
  '';
in
runCommand "sd-web-image" { passthru = { inherit sources; }; } ''
  mkdir $out
  ln -s ${sd-web-image}/*.framework ${webp-coder}/*.framework $out/
''
