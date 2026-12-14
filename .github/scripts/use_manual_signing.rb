# Switches the Runner target's Release build to manual signing with the
# App Store provisioning profile installed by the TestFlight workflow.
# Only the Runner target changes, so Swift packages and pods are left alone.
#
# Usage: ruby use_manual_signing.rb <project.xcodeproj> <team_id> <bundle_id> <profile_name>
require 'xcodeproj'

project_path, team_id, bundle_id, profile_name = ARGV
abort 'usage: use_manual_signing.rb <xcodeproj> <team_id> <bundle_id> <profile_name>' if ARGV.length != 4

project = Xcodeproj::Project.open(project_path)
target = project.targets.find { |t| t.name == 'Runner' } or abort 'Runner target not found'
config = target.build_configurations.find { |c| c.name == 'Release' } or abort 'Release config not found'

settings = config.build_settings
settings['CODE_SIGN_STYLE'] = 'Manual'
settings['DEVELOPMENT_TEAM'] = team_id
settings['PRODUCT_BUNDLE_IDENTIFIER'] = bundle_id
settings['CODE_SIGN_IDENTITY'] = 'Apple Distribution'
settings['CODE_SIGN_IDENTITY[sdk=iphoneos*]'] = 'Apple Distribution'
settings['PROVISIONING_PROFILE_SPECIFIER'] = profile_name

project.save
puts "Runner (Release): manual signing, team #{team_id}, bundle #{bundle_id}, profile \"#{profile_name}\""
