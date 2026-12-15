# Standalone native UI runner; never modifies the production Flutter project.
require 'xcodeproj'
root = File.expand_path('..', __dir__)
path = File.join(root, '.cache/ios-signin-qa/SigninQA.xcodeproj')
project = Xcodeproj::Project.new(path)
target = project.new_target(:ui_test_bundle, 'SigninUITests', :ios, '16.0')
target.build_configurations.each do |configuration|
  configuration.build_settings['PRODUCT_NAME'] = 'SigninUITests'
  configuration.build_settings['PRODUCT_MODULE_NAME'] = 'SigninUITests'
  configuration.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.asodya.certifications.SigninQA'
  configuration.build_settings['SWIFT_VERSION'] = '5.0'
  configuration.build_settings['GENERATE_INFOPLIST_FILE'] = 'YES'
  configuration.build_settings['CODE_SIGNING_ALLOWED'] = 'NO'
  configuration.build_settings['TARGETED_DEVICE_FAMILY'] = '1,2'
end
reference = project.main_group.new_file(File.join(root, 'ios/AppleSigninUITests/SigninUITests.swift'))
target.source_build_phase.add_file_reference(reference)
scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(target)
scheme.add_test_target(target)
scheme.test_action.build_configuration = 'Debug'
scheme.save_as(project.path, 'SigninQA', true)
project.save
