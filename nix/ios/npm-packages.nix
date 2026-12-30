# Every npm package the app's builds need, as the store pnpm installs from.
{
  lib,
  fetchPnpmDeps,
  pnpm_12,
  app-packages,
}:
fetchPnpmDeps {
  pname = "all-about-olaf";
  pnpm = pnpm_12;
  fetcherVersion = 5;
  src = app-packages;
  inherit ((lib.importJSON ../pins.json).pnpm.all-about-olaf) hash;
}
