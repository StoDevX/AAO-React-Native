Pod::Spec.new do |s|
  s.name           = 'CampusAnswers'
  s.version        = '1.0.0'
  s.summary        = 'Answers questions about campus without JavaScript'
  s.description    = 'Expo module that tells Siri and Spotlight which campus to answer for, wrapping the Swift that fetches the campus’s hours, dictionary and bus times and reads them'
  s.authors        = { 'StoDevX' => 'allaboutolaf@frogpond.tech' }
  s.license        = { type: 'MIT' }
  s.homepage       = 'https://github.com/StoDevX/AAO-React-Native'
  s.platforms      = { :ios => '26.0' }
  s.source         = { git: 'https://github.com/StoDevX/AAO-React-Native.git', tag: s.version.to_s }
  s.static_framework = true

  s.dependency 'ExpoModulesCore'

  s.source_files = '**/*.swift'
  # Compiled into the app itself by plugins/with-app-intents.ts.
  s.exclude_files = 'AppTarget/**/*'
end
