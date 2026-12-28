# A pod's headers, laid out as CocoaPods does for whoever includes them.
#
# CocoaPods puts a pod's headers in one folder, or one named by the podspec
# inside it, and drops the folders they came from unless it says to keep them.
# Xcode finds a pod's own headers by bare name as well.
{ jq, runCommand }:
{
  name,
  # The folder its podspec is in, and what podspec.nix read from that
  package,
  spec,
}:
runCommand "headers-${name}" { nativeBuildInputs = [ jq ]; } ''
  mkdir -p $out/pods/${name} $out/by-name
  jq -r '.parts[] | (.header_dir // "") as $dir | .header_mappings_dir as $keep | .headers[] |
    . as $header | [$header, ($dir + "/" + (if $keep and startswith($keep + "/")
      then ltrimstr($keep + "/") else split("/")[-1] end))] | @tsv' ${spec} |
    while IFS=$'\t' read -r header place; do
      mkdir -p "$out/pods/${name}/$(dirname "$place")"
      ln -sf "${package}/$header" "$out/pods/${name}/$place"
      ln -sf "${package}/$header" $out/by-name/
    done
''
