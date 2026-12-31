# The frameworks that go inside the app, for the simulator, with the headers
# and modules that compiling against them takes. CocoaPods' scripts in the
# generated project say which they are and where.
{
  lib,
  runCommand,
  expo-core,
  expo-frameworks,
  expo-modules-jsi,
  project,
  sd-web-image,
}:
let
  # expo-frameworks.nix says how to go back to the ones Expo publishes.
  compiled = [
    expo-core
    expo-modules-jsi
    sd-web-image
  ]
  ++ lib.filter lib.isDerivation (lib.attrValues expo-frameworks);
in
runCommand "app-frameworks" { } ''
  pods=${project}/ios/Pods
  support="$pods/Target Support Files"
  mkdir $out
  sed -n '/== "Debug"/,/^fi/s/.*XCFRAMEWORKS_BUILD_DIR}\/\(.*\)\.framework"/\1/p' \
    "$support/Pods-AllAboutAnything/Pods-AllAboutAnything-frameworks.sh" >embedded
  [ -s embedded ]
  while read -r framework; do
    pod="''${framework%%/*}"
    name="''${framework##*/}"
    # Those that Nix compiles in place of the ones Expo ships
    for folder in ${toString compiled}; do
      if [ -e "$folder/$name.framework" ]; then
        cp -rL "$folder/$name.framework" $out/
        continue 2
      fi
    done
    path="$(sed -n "s|^install_xcframework \"\''${PODS_ROOT}/\([^\"]*/$name\.xcframework\)\".*|\1|p" "$support/$pod/$pod-xcframeworks.sh" | sort -u)"
    # Some are links into the folder the project was made in.
    if [ -L "$pods/$path" ]; then
      found="$(readlink "$pods/$path" | sed "s|^$(cat ${project}/made-in)/|${project}/|")"
    else
      found="$pods/$path"
    fi
    cp -r "$found/ios-arm64_x86_64-simulator/$name.framework" $out/
  done <embedded
''
