.tap do |spec|
  # Added by nix/ios/project.nix: Nix compiled this pod's sources, so CocoaPods
  # links that library in their place and keeps only the headers. With nothing
  # at all to compile it would leave out the pod's module, hence the empty file.
  spec.source_files = Array(spec.attributes_hash['source_files']) + ['Empty.cxx']
  spec.vendored_libraries = Array(spec.attributes_hash['vendored_libraries']) + ["lib#{spec.name}Nix.a"]
  # A subspec does not take these on from the pod.
  [spec, *spec.recursive_subspecs].each do |part|
    part.exclude_files = Array(part.attributes_hash['exclude_files']) + ['**/*.{c,cc,cpp,m,mm}']
  end
end
