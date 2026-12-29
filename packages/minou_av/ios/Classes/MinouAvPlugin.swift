import AVFoundation
import AVKit
import Flutter
import UIKit

/// MinouFlix (iPhone) : lecteur d'Apple pour les directs HLS, avec mini-fenêtre (Picture in Picture).
/// iOS interdit à mpv (OpenGL) de dessiner en arrière-plan : seule une AVPlayerLayer peut passer en mini-fenêtre.
/// Un seul AVPlayer pour toute l'appli : un seul flux ouvert à la fois (abonnements à un écran).
/// Côté Dart : lib/exo_engine.dart (AvEngine, AvVideo). Événements « ev » au même format que le moteur ExoPlayer de la télé.
public final class MinouAvPlugin: NSObject, FlutterPlugin, AVPictureInPictureControllerDelegate {
  private let ch: FlutterMethodChannel
  private let player = AVPlayer()
  private weak var view: MinouAvView?
  private var pip: AVPictureInPictureController?
  private var id = 0              // moteur Dart à qui appartient le flux en cours
  private var bg = true           // réglage « écoute écran verrouillé »
  private var wantPlay = false    // lecture demandée (par l'appli ou la mini-fenêtre)
  private var first = false       // première image signalée pour ce flux
  private var pipOn = false
  private var restoring = false   // retour dans l'appli depuis la mini-fenêtre (pas une fermeture)
  private var fill = false
  private var tick: Timer?
  private var obs: [NSKeyValueObservation] = []
  private var readyObs: NSKeyValueObservation?
  private var statusObs: NSKeyValueObservation?
  private var itemNc: [NSObjectProtocol] = []
  private var lastSize = CGSize.zero

