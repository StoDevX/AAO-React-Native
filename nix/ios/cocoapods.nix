# CocoaPods and the Ruby it runs on, laid out as x86sim's own installer leaves
# them. locks/gems.json holds each gem's hash, at the versions in x86sim's
# tools/dev/cocoapods/gems.lock.
{
  lib,
  stdenvNoCC,
  fetchurl,
  portable-ruby,
  swift,
  swift-env,
}:
stdenvNoCC.mkDerivation {
  pname = "cocoapods-x86sim";
  version = "1.16.2";
  dontUnpack = true;
  nativeBuildInputs = [ swift-env ];
  gems = lib.mapAttrsToList (
    name: sha256:
    fetchurl {
      url = "https://rubygems.org/downloads/${name}.gem";
      inherit sha256;
    }
  ) (lib.importJSON ./locks/gems.json);
  # Two gems compile C, which this Ruby does with "cc"; Swift brings clang.
  buildPhase = ''
    export HOME="$NIX_BUILD_TOP/home"
    mkdir -p "$HOME" $out bin
    ln -s ${swift}/usr/bin/clang bin/cc
    cp -r ${portable-ruby}/portable-ruby/* $out/ruby
    chmod -R u+w $out/ruby
    swift-env env PATH="$PWD/bin:$PATH:/usr/bin" $out/ruby/bin/ruby $out/ruby/bin/gem install --local --force \
      --ignore-dependencies --no-document --install-dir $out/gems $gems
  '';
  installPhase = ''
    rm -rf $out/gems/cache
    find $out/gems -name gem_make.out -delete -o -name mkmf.log -delete
  '';
  dontFixup = true;
}
