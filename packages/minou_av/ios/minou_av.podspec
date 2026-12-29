Pod::Spec.new do |s|
  s.name             = 'minou_av'
  s.version          = '0.0.1'
  s.summary          = 'AVPlayer et mini-fenêtre pour MinouFlix.'
  s.homepage         = 'https://github.com/fearleck54/minouflix'
  s.license          = { :type => 'MIT' }
  s.author           = { 'MinouFlix' => 'contact@fearleck.org' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '13.0'
  s.frameworks       = 'AVFoundation', 'AVKit'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version    = '5.0'
end
