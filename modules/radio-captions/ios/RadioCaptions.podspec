Pod::Spec.new do |s|
  s.name           = 'RadioCaptions'
  s.version        = '1.0.0'
  s.summary        = 'Live captions for a radio stream, made on the device'
  s.description    = 'Expo module that gives JavaScript the caption engine'
  s.authors        = { 'StoDevX' => 'allaboutolaf@frogpond.tech' }
  s.license        = { type: 'MIT' }
  s.homepage       = 'https://github.com/StoDevX/AAO-React-Native'
  s.platforms      = { :ios => '26.0' }
  s.source         = { git: 'https://github.com/StoDevX/AAO-React-Native.git', tag: s.version.to_s }
  s.static_framework = true

  s.dependency 'CaptionLogic'
  s.dependency 'ExpoModulesCore'
  s.dependency 'RadioCaptionEngine'

  s.source_files = '**/*.swift'
end
