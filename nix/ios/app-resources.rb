# Writes what Xcode makes of the app's settings: its Info.plist and the resource
# bundles its pods ask for.
#
#   ruby app-resources.rb <ios folder> <icons' Info.plist> <build-time project folder> <app> <entitlements>
require 'fileutils'
require 'pathname'
require 'xcodeproj'

ios, icons, built_in, app, entitlements = ARGV

# Fills in $(NAME) and ${NAME}, which must all be known
def expand(value, settings)
  case value
  when Hash then value.transform_values { |inner| expand(inner, settings) }
  when Array then value.map { |inner| expand(inner, settings) }
  when String then value.gsub(/\$[({](\w+)[)}]/) { settings.fetch(Regexp.last_match(1)) }
  else value
  end
end

def platform(oldest)
  {
    'CFBundleSupportedPlatforms' => ['iPhoneSimulator'],
    'MinimumOSVersion' => oldest,
    'UIDeviceFamily' => [1, 2],
  }
end

# A target's own settings over its project's
def settings(target)
  [target.project, target].map { |from| from.build_configurations.find { |one| one.name == 'Debug' }.build_settings }.reduce(:merge)
end

project = Xcodeproj::Project.open(File.join(ios, 'AllAboutAnything.xcodeproj'))
target = project.targets.find { |one| one.name == 'AllAboutAnything' }
chosen = settings(target)
info = expand(
  Xcodeproj::Plist.read_from_path(File.join(ios, chosen.fetch('INFOPLIST_FILE'))),
  'DEVELOPMENT_LANGUAGE' => project.root_object.development_region,
  'EXECUTABLE_NAME' => target.name,
  'PRODUCT_BUNDLE_IDENTIFIER' => chosen.fetch('PRODUCT_BUNDLE_IDENTIFIER'),
  'PRODUCT_BUNDLE_PACKAGE_TYPE' => 'APPL',
  'PRODUCT_MODULE_NAME' => target.name,
  'PRODUCT_NAME' => target.name,
  'RCT_METRO_PORT' => '',
)
info.merge!(Xcodeproj::Plist.read_from_path(icons), platform(chosen.fetch('IPHONEOS_DEPLOYMENT_TARGET')))
Xcodeproj::Plist.write_to_path(info, File.join(app, 'Info.plist'))
# Who the app is to iOS's services. Without it Spotlight files what the app
# indexes under the program's name, where a search of the app finds nothing.
Xcodeproj::Plist.write_to_path(
  { 'application-identifier' => "#{chosen.fetch('DEVELOPMENT_TEAM')}.#{info.fetch('CFBundleIdentifier')}" },
  entitlements,
)

Xcodeproj::Project.open(File.join(ios, 'Pods/Pods.xcodeproj')).native_targets.each do |bundle|
  next unless bundle.product_type == 'com.apple.product-type.bundle'

  chosen = settings(bundle)
  name = chosen.fetch('PRODUCT_NAME')
  folder = File.join(app, "#{name}.bundle")
  FileUtils.mkdir_p(folder)
  bundle.resources_build_phase.files.each do |file|
    # The project remembers the folder it was made in.
    path = file.file_ref.real_path.to_s.sub(%r{\A#{Regexp.escape(built_in)}/}, "#{File.dirname(ios)}/")
    FileUtils.cp_r(path, folder)
  end
  info = expand(
    Xcodeproj::Plist.read_from_path(File.join(ios, 'Pods', chosen.fetch('INFOPLIST_FILE'))),
    'PODS_DEVELOPMENT_LANGUAGE' => 'en',
    # As Xcode names a bundle without an identifier of its own
    'PRODUCT_BUNDLE_IDENTIFIER' => chosen['PRODUCT_BUNDLE_IDENTIFIER'] || "org.cocoapods.#{name.tr('_', '-')}",
    'PRODUCT_NAME' => name,
  )
  info.delete('NSPrincipalClass') if info['NSPrincipalClass'] == ''
  info.merge!(platform(chosen.fetch('IPHONEOS_DEPLOYMENT_TARGET')))
  Xcodeproj::Plist.write_to_path(info, File.join(folder, 'Info.plist'))
end