  init(channel: FlutterMethodChannel) {
    ch = channel
    super.init()
    let c = NotificationCenter.default
    c.addObserver(self, selector: #selector(toBack), name: UIApplication.didEnterBackgroundNotification, object: nil)
    c.addObserver(self, selector: #selector(toFront), name: UIApplication.willEnterForegroundNotification, object: nil)
    c.addObserver(self, selector: #selector(toBack), name: UIScene.didEnterBackgroundNotification, object: nil)
    c.addObserver(self, selector: #selector(toFront), name: UIScene.willEnterForegroundNotification, object: nil)
    statusObs = player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
      DispatchQueue.main.async { self?.checkFirst() }
    }
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let ch = FlutterMethodChannel(name: "minou/av", binaryMessenger: registrar.messenger())
    let p = MinouAvPlugin(channel: ch)
    registrar.addMethodCallDelegate(p, channel: ch)
    registrar.register(MinouAvFactory(plugin: p), withId: "minou/avview")
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let a = call.arguments as? [String: Any] ?? [:]
    let callId = (a["id"] as? NSNumber)?.intValue
    switch call.method {
    case "open":
      open(a)
      result(nil)
    case "play":
      wantPlay = true
      player.play()
      result(nil)
    case "pause":
      wantPlay = false
      player.pause()
      result(nil)
    case "seek":
      let ms = (a["ms"] as? NSNumber)?.doubleValue ?? 0
      player.seek(to: CMTime(seconds: max(0, ms) / 1000, preferredTimescale: 1000))
      result(nil)
    case "rate":
      let v = (a["v"] as? NSNumber)?.floatValue ?? 1
      if wantPlay { player.rate = v }
      result(nil)
    case "volume":
      player.volume = (a["v"] as? NSNumber)?.floatValue ?? 1
      result(nil)
    case "fill":
      fill = (a["on"] as? Bool) ?? false
      view?.v.playerLayer.videoGravity = fill ? .resizeAspectFill : .resizeAspect
      result(nil)
    case "pip":
      result(startPip())
    case "stop":
      if callId == nil || callId == id { release() }
      result(nil)
    case "dispose":
      if callId == nil || callId == id {
        if pipOn { pip?.stopPictureInPicture() }
        release()
        id = 0
      }
      result(nil)
    case "stats":
      var m: [String: Any] = [:]
      if let e = player.currentItem?.accessLog()?.events.last {
        if e.observedBitrate.isFinite { m["net"] = e.observedBitrate }
        if e.indicatedBitrate.isFinite { m["vbr"] = e.indicatedBitrate }
        m["drop"] = e.numberOfDroppedVideoFrames
      }
      result(m)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // ---- flux ----

  private func open(_ a: [String: Any]) {
    release()
    id = (a["id"] as? NSNumber)?.intValue ?? 0
    bg = (a["bg"] as? Bool) ?? true
    guard let s = a["url"] as? String, let u = URL(string: s) else {
      send(["t": "err", "msg": "AVPlayer : adresse invalide"])
      return
    }
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .moviePlayback, options: [])
    try? session.setActive(true)
    var opts: [String: Any] = [:]
    if let ua = a["ua"] as? String, !ua.isEmpty {
      opts["AVURLAssetHTTPHeaderFieldsKey"] = ["User-Agent": ua]
      if #available(iOS 16.0, *) { opts[AVURLAssetHTTPUserAgentKey] = ua }
    }
    let item = AVPlayerItem(asset: AVURLAsset(url: u, options: opts))
    let buf = (a["buf"] as? NSNumber)?.doubleValue ?? 0
    if buf > 0 { item.preferredForwardBufferDuration = buf }
    first = false
    lastSize = .zero
    obs = [
      item.observe(\.status, options: [.new]) { [weak self] it, _ in
        DispatchQueue.main.async { self?.onStatus(it) }
      },
      item.observe(\.presentationSize, options: [.new]) { [weak self] it, _ in
        DispatchQueue.main.async { self?.onSize(it) }
      },
    ]
    let c = NotificationCenter.default
    itemNc = [
      c.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
        self?.send(["t": "done"])
      },
      c.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) { [weak self] n in
        let e = n.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
        self?.send(["t": "err", "msg": "AVPlayer : \(e?.localizedDescription ?? "lecture interrompue")"])
      },
    ]
    player.replaceCurrentItem(with: item)
    let start = (a["start"] as? NSNumber)?.doubleValue ?? 0
    if start > 0 { player.seek(to: CMTime(seconds: start / 1000, preferredTimescale: 1000)) }
    attachLayer()
    wantPlay = true
    player.play()
    tick = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.report() }
  }

  /// ferme le flux : plus aucune connexion au fournisseur
  private func release() {
    tick?.invalidate()
    tick = nil
    obs.forEach { $0.invalidate() }
    obs = []
    itemNc.forEach { NotificationCenter.default.removeObserver($0) }
    itemNc = []
    player.pause()
    player.replaceCurrentItem(with: nil)
    wantPlay = false
    first = false
  }

  private func onStatus(_ it: AVPlayerItem) {
    guard it === player.currentItem else { return }
    if it.status == .failed {
      send(["t": "err", "msg": "AVPlayer : \(it.error?.localizedDescription ?? "format non pris en charge")"])
    } else if it.status == .readyToPlay {
      checkFirst()
    }
  }

  private func onSize(_ it: AVPlayerItem) {
    guard it === player.currentItem else { return }
    let s = it.presentationSize
    guard s.width > 0, s.height > 0, s != lastSize else { return }
    lastSize = s
    send(["t": "size", "w": Int(s.width), "h": Int(s.height)])
  }

  /// première image : couche prête à afficher (ou lecture en cours si la vue n'est pas là)
  private func checkFirst() {
    guard !first, let it = player.currentItem, it.status == .readyToPlay else { return }
    if let l = view?.v.playerLayer, l.player === player, !l.isReadyForDisplay, player.timeControlStatus != .playing { return }
    first = true
    send(["t": "first"])
  }

  private static func ms(_ t: CMTime) -> Int {
    let s = CMTimeGetSeconds(t)
    return s.isFinite && s > 0 ? Int(s * 1000) : 0
  }

  private func report() {
    guard let it = player.currentItem else { return }
    let now = it.currentTime()
    let pos = MinouAvPlugin.ms(now)
    let dur = it.duration.isNumeric ? MinouAvPlugin.ms(it.duration) : 0      // direct : durée inconnue
    var buf = pos
    for r in it.loadedTimeRanges {
      let tr = r.timeRangeValue
      if CMTimeRangeContainsTime(tr, time: now) { buf = MinouAvPlugin.ms(CMTimeRangeGetEnd(tr)) }
    }
    let st = player.timeControlStatus
    let wait = st == .waitingToPlayAtSpecifiedRate || it.status != .readyToPlay
    send(["t": "p", "pos": pos, "dur": dur, "buf": buf, "play": st != .paused, "wait": wait])
    checkFirst()
  }

  private func send(_ m: [String: Any]) {
    var m = m
    m["id"] = id
    ch.invokeMethod("ev", arguments: m)
  }

  // ---- vue et mini-fenêtre ----

  func attach(_ v: MinouAvView) {
    view = v
    v.v.playerLayer.videoGravity = fill ? .resizeAspectFill : .resizeAspect
    attachLayer()
    readyObs = v.v.playerLayer.observe(\.isReadyForDisplay, options: [.new]) { [weak self] _, _ in
      DispatchQueue.main.async { self?.checkFirst() }
    }
    guard AVPictureInPictureController.isPictureInPictureSupported(), pip?.playerLayer !== v.v.playerLayer else { return }
    pip = AVPictureInPictureController(playerLayer: v.v.playerLayer)
    pip?.delegate = self
    if #available(iOS 14.2, *) { pip?.canStartPictureInPictureAutomaticallyFromInline = true }      // appli quittée pendant le direct : mini-fenêtre
  }

  func setFillFromView(_ on: Bool) { fill = on }

  private func attachLayer() {
    if let l = view?.v.playerLayer, l.player !== player { l.player = player }
  }

  private func startPip() -> Bool {
    guard let p = pip, player.currentItem != nil, p.isPictureInPicturePossible else { return false }
    attachLayer()
    p.startPictureInPicture()
    return true
  }

  @objc private func toBack() {
    guard player.currentItem != nil else { return }
    // la mini-fenêtre démarre en quittant l'appli : on lui laisse le temps. Sinon (écran verrouillé), son seul si le réglage le permet :
    // iOS met en pause une vidéo reliée à une couche visible, on détache donc l'image.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
      guard let self = self, self.player.currentItem != nil, !self.pipOn, self.bg,
            UIApplication.shared.applicationState == .background else { return }
      self.view?.v.playerLayer.player = nil
      if self.wantPlay { self.player.play() }
    }
  }

