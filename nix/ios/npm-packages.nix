# Every npm package in pnpm-lock.yaml, as the store pnpm installs from.
{
  lib,
  fetchPnpmDeps,
  pnpm_12,
}:
fetchPnpmDeps {
  pname = "all-about-olaf";
  pnpm = pnpm_12;
  fetcherVersion = 5;
  # Only what decides the packages, so that other changes don't fetch them again
  src = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../package.json
      ../../pnpm-lock.yaml
      ../../pnpm-workspace.yaml
      ../../patches
      (lib.fileset.fileFilter (file: file.name == "package.json") ../../modules)
    ];
  };
  hash = "sha256-3AMwmKtPeAD6fqLI6Rc8SYSDlChzDnXD1j5Hmq0f2gY=";
}
