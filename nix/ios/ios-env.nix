# `ios-env <command>` runs a command with the toolchain in place, in the home
# folder named by IOS_HOME. The toolchain is read-only and x86sim keeps caches
# in its home folder, so that is a real folder holding links to the toolchain.
{
  writeShellApplication,
  coreutils,
  findutils,
  gnupatch,
  perl,
  actool,
  expo-macros,
  toolchain,
  x86sim-env,
  # NixOS answers every user and group lookup from a service. Swift looks up
  # the owner of each file it lists, so on a busy machine the scan for Expo's
  # modules passed its five-second limit. Without the service, lookups read
  # /etc/passwd. Elsewhere the folder may not exist, and only root could make it.
  environment ? x86sim-env.override {
    extraBwrapArgs = [ "$(if [ -d /run/nscd ]; then echo --tmpfs /run/nscd; fi)" ];
  },
}:
writeShellApplication {
  name = "ios-env";
  runtimeInputs = [
    environment
    coreutils
    findutils
    # For build scripts that count on what every Ubuntu has; shasum is Perl's.
    gnupatch
    perl
  ];
  text = ''
    toolchain=${toolchain}
    HOME="$(realpath -m "''${IOS_HOME:?names the folder to use as the home folder}")"
    export HOME
    # Swift asks the system for the home folder, not $HOME, unless this is set.
    export CFFIXED_USER_HOME="$HOME"
    unset XDG_DATA_HOME XDG_CACHE_HOME XDG_CONFIG_HOME

    # Links to everything in a folder of the toolchain, but for the two that
    # x86sim writes in
    link() {
      mkdir -p "$HOME/$1"
      find "$toolchain/$1" -mindepth 1 -maxdepth 1 ! -name var ! -name runtimes -exec ln -sfnt "$HOME/$1" {} +
    }
    link .local/bin
    link .local/lib
    link .local/share/omarchy-apple-dev
    link .local/share/x86sim
    link .local/share/x86sim-dev
    link .swiftpm/swift-sdks
    ln -sfn "$toolchain/pymobile3-venv" "$HOME/pymobile3-venv"
    mkdir -p "$HOME/.local/share/x86sim/var" "$HOME/.local/share/x86sim/runtimes" "$HOME/.cache"

    # x86sim runs actool from where it would have compiled it.
    built="$HOME/.cache/omarchy-apple-dev/actool-build"
    mkdir -p "$built/release"
    ln -sfn ${actool}/bin/actool "$built/release/actool"
    cp --no-preserve=mode "$toolchain/.swiftpm/swift-sdks/darwin.artifactbundle/Developer/Platforms/iPhoneOS.platform/Developer/usr/bin/actool.stamp" "$built/stamp"

    # Its settings: full mode, and no usage reports from sweetpad
    cp -r --no-clobber --no-preserve=mode "$toolchain/.config" "$HOME/"

    export X86SIM_ROOT="$HOME/.local/share/x86sim"
    export PATH="$HOME/.local/share/x86sim-dev/bin:$HOME/.local/bin:$PATH"
    # Expo ships these macros built for a Mac only. Copy this over
    # expo-modules-macros' apple/ExpoModulesMacros after installing packages.
    export EXPO_MODULES_MACROS=${expo-macros}/bin/ExpoModulesMacros
    export LANG=C.UTF-8
    exec x86sim-env "$@"
  '';
}
