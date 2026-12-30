# The UI tests, as Xcode's test runner app holds them, and the file that tells
# `x86sim test` how to run them against the app beside them. They import
# nothing of the app's, so neither rebuilds the other.
{
  lib,
  stdenvNoCC,
  libplist,
  swift-compiler,
  compiler-env,
  simulator-sdk,
}:
let
  app = "AllAboutAnything";
  name = "AllAboutAnythingUITests";
  # As plugins/with-xcuitest-target.ts has them
  identifier = "hawkrives.All-About-Olaf-UI-Tests";
  ios = "16.4";

  bundle = "${simulator-sdk}/.swiftpm/swift-sdks/darwin.artifactbundle";
  platform = "${bundle}/Developer/Platforms/iPhoneSimulator.platform/Developer";
  sdk = "${platform}/SDKs/iPhoneSimulator.sdk";
  swiftResources = "${bundle}/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift";

  products = "__TESTROOT__/Debug-iphonesimulator";
  runner = "${products}/${name}-Runner.app";
  platformDeveloper = "__PLATFORMS__/iPhoneSimulator.platform/Developer";
  # Where the app is. UITestCase.swift reads the first, to see that the app
  # carries its JavaScript.
  built = {
    __XCODE_BUILT_PRODUCTS_DIR_PATHS = products;
    __XPC_DYLD_FRAMEWORK_PATH = products;
    __XPC_DYLD_LIBRARY_PATH = products;
  };
  # What Xcode writes for a scheme's tests, less code coverage
  testRun = builtins.toFile "tests.xctestrun" (
    lib.generators.toPlist { escape = true; } {
      TestConfigurations = [
        {
          Name = "Default";
          IsEnabled = true;
          TestTargets = [
            {
              BlueprintName = name;
              BlueprintProviderName = app;
              DefaultTestExecutionTimeAllowance = 600;
              DependentProductPaths = [
                "${products}/${app}.app"
                runner
                "${runner}/PlugIns/${name}.xctest"
              ];
              IsUITestBundle = true;
              IsXCTRunnerHostedTestBundle = true;
              ProductModuleName = name;
              SystemAttachmentLifetime = "deleteOnSuccess";
              TestBundlePath = "__TESTHOST__/PlugIns/${name}.xctest";
              TestHostBundleIdentifier = "${identifier}.xctrunner";
              TestHostPath = runner;
              TestTimeoutsEnabled = false;
              TestingEnvironmentVariables = built // {
                DYLD_FRAMEWORK_PATH = "${products}:${platformDeveloper}/Library/Frameworks";
                DYLD_LIBRARY_PATH = "${products}:${platformDeveloper}/usr/lib";
              };
              UITargetAppEnvironmentVariables = built // {
                DYLD_FRAMEWORK_PATH = products;
                DYLD_LIBRARY_PATH = products;
              };
              UITargetAppPath = "${products}/${app}.app";
              UserAttachmentLifetime = "deleteOnSuccess";
            }
          ];
        }
      ];
      __xctestrun_metadata__.FormatVersion = 2;
    }
  );
in
stdenvNoCC.mkDerivation {
  name = "all-about-olaf-uitests";
  # As app.nix has it: only a debugger reads the paths these hold.
  __structuredAttrs = true;
  unsafeDiscardReferences.out = true;
  src = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.fileFilter (file: !(file.hasExt "md" || file.hasExt "h")) ../../uitests;
  };
  nativeBuildInputs = [
    libplist
    compiler-env
  ];

  buildPhase = ''
    runHook preBuild
    export HOME="$TMPDIR"
    source="$PWD"
    mkdir "$TMPDIR/objects"
    cd "$TMPDIR/objects"
    find "$source/uitests" -name '*.swift' | sort | sed 's/.*/"&"/' >sources
    compiler-env ${swift-compiler}/usr/bin/swiftc -c -emit-module -emit-module-path ${name}.swiftmodule \
      -module-name ${name} -parse-as-library -swift-version 5 -enable-bare-slash-regex -Onone -g -DDEBUG \
      -resource-dir ${swiftResources} -Xcc -resource-dir -Xcc ${swiftResources}/clang \
      -sdk ${sdk} -target arm64-apple-ios${ios}-simulator \
      -F ${platform}/Library/Frameworks -I ${platform}/usr/lib \
      -Xfrontend -enable-cross-import-overlays \
      -enable-batch-mode -j "$NIX_BUILD_CORES" @sources
    compiler-env ${swift-compiler}/usr/bin/clang -target arm64-apple-ios${ios}-simulator -bundle -isysroot ${sdk} \
      -resource-dir ${swiftResources}/clang -fuse-ld=lld --ld-path=${bundle}/toolset/bin/ld64.lld \
      -L${swiftResources}/iphonesimulator -L${sdk}/usr/lib/swift -L${platform}/usr/lib \
      -iframework ${platform}/Library/Frameworks -framework XCTest -lXCTestSwiftSupport \
      -Xlinker -rpath -Xlinker /usr/lib/swift -Xlinker -dead_strip -fobjc-link-runtime -rdynamic \
      -Xlinker -add_ast_path -Xlinker "$PWD/${name}.swiftmodule" *.o -o ${name}
    cd "$source"
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    template=${platform}/Library/Xcode/Agents/XCTRunner.app
    runner=$out/Debug-iphonesimulator/${name}-Runner.app
    tests=$runner/PlugIns/${name}.xctest
    mkdir -p "$tests"
    cp ${testRun} $out/${app}_${app}_iphonesimulator-arm64.xctestrun

    cp "$TMPDIR/objects/${name}" "$tests/"
    compiler-env ${bundle}/toolset/bin/dsymutil "$tests/${name}" -o "$tests.dSYM"
    # What the tests play or read, flat, as Xcode copies it
    find uitests -type f ! -name "*.swift" ! -name Info.plist -exec cp -t "$tests" {} +
    substitute uitests/Info.plist "$tests/Info.plist" \
      --replace-fail '$(EXECUTABLE_NAME)' ${name} \
      --replace-fail '$(PRODUCT_NAME)' ${name} \
      --replace-fail '$(PRODUCT_BUNDLE_IDENTIFIER)' ${identifier} \
      --replace-fail '<key>CFBundleDevelopmentRegion</key>' '<key>XCTContainsUITests</key><true/>
        <key>CFBundleSupportedPlatforms</key><array><string>iPhoneSimulator</string></array>
        <key>MinimumOSVersion</key><string>${ios}</string>
        <key>UIDeviceFamily</key><array><integer>1</integer></array>
        <key>CFBundleDevelopmentRegion</key>'

    cp "$template/PkgInfo" "$runner/"
    compiler-env ${bundle}/toolset/bin/lipo "$template/XCTRunner" -extract arm64 -output "$runner/${name}-Runner"
    plistutil -i "$template/Info.plist" -f xml -o "$TMPDIR/runner.plist"
    substitute "$TMPDIR/runner.plist" "$runner/Info.plist" \
      --replace-fail '$(WRAPPEDPRODUCTNAME)' ${name}-Runner \
      --replace-fail '$(WRAPPEDPRODUCTBUNDLEIDENTIFIER)' ${identifier}.xctrunner
    for plist in "$tests/Info.plist" "$runner/Info.plist"; do
      plistutil -i "$plist" -f xml -o /dev/null
      if grep '\$(' "$plist"; then exit 1; fi
    done
    runHook postInstall
  '';
  dontFixup = true;
}
