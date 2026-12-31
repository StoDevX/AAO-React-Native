Pod::Spec.new do |s|
  s.name           = 'CaptionLogic'
  s.version        = '1.0.0'
  s.summary        = 'What the caption engine decides, without audio'
  s.description    = 'When to send a caption, retry a stream, call it music, or end a session, in Swift that needs nothing from Apple'
  s.authors        = { 'StoDevX' => 'allaboutolaf@frogpond.tech' }
  s.license        = { type: 'MIT' }
  s.homepage       = 'https://github.com/StoDevX/AAO-React-Native'
  s.platforms      = { :ios => '26.0' }
  s.source         = { git: 'https://github.com/StoDevX/AAO-React-Native.git', tag: s.version.to_s }
  s.static_framework = true

  s.source_files = '**/*.swift'
end
