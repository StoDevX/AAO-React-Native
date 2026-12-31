# The shell commands that put a Swift package's dependencies where SwiftPM
# would have fetched them, under `directory`. `lock` holds the state SwiftPM
# records once it has fetched them, and a hash for each checkout.
{
  lib,
  fetchgit,
  fetchurl,
  linkFarm,
}:
{
  pname,
  lock,
  directory,
}:
let
  inherit (lib.importJSON lock) hashes state;

  checkouts = linkFarm "${pname}-checkouts" (
    map (dependency: {
      name = dependency.subpath;
      path = fetchgit {
        url = dependency.packageRef.location;
        rev = dependency.state.checkoutState.revision;
        hash = hashes.${dependency.subpath};
      };
    }) state.object.dependencies
  );

  # SwiftPM records where it unpacked each binary dependency, as a full path.
  stateFile = builtins.toFile "workspace-state.json" (
    builtins.toJSON (
      lib.recursiveUpdate state {
        object.artifacts = map (
          artifact: artifact // { path = "@build@/${artifact.path}"; }
        ) state.object.artifacts;
      }
    )
  );

  unpackArtifact = artifact: ''
    mkdir -p "$(dirname "${directory}/${artifact.path}")"
    unzip -q ${
      fetchurl {
        inherit (artifact.source) url;
        sha256 = artifact.source.checksum;
      }
    } -d "$(dirname "${directory}/${artifact.path}")"
  '';
in
''
  mkdir ${directory}/checkouts
  cp -rH ${checkouts}/* ${directory}/checkouts/
  chmod -R u+w ${directory}/checkouts
  ${lib.concatMapStrings unpackArtifact state.object.artifacts}
  substitute ${stateFile} ${directory}/workspace-state.json --replace-quiet @build@ "$PWD/${directory}"
''
