# The app's own Swift modules, each compiled by itself. There is no list to
# keep: any folder in one of modules/ with a podspec is one, and its podspec
# gives its name, the iOS it needs, and the other modules it uses.
{ lib, swift-module }:
let
  root = ../../modules;
  foldersIn =
    path: lib.attrNames (lib.filterAttrs (_: type: type == "directory") (builtins.readDir path));

  # Every quoted word that follows `before` in the podspec
  quoted =
    before: podspec:
    map lib.head (lib.filter lib.isList (builtins.split "${before}[^'\n]*'([^']+)'" podspec));

  # The oldest iOS that Expo's core runs on
  oldest = "16.4";

  read =
    folder:
    let
      source = root + "/${folder}";
      podspecs = lib.filter (lib.hasSuffix ".podspec") (lib.attrNames (builtins.readDir source));
      podspec = builtins.readFile (source + "/${lib.head podspecs}");
      name = lib.head (quoted "s\\.name " podspec);
      asked = lib.head (quoted ":ios =>" podspec);
      dependencies = quoted "s\\.dependency" podspec;
      # Folders the podspec leaves out, each written as '<folder>/**/*'
      excluded = map (glob: source + "/${lib.removeSuffix "/**/*" glob}") (
        quoted "s\\.exclude_files" podspec
      );
    in
    lib.optional (podspecs != [ ]) (
      lib.nameValuePair name (swift-module {
        inherit name;
        installed = "modules/${folder}";
        src = lib.fileset.toSource {
          root = source;
          fileset = lib.fileset.difference (lib.fileset.fileFilter (file: file.hasExt "swift") source) (
            lib.fileset.unions excluded
          );
        };
        ios = if lib.versionOlder asked oldest then oldest else asked;
        # A module that leaves this out is compiled without Expo or React
        # Native, and fails if it turns out to need them.
        withExpo = lib.elem "ExpoModulesCore" dependencies;
        uses = map (used: modules.${used}) (lib.remove "ExpoModulesCore" dependencies);
      })
    );

  modules = lib.listToAttrs (
    lib.concatMap (
      module: lib.concatMap (folder: read "${module}/${folder}") (foldersIn (root + "/${module}"))
    ) (foldersIn root)
  );
in
modules
