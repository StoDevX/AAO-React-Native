# The app's icons and custom symbols, compiled as Xcode compiles its asset
# catalog. They come straight from assets/, which is all that rebuilds them, and
# x86sim's actool needs nothing of Xcode's.
{
  lib,
  runCommand,
  actool,
  x86sim-env,
  variant,
}:
let
  # `ios.icon` in app.config.ts. Only the one variant has been built this way.
  primary =
    {
      aao = "windmill";
    }
    .${variant} or (throw "nix/ios/icons.nix does not know the icon of the app variant ${variant}");

  # Only what goes into the catalog, by the names plugins/with-alternate-icons.ts
  # and with-custom-symbols.ts look for
  source = lib.cleanSourceWith {
    name = "app-icons";
    src = ../../assets;
    filter =
      path: _type:
      let
        top = lib.head (lib.splitString "/" (lib.removePrefix (toString ../../assets + "/") path));
      in
      lib.hasSuffix ".icon" top || lib.hasSuffix ".xcassets" top || top == "symbols";
  };
in
runCommand "app-icons-${primary}" { nativeBuildInputs = [ x86sim-env ]; } ''
  mkdir -p $out/app Images.xcassets
  echo '{ "info": { "version": 1, "author": "expo" } }' >Images.xcassets/Contents.json
  cp -r ${source}/symbols/*.symbolset ${source}/*.xcassets/*.appiconset Images.xcassets/
  x86sim-env ${actool}/bin/actool Images.xcassets ${source}/*.icon --compile $out/app \
    --output-partial-info-plist $out/Info.plist --app-icon ${primary} --include-all-app-icons \
    --compress-pngs --enable-on-demand-resources YES --optimization space --development-region en \
    --target-device iphone --target-device ipad --minimum-deployment-target 27.0 \
    --platform iphonesimulator --output-format human-readable-text --notices --warnings
  [ -s $out/app/Assets.car ]
''
