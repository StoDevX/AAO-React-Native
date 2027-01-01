# What the generated project adds to the app besides code, and the settings it
# links by. The project is 1.9 GB and this is a few files of it, so that linking
# the app does not need the rest.
{
  stdenvNoCC,
  nodejs_24,
  cocoapods,
  compiler-env,
  icons,
  project,
}:
stdenvNoCC.mkDerivation {
  name = "app-resources";
  dontUnpack = true;
  nativeBuildInputs = [
    nodejs_24
    compiler-env
  ];
  env = {
    inherit (project) APP_VARIANT;
    CI = "1";
    EXPO_NO_TELEMETRY = "1";
    LANG = "C.UTF-8";
  };

  buildPhase = ''
    runHook preBuild
    export HOME="$TMPDIR"
    app=$out/app
    mkdir -p "$app"

    # CocoaPods lists all that the app links, its own pods among them.
    support='${project}/ios/Pods/Target Support Files'
    sed -n 's/^OTHER_LDFLAGS = //p' "$support/Pods-AllAboutAnything/Pods-AllAboutAnything.debug.xcconfig" | tr -d '"' >$out/link-settings
    [ -s $out/link-settings ]
    ls "$support" >$out/pods

    cp ${project}/ios/AllAboutAnything/PrivacyInfo.xcprivacy ${project}/ios/AllAboutAnything/Supporting/Expo.plist "$app/"
    GEM_HOME=${cocoapods}/gems GEM_PATH=${cocoapods}/gems compiler-env ${cocoapods}/ruby/bin/ruby \
      ${./app-resources.rb} ${project}/ios ${icons}/Info.plist "$(cat ${project}/made-in)" "$app" $out/entitlements

    # The app's config, which expo-constants reads
    constants="$(realpath -e ${project}/node_modules/expo-constants || realpath -e ${project}/node_modules/.pnpm/node_modules/expo-constants)"
    (cd ${project} && node "$constants/scripts/getAppConfig.js" ${project} "$app/EXConstants.bundle" ios true development)
    [ -s "$app/EXConstants.bundle/app.config" ]
    runHook postBuild
  '';
  dontInstall = true;
  dontFixup = true;
  disallowedReferences = [ project ];
}
