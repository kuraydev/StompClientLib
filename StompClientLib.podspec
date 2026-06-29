#
# Be sure to run `pod lib lint StompClientLib.podspec' to ensure this is a
# valid spec before submitting.
#
# Any lines starting with a # are optional, but their use is encouraged
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html
#

Pod::Spec.new do |s|
  s.name             = 'StompClientLib'
  s.version          = '1.4.1'
  s.summary          = 'Simple STOMP client library for iOS. Swift 5 with Objective-C run-time compatibility.'
  s.swift_versions   = ['5.0']

# This description is used to generate tags and improve search results.
#   * Think: What does it do? Why did you write it? What is the focus?
#   * Try to keep it short, snappy and to the point.
#   * Write the description between the DESC delimiters below.
#   * Finally, don't worry about the indent, CocoaPods strips it!

  s.description      = <<-DESC
Simple STOMP client library for iOS, written in Swift with Objective-C run-time compatibility. The STOMP protocol lets your app subscribe/unsubscribe to topics over a WebSocket connection and send, receive, ack, and receipt messages (STOMP 1.1 / 1.2).
                       DESC

  s.homepage         = 'https://github.com/kuraydev/StompClientLib'
  # s.screenshots    = 'www.example.com/screenshots_1', 'www.example.com/screenshots_2'
  s.license          = { :type => 'MIT', :file => 'LICENSE' }
  s.author           = { 'FreakyCoder' => 'kurayogun@gmail.com' }
  s.source           = { :git => 'https://github.com/kuraydev/StompClientLib.git', :tag => s.version.to_s }

  s.ios.deployment_target = '12.0'

  s.source_files = 'StompClientLib/Classes/**/*'

  # Ship the App Store privacy manifest alongside the pod.
  s.resource_bundles = {
    'StompClientLib' => ['StompClientLib/PrivacyInfo.xcprivacy']
  }

  s.dependency 'SocketRocket', '~> 0.5'
end
