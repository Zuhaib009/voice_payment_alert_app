import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var nativeChannel: MoneyReaderNativeChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "MoneyReaderNative") {
      nativeChannel = MoneyReaderNativeChannel(messenger: registrar.messenger())
    }
  }
}

/// iOS side of the "money_reader/native" channel.
///
/// iOS does not let third-party apps read SMS or other apps' notifications, so
/// only status and text-to-speech are implemented here. Messages are pasted
/// into the app and parsed in Dart (lib/processing/local_transaction_processor.dart).
final class MoneyReaderNativeChannel: NSObject, AVSpeechSynthesizerDelegate {
  private let channel: FlutterMethodChannel
  private let synthesizer = AVSpeechSynthesizer()

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "money_reader/native", binaryMessenger: messenger)
    super.init()
    synthesizer.delegate = self
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getStatus":
      result([
        "platform": "ios",
        "ttsAvailable": !AVSpeechSynthesisVoice.speechVoices().isEmpty,
        "urduVoiceAvailable": voice(for: "ur-PK") != nil,
      ])
    case "speak":
      result(speak(call.arguments as? [String: Any] ?? [:]))
    case "getVoices":
      let language = (call.arguments as? [String: Any])?["language"] as? String ?? "en"
      result(AVSpeechSynthesisVoice.speechVoices()
        .filter { $0.language.hasPrefix(language) }
        .map { voice in
          [
            "name": voice.identifier,
            "locale": voice.language,
            "gender": Self.genderName(voice),
            "networkRequired": false,
          ] as [String: Any]
        })
    case "openTtsSettings":
      result(false)
    case "isSpeaking":
      result(synthesizer.isSpeaking)
    case "stopSpeaking":
      synthesizer.stopSpeaking(at: .immediate)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func genderName(_ voice: AVSpeechSynthesisVoice) -> String {
    if #available(iOS 13.0, *) {
      switch voice.gender {
      case .male: return "male"
      case .female: return "female"
      default: return "unknown"
      }
    }
    return "unknown"
  }

  /// Exact locale first, then any voice of the same language.
  private func voice(for tag: String) -> AVSpeechSynthesisVoice? {
    if let exact = AVSpeechSynthesisVoice(language: tag) { return exact }
    let language = tag.split(separator: "-").first.map(String.init) ?? tag
    return AVSpeechSynthesisVoice.speechVoices().first { $0.language.hasPrefix(language) }
  }

  /// The user's chosen voice, else a voice of the wanted gender (best quality
  /// first), else any voice of the language. Returns the pitch that makes the
  /// voice sound like the wanted gender when no matching voice exists.
  private func voice(for tag: String, gender: String, name: String?) -> (AVSpeechSynthesisVoice?, Float) {
    if let name = name, let chosen = AVSpeechSynthesisVoice(identifier: name) { return (chosen, 1.0) }
    let language = tag.split(separator: "-").first.map(String.init) ?? tag
    let candidates = AVSpeechSynthesisVoice.speechVoices()
      .filter { $0.language.hasPrefix(language) }
      .sorted { ($0.language == tag ? 1 : 0, $0.quality.rawValue) > ($1.language == tag ? 1 : 0, $1.quality.rawValue) }
    if let match = candidates.first(where: { Self.genderName($0) == gender }) { return (match, 1.0) }
    guard let fallback = candidates.first ?? voice(for: tag) else { return (nil, 1.0) }
    let actual = Self.genderName(fallback)
    if gender == "male" && actual != "male" { return (fallback, 0.75) }
    if gender == "female" && actual == "male" { return (fallback, 1.25) }
    return (fallback, 1.0)
  }

  private func speak(_ args: [String: Any]) -> Bool {
    guard var text = args["text"] as? String, !text.isEmpty else { return false }
    let tag = args["language"] as? String ?? "en-US"
    let gender = args["gender"] as? String ?? "female"
    var (selected, pitch) = voice(for: tag, gender: gender, name: args["voiceName"] as? String)
    if selected == nil, let fallback = args["fallbackText"] as? String {
      text = fallback
      (selected, pitch) = voice(for: "en-US", gender: gender, name: nil)
    }

    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
    try? session.setActive(true)

    let utterance = AVSpeechUtterance(string: text)
    utterance.voice = selected
    let rate = (args["rate"] as? Double).map(Float.init) ?? 1.0
    utterance.rate = min(max(AVSpeechUtteranceDefaultSpeechRate * rate, AVSpeechUtteranceMinimumSpeechRate),
                         AVSpeechUtteranceMaximumSpeechRate)
    utterance.volume = (args["volume"] as? Double).map(Float.init) ?? 1.0
    utterance.pitchMultiplier = pitch
    // Pause after each announcement so consecutive ones are heard separately.
    utterance.postUtteranceDelay = 0.6
    // AVSpeechSynthesizer queues utterances and plays each one to the end
    // before starting the next, with its own voice and pitch, so several
    // announcements are spoken strictly one after another in arrival order.
    synthesizer.speak(utterance)
    return true
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    deactivateIfIdle()
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    deactivateIfIdle()
  }

  private func deactivateIfIdle() {
    guard !synthesizer.isSpeaking else { return }
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }
}
