# Every npm package the app's builds need, as the store pnpm installs from.
{
  lib,
  fetchPnpmDeps,
  pnpm_12,
  app-packages,
}:
(fetchPnpmDeps {
  pname = "all-about-olaf";
  pnpm = pnpm_12;
  fetcherVersion = 5;
  src = app-packages;
  # Without the binaries for other systems, which are half of the download
  prePnpmInstall = "export pnpm_config_force_ignores_platform=false";
  inherit ((lib.importJSON ../pins.json).pnpm.all-about-olaf) hash;
}).overrideAttrs
  {
    # npm is much quicker to reach from GitHub's runners than a cache at home.
    allowSubstitutes = false;
  }
