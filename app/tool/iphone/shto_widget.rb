# E shton widget-in te projekti iOS që e krijon `flutter create`. Nis nga dosja app: ruby tool/iphone/shto_widget.rb 1.0.0 7 (adresa e serverit: API=…)
require 'fileutils'
require 'xcodeproj'

version, build = ARGV
emri = 'GjithckaWidget'
dosja = "ios/#{emri}"
FileUtils.mkdir_p(dosja)
FileUtils.cp(Dir['tool/iphone/widget/*.{swift,plist}'], dosja)
fontet = %w[GNKTitull GNKLogo GNKTekst GNKFort].map { |f| "#{f}.ttf" }
fontet.each { |f| FileUtils.cp("tool/iphone/widget/#{f}", dosja) }
plist = "#{dosja}/Info.plist"
File.write(plist, File.read(plist).sub('__SERVERI__', ENV['API'].to_s))

p = Xcodeproj::Project.open('ios/Runner.xcodeproj')
runner = p.targets.find { |t| t.name == 'Runner' }
abort 'Widget-i ekziston tashmë' if p.targets.any? { |t| t.name == emri }

t = p.new_target(:app_extension, emri, :ios, '16.2', nil, :swift)
t.frameworks_build_phase.files.to_a.each(&:remove_from_project)
g = p.main_group.new_group(emri, emri)
swift = Dir["#{dosja}/*.swift"].sort.map { |f| g.new_file(File.basename(f)) }
g.new_file('Info.plist')
t.add_file_references(swift)
t.add_resources(fontet.map { |f| g.new_file(f) })
# Modeli dhe karta duhen edhe te aplikacioni
runner.add_file_references(swift.select { |f| %w[Porosia.swift Veprimtaria.swift].include?(f.path) })

t.build_configurations.each do |c|
  c.build_settings.merge!(
    'PRODUCT_NAME' => '$(TARGET_NAME)', 'PRODUCT_BUNDLE_IDENTIFIER' => 'com.besnikbegunca.gjithcka.widget',
    'INFOPLIST_FILE' => "#{emri}/Info.plist", 'GENERATE_INFOPLIST_FILE' => 'NO', 'SWIFT_VERSION' => '5.0',
    'IPHONEOS_DEPLOYMENT_TARGET' => '16.2', 'TARGETED_DEVICE_FAMILY' => '1', 'SKIP_INSTALL' => 'YES',
    'APPLICATION_EXTENSION_API_ONLY' => 'YES', 'MARKETING_VERSION' => version, 'CURRENT_PROJECT_VERSION' => build,
    'CODE_SIGN_STYLE' => 'Automatic', 'ENABLE_BITCODE' => 'NO',
    'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks']
  )
end

runner.add_dependency(t)
fut = runner.new_copy_files_build_phase('Embed Foundation Extensions')
fut.symbol_dst_subfolder_spec = :plug_ins
fut.add_file_reference(t.product_reference).settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
# Para "Thin Binary", përndryshe Xcode ankohet për cikël
thin = runner.build_phases.index { |f| f.respond_to?(:name) && f.name == 'Thin Binary' }
runner.build_phases.move(fut, thin) if thin
p.save
puts "Widget-i u shtua: #{version} (#{build})"
