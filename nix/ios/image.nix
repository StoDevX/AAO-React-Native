# The toolchain as a container image. Load it into Podman with
#   nix run .#ios.image.copyToPodman
# Mount a volume at /work for the checkout, and set CCACHE_DIR and
# SENTRY_XCFRAMEWORK_CACHE_DIR to folders on it: anything in the home folder
# goes with the container, and Sentry's pod links to its download there.
#
# It holds Apple's SDK: keep it on the machine that built it, and never push it
# to a registry.
{
  lib,
  cacert,
  ccache,
  glibc,
  nix2container,
  nodejs_24,
  pnpm_12,
  runCommand,
  tzdata,
  writeShellScriptBin,
  ios-env,
  swift,
  toolchain,
  x86sim-env,
}:
let
  # The image's root folder is the one x86sim-env would set up in a sandbox of
  # its own, so in here only its profile is left to read.
  env = ios-env.override {
    environment = writeShellScriptBin "x86sim-env" ''
      source /etc/profile
      exec "$@"
    '';
  };

  # The loader's cache, which x86sim-env writes each time it starts. Nix's
  # loader looks for it in glibc's own folder.
  loaderCache = runCommand "loader-cache" { nativeBuildInputs = [ x86sim-env ]; } ''
    mkdir -p $out/etc $out${glibc}/etc
    x86sim-env cp /etc/ld.so.conf /etc/ld.so.cache $out/etc/
    ln -s /etc/ld.so.conf /etc/ld.so.cache $out${glibc}/etc/
  '';

  system = runCommand "system-files" { } ''
    mkdir -p $out/etc/ssl/certs
    echo 'root:x:0:0:root:/root:/bin/bash
    builder:x:1000:1000::/home/builder:/bin/bash
    nobody:x:65534:65534:nobody:/:/bin/false' >$out/etc/passwd
    echo 'root:x:0:
    builder:x:1000:
    nogroup:x:65534:' >$out/etc/group
    echo 'hosts: files dns' >$out/etc/nsswitch.conf
    ln -s ${tzdata}/share/zoneinfo $out/etc/zoneinfo
    ln -s ${cacert}/etc/ssl/certs/ca-bundle.crt $out/etc/ssl/certs/ca-certificates.crt
  '';

  # CocoaPods refuses to run as root, so the image has a user to own these.
  owned = runCommand "owned-folders" { } "mkdir -p $out/home/builder $out/work";
  tmp = runCommand "tmp" { } "mkdir -p $out/tmp $out/var/tmp";

  swiftLayer = nix2container.buildLayer { deps = [ swift ]; };
  toolchainLayer = nix2container.buildLayer {
    deps = [ toolchain ];
    layers = [ swiftLayer ];
  };
in
nix2container.buildImage {
  name = "localhost/aao-ios-builder";
  tag = "nix-${toolchain.version}";
  layers = [
    swiftLayer
    toolchainLayer
  ];
  copyToRoot = [
    x86sim-env.fhsenv
    loaderCache
    system
    owned
    tmp
  ];
  perms = [
    {
      path = owned;
      regex = "/(home/builder|work)$";
      mode = "0755";
      uid = 1000;
      gid = 1000;
      uname = "builder";
      gname = "builder";
    }
    {
      path = tmp;
      regex = "/tmp$";
      mode = "1777";
    }
  ];
  config = {
    User = "builder";
    WorkingDir = "/work";
    Entrypoint = [ "${env}/bin/ios-env" ];
    Cmd = [ "bash" ];
    Env = [
      "HOME=/home/builder"
      "IOS_HOME=/home/builder"
      "LANG=C.UTF-8"
      "SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt"
      "PATH=${lib.makeBinPath [ env nodejs_24 pnpm_12 ccache ]}:/usr/bin:/usr/sbin"
      # package.json names an exact pnpm, which pnpm would download and switch to.
      "pnpm_config_manage_package_manager_versions=false"
      # React Native's compiler wrapper skips ccache without a word if this is unset.
      "CCACHE_BINARY=${lib.getExe ccache}"
    ];
  };
}
