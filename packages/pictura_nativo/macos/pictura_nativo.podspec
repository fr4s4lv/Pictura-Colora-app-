Pod::Spec.new do |s|
  s.name             = 'pictura_nativo'
  s.version          = '1.0.0'
  s.summary          = 'Funzioni native di Pictura.'
  s.description      = 'Cartelle sincronizzate, segnalibri, Finder, iCloud e immagini lette dal sistema.'
  s.homepage         = 'https://github.com/fr4s4lv/Pictura-Colora-app-'
  s.license          = { :type => 'MIT' }
  s.author           = { 'Pictura' => 'pictura@users.noreply.github.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'FlutterMacOS'
  s.frameworks       = 'CoreLocation'
  s.platform         = :osx, '11.0'
  s.swift_version    = '5.0'
end
