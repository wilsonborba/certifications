# QA-only target generation. The committed production project is not modified.
require 'xcodeproj'
root = File.expand_path('..', __dir__)
project = Xcodeproj::Project.open(File.join(root, 'ios/Runner.xcodeproj'))
runner = project.targets.find { |target| target.name == 'Runner' }
target = project.new_target(:ui_test_bundle, 'AppleLinkUITests', :ios, '16.4')
target.add_dependency(runner)
target.build_configurations.each do |configuration|
  configuration.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.asodya.certifications.AppleLinkUITests'
  configuration.build_settings['TEST_TARGET_NAME'] = 'Runner'
  configuration.build_settings['SWIFT_VERSION'] = '5.0'
  configuration.build_settings['GENERATE_INFOPLIST_FILE'] = 'YES'
  configuration.build_settings['CODE_SIGNING_ALLOWED'] = 'NO'
end
file = project.main_group.new_file(File.join(root, 'ios/AppleLinkUITests/AppleLinkUITests.swift'))
target.source_build_phase.add_file_reference(file)
scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(runner)
scheme.add_test_target(target)
scheme.test_action.build_configuration = 'Debug'
scheme.save_as(project.path, 'AppleLinkQA', true)
project.save
