import UIKit
import Flutter
import flutter_downloader
import AVFoundation
import MediaPlayer
import Intents

@main
@objc class AppDelegate: FlutterAppDelegate {

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        // Register flutter_downloader callback
        FlutterDownloaderPlugin.setPluginRegistrantCallback(registerPlugins)

        // CRITICAL: Set up audio session and remote control events EARLY
        // This must happen before CarPlay connects for Now Playing to work
        setupAudioForCarPlay()

        // NOTE: CarPlayNowPlayingChannel is registered in SceneDelegate
        // because that's where the active Flutter engine lives in scene-based apps

        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    private func setupAudioForCarPlay() {
        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.playback, mode: .spokenAudio, options: [.allowAirPlay, .allowBluetoothA2DP])
            try audioSession.setActive(true)
            NSLog("[AppDelegate] Audio session configured for CarPlay")
        } catch {
            NSLog("[AppDelegate] Failed to configure audio session: \(error)")
        }

        // Begin receiving remote control events - required for CarPlay Now Playing
        UIApplication.shared.beginReceivingRemoteControlEvents()
        NSLog("[AppDelegate] Remote control events enabled")

        // Pre-populate Now Playing with the last playing episode when available
        // so CarPlay Dashboard and AirPods show real episode metadata from cold start.
        var nowPlayingInfo = [String: Any]()
        if let saved = UserDefaults.standard.dictionary(forKey: PinepodsAudioPlayer.lastPlayingDefaultsKey),
           let title = saved["title"] as? String, !title.isEmpty {
            let artist = saved["artist"] as? String ?? "PinePods"
            let durationSec = (saved["duration"] as? Int).map { Double($0) / 1000.0 } ?? 0
            let elapsedSec = Double(saved["positionMs"] as? Int ?? 0) / 1000.0
            nowPlayingInfo[MPMediaItemPropertyTitle] = title
            nowPlayingInfo[MPMediaItemPropertyArtist] = artist
            nowPlayingInfo[MPMediaItemPropertyAlbumTitle] = artist
            nowPlayingInfo[MPMediaItemPropertyPlaybackDuration] = durationSec
            nowPlayingInfo[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsedSec
            nowPlayingInfo[MPMediaItemPropertyMediaType] = MPMediaType.podcast.rawValue
        } else {
            nowPlayingInfo[MPMediaItemPropertyTitle] = "PinePods"
            nowPlayingInfo[MPMediaItemPropertyArtist] = "Podcast Player"
        }
        nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
        MPNowPlayingInfoCenter.default().playbackState = .paused
        NSLog("[AppDelegate] Initial now playing info configured")
    }

    override func application(
        _ application: UIApplication,
        continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void
    ) -> Bool {
        if PinepodsAudioPlayer.handleUserActivity(userActivity) {
            return true
        }
        return super.application(application, continue: userActivity, restorationHandler: restorationHandler)
    }
}

private func registerPlugins(registry: FlutterPluginRegistry) {
    if (!registry.hasPlugin("FlutterDownloaderPlugin")) {
        FlutterDownloaderPlugin.register(with: registry.registrar(forPlugin: "FlutterDownloaderPlugin")!)
    }
}
