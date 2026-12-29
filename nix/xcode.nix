# Apple's Xcode download, which x86sim takes the iOS SDK from. Apple serves it
# only to a signed-in Apple ID and its license forbids passing it on, so Nix
# cannot fetch it: it is added to the store by hand, once, and must never be
# pushed to a public binary cache.
{ lib, requireFile }:
version:
let
  inherit ((lib.importJSON ./xcode.json).versions.${version}) file hash;
in
requireFile {
  name = file;
  inherit hash;
  message = ''
    Download ${file} from https://developer.apple.com/download/all, then run:

      nix-store --add-fixed sha256 ${file}
  '';
}
