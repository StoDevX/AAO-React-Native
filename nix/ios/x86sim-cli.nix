# `x86sim <command>` runs x86sim's release as it comes: phones, their iOS and
# its tests. The toolchain's own steps use x86sim-env.nix's environment instead.
#
# A command that starts a phone has to outlive it, as its sandbox ends with it.
# `X86SIM_EXEC=<program> x86sim` runs a program in the sandbox, with x86sim's
# own command at "$APPDIR/AppRun".
{
  appimage-run,
  buildFHSEnv,
  writeShellApplication,
  x86sim-appimage,
}:
let
  run = appimage-run.override {
    # x86sim runs without root only where there is an /opt, which NixOS has not.
    buildFHSEnv =
      args: buildFHSEnv (args // { extraBwrapArgs = (args.extraBwrapArgs or [ ]) ++ [ "--dir /opt" ]; });
    extraPkgs = pkgs: [
      pkgs.vulkan-tools
      pkgs.curl
      pkgs.openssl
      pkgs.iproute2
      pkgs.ffmpeg
      # The software graphics driver that x86sim comes with links to it. NixOS
      # hides its absence by having such a driver itself.
      pkgs.zstd
      # It comes with every language, 1 GB of them, unless told which.
      (pkgs.tesseract.override { enableLanguages = [ "eng" ]; })
    ];
  };
in
writeShellApplication {
  name = "x86sim";
  runtimeInputs = [ run ];
  text = ''
    export APPIMAGE_DEBUG_EXEC="''${X86SIM_EXEC:-}"
    exec appimage-run ${x86sim-appimage} "$@"
  '';
}
