# `run-uitests [suite[/test]...]` runs the UI tests on one of x86sim's phones,
# or all but the chaos tests if none is named. It starts the phone and stops it afterwards.
# With UITEST_RETRY set, a test that fails is run again, as it is on the Macs.
{
  lib,
  coreutils,
  gnused,
  jq,
  procps,
  runCommand,
  # The app and its tests, or null to take them from $UITEST_APP
  simulator-app,
  simulator-sdk,
  util-linux,
  writeShellApplication,
  x86sim-cli,
}:
let
  bundle = "${simulator-sdk}/.swiftpm/swift-sdks/darwin.artifactbundle";
  # The test frameworks, without the SDK they come with, and the lipo that
  # x86sim calls
  test-support = runCommand "uitest-support" { disallowedReferences = [ simulator-sdk ]; } ''
    simulator=$out/Platforms/iPhoneSimulator.platform/Developer
    mkdir -p $simulator/usr $out/bin
    cp -a ${bundle}/Developer/Platforms/iPhoneSimulator.platform/Developer/Library $simulator/
    cp -a ${bundle}/Developer/Platforms/iPhoneSimulator.platform/Developer/usr/lib $simulator/usr/
    cp ${bundle}/toolset/bin/lipo $out/bin/
  '';

  # These test the chaos tool, not the app, so they run only by name, as in CI.
  chaos = lib.concatMap (
    file:
    lib.concatMap (
      line:
      let
        class = builtins.match "final class ([A-Za-z]+Tests):.*" line;
      in
      if class == null then [ ] else class
    ) (lib.splitString "\n" (builtins.readFile file))
  ) (lib.filesystem.listFilesRecursive ../../uitests/Chaos);

  # The phone ends with the sandbox it was started in, and the tests reach it
  # only from there, so all of the run is in one.
  inside = writeShellApplication {
    name = "run-uitests-inside";
    runtimeInputs = [
      coreutils
      procps
      test-support
    ];
    text = ''
      x86sim() { "$APPDIR/AppRun" "$@" </dev/null; }
      helpers() { pgrep -u "$(id -u)" -f '/release/x86sim ctl jetsam$' | sort || true; }

      only=()
      for suite in $SUITES; do
        only+=(--only-testing "AllAboutAnythingUITests/$suite")
      done
      if [ -z "$SUITES" ]; then
        only=(${
          lib.concatMapStringsSep " " (suite: "--skip-testing AllAboutAnythingUITests/${suite}") chaos
        })
      fi

      # x86sim writes in the app as it installs it, and keeps a copy of the test
      # frameworks, with their permissions, that it then changes.
      mkdir "$WORK/app"
      cp -rL "$UITEST_APP"/. "$WORK/app/"
      cp -r ${test-support}/Platforms "$WORK/"
      chmod -R u+w "$WORK"

      before="$(helpers)"
      # shellcheck disable=SC2329 # the trap calls it
      stop() {
        x86sim stop "$PHONE" || true
        # x86sim 0.21 leaves one of these behind for each start.
        comm -13 <(echo "$before") <(helpers) | xargs -r kill || true
      }
      trap stop EXIT
      x86sim start "$PHONE"

      # It stops a run after half an hour unless told otherwise, and every test
      # takes over an hour.
      TEST_RUNNER_CI=true X86SIM_XCTEST_PLATFORMS="$WORK/Platforms" x86sim test "$PHONE" \
        --xctestrun "$WORK"/app/*.xctestrun --platform "$WORK/Platforms" \
        "''${only[@]}" ''${UITEST_RETRY:+--retry-tests-on-failure} --no-screen-recording --timeout 14400 --out "$OUT"
    '';
  };
in
writeShellApplication {
  name = "run-uitests";
  runtimeInputs = [
    coreutils
    gnused
    jq
    util-linux
    x86sim-cli
  ];
  text = ''
    PHONE="''${X86SIM_PHONE:-aao}"
    phones="''${X86SIM_DATA:-''${XDG_DATA_HOME:-$HOME/.local/share}/x86sim}/var"
    if [ ! -d "$phones/device-a64-$PHONE" ]; then
      cat >&2 <<END
    x86sim has no phone named $PHONE. To make one, once:

      mise run x86sim runtime list            # the versions of iOS
      mise run x86sim runtime fetch <build>   # several GB
      mise run x86sim device create --model "iPhone 17 Pro" $PHONE
    END
      exit 1
    fi

    # A run starts and stops the phone, which would end any other use of it. The
    # lock is for a run whose phone has yet to start.
    in_use() {
      echo "The phone $PHONE is in use. Wait for that to end, or name another in X86SIM_PHONE." >&2
      exit 1
    }
    exec {lock}>"$phones/uitests-$PHONE.lock"
    flock --nonblock "$lock" || in_use
    processes="$(x86sim device list --json | sed -n "/^{/,\$p" |
      jq --arg phone "$PHONE" ".phones[] | select(.name == \$phone) | .processes // 0")"
    [ "''${processes:-0}" -eq 0 ] || in_use

    OUT="$PWD/logs/x86sim/$(date +%Y-%m-%dT%H-%M-%S)"
    WORK="$(mktemp -d)"
    trap 'rm -rf "$WORK"' EXIT
    mkdir -p "$OUT"
    export PHONE OUT WORK SUITES="$*"
    ${lib.optionalString (simulator-app != null) "export UITEST_APP=${simulator-app}"}
    : "''${UITEST_APP:?names the folder with the app and its tests}"

    # How many of this user's processes Linux has killed to free memory
    memory_kills() {
      sed -n "s/^oom_kill //p" "/sys/fs/cgroup/user.slice/user-$(id -u).slice/memory.events" 2>/dev/null || true
    }
    kills_before="$(memory_kills)"
    code=0
    X86SIM_EXEC=${lib.getExe inside} x86sim {lock}>&- || code=$?
    echo "Logs and results: $OUT"

    # Killing the app looks like a broken test: its screen just never appears.
    kills=$(($(memory_kills) - kills_before))
    if [ "$kills" -gt 0 ]; then
      cat >&2 <<END
    Linux ran out of memory during this run and killed $kills of your processes. If the
    app was one, a test failed for that alone: run it again with more memory free.
    To see what was killed: journalctl -k --grep "Killed process"
    END
    fi
    exit "$code"
  '';
}
