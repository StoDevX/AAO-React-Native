# Prints what CocoaPods would compile for one pod, as JSON: its files, header
# folders and compiler settings, worked out from the podspec alone.
#
#   ruby podspec.rb <react-native package> <podspec>
#
# Run it in the app's ios folder, since some podspecs look there for the app's
# package.json and node_modules, and with what the Podfile puts in ENV.
require 'json'
require 'cocoapods'
require File.join(ARGV[0], 'scripts/react_native_pods.rb')

Pod::Config.instance.installation_root = Pathname.pwd
podspec = Pathname.new(ARGV[1]).realpath
root = podspec.dirname
spec = Pod::Specification.from_file(podspec)
files = Pod::Sandbox::PathList.new(root)
relative = ->(paths) { paths.map { |path| path.relative_path_from(root).to_s }.sort }

specs = [spec] + spec.recursive_subspecs.reject(&:non_library_specification?)

puts JSON.pretty_generate(
  name: spec.name,
  version: spec.version.to_s,
  parts: specs.map do |part|
    consumer = part.consumer(:ios)
    accessor = Pod::Sandbox::FileAccessor.new(files, consumer)
    # pod.nix and swift-module.nix compile everything with ARC, and with no
    # prefix header but CocoaPods' own.
    abort "#{part.name} has files without ARC, which Nix does not compile" unless consumer.requires_arc == true
    abort "#{part.name} has a prefix header, which Nix does not include" if consumer.prefix_header_contents || consumer.prefix_header_file
    {
      name: part.name,
      sources: relative.(accessor.source_files - accessor.headers),
      headers: relative.(accessor.headers),
      private_headers: relative.(accessor.headers - accessor.public_headers),
      header_dir: consumer.header_dir,
      header_mappings_dir: consumer.header_mappings_dir,
      compiler_flags: consumer.compiler_flags,
      settings: consumer.pod_target_xcconfig,
    }
  end,
)
