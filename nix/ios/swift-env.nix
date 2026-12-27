# `swift-env <command>` runs a command where Ubuntu programs find their
# libraries at the usual paths, with Swift on the PATH.
{
  lib,
  buildFHSEnv,
  ncurses,
  patchelf,
  runCommand,
  swift,
  name ? "swift-env",
  extraPackages ? (_: [ ]),
  extraBwrapArgs ? [ ],
}:
let
  # nixpkgs builds one wide-character ncurses and links Ubuntu's names to it.
  # The loader's cache goes by the name inside the file, so it misses those
  # links. SwiftPM clears LD_LIBRARY_PATH when it links, so that cannot help.
  ubuntuNcurses = runCommand "ubuntu-ncurses" { nativeBuildInputs = [ patchelf ]; } ''
    mkdir -p $out/lib
    for name in libncurses.so.6 libtinfo.so.6; do
      install -m755 ${lib.getLib ncurses}/lib/libncursesw.so.6 $out/lib/$name
      patchelf --set-soname $name $out/lib/$name
    done
  '';
in
buildFHSEnv ({
  inherit name;
  targetPkgs = pkgs: [
    (lib.hiPrio ubuntuNcurses)
    pkgs.gcc-unwrapped
    pkgs.binutils
    pkgs.glibc
    pkgs.gnumake
    pkgs.git
    pkgs.pkg-config
    pkgs.zlib
    pkgs.zstd
    pkgs.xz
    pkgs.curl
    pkgs.openssl
    pkgs.sqlite
    pkgs.libuuid
    pkgs.libxml2
    pkgs.libplist
    pkgs.libusbmuxd
    pkgs.libimobiledevice
    pkgs.libimobiledevice-glue
  ] ++ extraPackages pkgs;
  extraOutputsToInstall = [ "dev" ];
  profile = ''
    export PATH="${swift}/usr/bin:$PATH"
    export PKG_CONFIG_PATH=/usr/lib/pkgconfig:/usr/share/pkgconfig
  '';
  runScript = "";
}
# Left out when empty, so that adding the option rebuilt nothing.
// lib.optionalAttrs (extraBwrapArgs != [ ]) { inherit extraBwrapArgs; })