  @objc private func toFront() {
    guard player.currentItem != nil else { return }
    attachLayer()
    if wantPlay && !pipOn && player.timeControlStatus == .paused { player.play() }
  }

  public func pictureInPictureControllerWillStartPictureInPicture(_ c: AVPictureInPictureController) {
    pipOn = true
    attachLayer()
    send(["t": "pip", "on": true])
  }

  public func pictureInPictureController(_ c: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error) {
    pipOn = false
    send(["t": "pip", "on": false])
    toBack()
  }

  public func pictureInPictureController(_ c: AVPictureInPictureController, restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
    restoring = true
    attachLayer()
    completionHandler(true)
  }

  public func pictureInPictureControllerDidStopPictureInPicture(_ c: AVPictureInPictureController) {
    pipOn = false
    send(["t": "pip", "on": false])
    let back = restoring
    restoring = false
    // fermée (croix) alors que l'appli est quittée : on libère le flux, l'appli le rouvrira au retour
    if !back && UIApplication.shared.applicationState == .background && player.currentItem != nil {
      release()
      send(["t": "released"])
    }
  }
}

/// vue dont la couche est une AVPlayerLayer (image d'AVPlayer, condition de la mini-fenêtre)
final class MinouPlayerView: UIView {
  override class var layerClass: AnyClass { return AVPlayerLayer.self }
  var playerLayer: AVPlayerLayer { return layer as! AVPlayerLayer }
}

final class MinouAvView: NSObject, FlutterPlatformView {
  let v: MinouPlayerView

  init(frame: CGRect, fill: Bool, plugin: MinouAvPlugin) {
    v = MinouPlayerView(frame: frame)
    v.backgroundColor = .black
    v.isUserInteractionEnabled = false      // les gestes restent à Flutter (commandes du lecteur)
    super.init()
    plugin.setFillFromView(fill)
    plugin.attach(self)
  }

  func view() -> UIView { return v }
}

final class MinouAvFactory: NSObject, FlutterPlatformViewFactory {
  private let plugin: MinouAvPlugin

  init(plugin: MinouAvPlugin) {
    self.plugin = plugin
    super.init()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    let fill = ((args as? [String: Any])?["fill"] as? Bool) ?? false
    return MinouAvView(frame: frame, fill: fill, plugin: plugin)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}
