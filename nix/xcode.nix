# Apple's Xcode download, which x86sim takes the iOS SDK from. Apple serves it
# only to a signed-in Apple ID and its license forbids passing it on, so Nix
# cannot fetch it: it is added to the store by hand, once, and must never be
# pushed to a public binary cache.
{ requireFile }:
requireFile rec {
  name = "Xcode_27.3.xip";
  hash = "sha256-cwejq4lx8DSyQ7ZqzsSI36fXg8ZDOK7X+Fu9Qjbuk7A=";
  message = ''
    Download ${name} from https://developer.apple.com/download/all, then run:

      nix-store --add-fixed sha256 ${name}
  '';
}
