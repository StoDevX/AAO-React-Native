# shellcheck shell=bash disable=SC2154
# The variables this reads but never sets come from toolchain.nix.
#
# Lays the toolchain's parts out under $HOME where x86sim's installer would put
# them, then has x86sim unpack Apple's SDK and finish it. Nothing is
# downloaded: x86sim leaves alone each part it finds in place.
#
# x86sim writes full paths starting with $HOME into what it makes, so $HOME
# must be where the result will stay. Runs inside x86sim-env.
set -euo pipefail

# Swift asks the system for the home folder, not $HOME, unless this is set.
export CFFIXED_USER_HOME="$HOME"

share="$HOME/.local/share"
dev="$share/x86sim-dev"
apple="$share/omarchy-apple-dev"
cache="$HOME/.cache/omarchy-apple-dev"
bundle="$HOME/.swiftpm/swift-sdks/darwin.artifactbundle"
mkdir -p "$HOME/.local/bin" "$HOME/.local/lib/omarchy-apple-dev" "$dev/toolchains" \
	"$dev/swift-frontend/usr/bin" "$apple/swiftbuild" "$apple/cocoapods/bin" \
	"$HOME/.swiftpm/swift-sdks"

# x86sim's own files, as its AppRun would copy them, less Darling: that runs
# the simulator, and a build needs none of it.
payload="$x86sim/usr/share/x86sim"
app="$share/x86sim/app/$x86simVersion"
mkdir -p "$app" "$share/x86sim/runtimes" "$share/x86sim/var" "$HOME/.cache/x86sim"
ln -s "$payload"/payload/* "$payload"/{bin,licenses,VERSION,DARLING_ID,install-helper.sh} "$app/"
touch "$app/.complete"
for part in cli host linux tools tests; do
	ln -s "app/$x86simVersion/$part" "$share/x86sim/$part"
done
export X86SIM_ROOT="$share/x86sim"
launcher="$X86SIM_ROOT/tools/launcher/target/release/x86sim"

# Swift, and x86sim's build of its compiler beside it. The compiler is a copy,
# since it finds its libraries from where its file really is.
toolchain="$dev/toolchains/swift-$swiftVersion-RELEASE-ubuntu26.04"
ln -s "$swift" "$toolchain"
ln -s "toolchains/${toolchain##*/}" "$dev/swift"
cp "$swiftFrontend/swift-frontend" "$dev/swift-frontend/usr/bin/swift-frontend"
for part in include lib libexec local share; do
	ln -s "$swift/usr/$part" "$dev/swift-frontend/usr/$part"
done
cp "$swiftFrontend/VERSION" "$dev/swift-frontend/VERSION"
printf %s "$swiftFrontendHash" >"$dev/swift-frontend/SHA256"

ln -s "$xtool/lib/xtool" "$HOME/.local/lib/omarchy-apple-dev/xtool-$xtoolRev"
ln -s "$HOME/.local/lib/omarchy-apple-dev/xtool-$xtoolRev/xtool" "$HOME/.local/bin/xtool"
ln -s "$rcodesign"/apple-codesign-*/rcodesign "$HOME/.local/bin/rcodesign"
ln -s "$ipsw/ipsw" "$HOME/.local/bin/ipsw"
ln -s "$iphonePython" "$HOME/pymobile3-venv"

ln -s "$sweetpad" "$apple/swiftbuild/sweetpad-$sweetpadVersion"
ln -s "sweetpad-$sweetpadVersion" "$apple/swiftbuild/current"

# CocoaPods, with the stamp and launcher x86sim's installer writes
ln -s "$cocoapods/ruby" "$cocoapods/gems" "$apple/cocoapods/"
echo "$cocoapodsStamp" >"$apple/cocoapods/stamp"
printf '#!/bin/sh\nexec "%s" tool pod "$@"\n' "$launcher" >"$apple/cocoapods/bin/pod"
chmod +x "$apple/cocoapods/bin/pod"
ln -s "$apple/cocoapods/bin/pod" "$HOME/.local/bin/pod"

mkdir -p "$cache/actool-build/release"
ln -s "$actool/bin/actool" "$cache/actool-build/release/actool"
printf %s "$actoolStamp" >"$cache/actool-build/stamp"

# x86sim ends by fetching and compiling the macro server, whether or not there
# is one, and that fails here for want of a network. Everything before it must
# have worked.
export PATH="$HOME/.local/bin:$PATH"
log="$TMPDIR/sdk.log"
if ! "$launcher" dev setup sdk --xip "$xcode" 2>&1 | grep -v '%$' | tee "$log"; then
	if [[ "$(tail -1 "$log")" != "error: git fetch "*OpenAppleMacros* ]]; then
		echo "x86sim could not set up the SDK" >&2
		exit 1
	fi
fi

# What it does after that: the macro server. The compiler's own headers may be
# there already, copied read-only from the store.
install -m755 "$macros/bin/OpenAppleMacrosServer" "$bundle/OpenAppleMacrosServer"
for library in SwiftData Foundation; do
	: >"$bundle/OpenAppleMacrosPlugins/lib${library}Macros.so"
done
usr="$bundle/Developer/Toolchains/XcodeDefault.xctoolchain/usr"
mkdir -p "$usr/lib/clang/21/include" "$usr/include"
chmod -R u+w "$usr/lib/clang/21/include"
cp -R --no-preserve=mode,ownership "$swift/usr/lib/clang/21/include/." "$usr/lib/clang/21/include/"
ln -sfn "$swift/usr/include/swift" "$usr/include/swift"
"$launcher" dev setup swiftbuild | tee "$log"
if grep -q '^\[fail\]' "$log"; then exit 1; fi

# The unpacked SDK is in there a second time.
chmod -R u+w "$HOME/.cache"
rm -rf "$HOME/.cache"

# x86sim remembers the archive it unpacked. Nothing reads that again, and
# naming it would keep Xcode's 2 GB beside every copy of the toolchain.
settings="$HOME/.config/x86sim/develop.json"
jq 'del(.xip)' "$settings" >"$TMPDIR/develop.json"
cp "$TMPDIR/develop.json" "$settings"
