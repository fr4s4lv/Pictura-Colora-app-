import Flutter
import UIKit
import UniformTypeIdentifiers
import Foundation
import ImageIO

public class PicturaNativoPlugin: NSObject, FlutterPlugin, UIDocumentPickerDelegate {
  private var accessi: [URL] = []
  private let localita = Localita()
  private var risultatoScelta: FlutterResult?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "pictura_nativo", binaryMessenger: registrar.messenger())
    let instance = PicturaNativoPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let path = args["path"] as? String ?? ""
    switch call.method {
    case "localita":
      localita.trova { nome in result(nome) }
    case "scegliCartella":
      scegliCartella(result)
    case "apriSegnalibro":
      apriSegnalibro(args["segnalibro"] as? String ?? "", result)
    case "mostraNelFinder":
      result(nil)
    case "scaricaCartella":
      DispatchQueue.global(qos: .utility).async {
        let n = PicturaNativoPlugin.scarica(URL(fileURLWithPath: path))
        DispatchQueue.main.async { result(n) }
      }
    case "segnalaModifica":
      DispatchQueue.global(qos: .utility).async {
        let coord = NSFileCoordinator(filePresenter: nil)
        var err: NSError?
        coord.coordinate(writingItemAt: URL(fileURLWithPath: path), options: .forMerging, error: &err) { _ in }
        DispatchQueue.main.async { result(nil) }
      }
    case "inPng":
      guard let data = (args["bytes"] as? FlutterStandardTypedData)?.data else {
        result(nil)
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let out = PicturaNativoPlugin.png(data)
        DispatchQueue.main.async { result(out.map { FlutterStandardTypedData(bytes: $0) }) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Segnalibri

  private func creaSegnalibro(_ url: URL) throws -> Data {
    return try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
  }

  private func risposta(_ url: URL, _ segnalibro: Data?) -> [String: Any] {
    var r: [String: Any] = ["path": url.path, "nome": url.lastPathComponent]
    if let s = segnalibro { r["segnalibro"] = s.base64EncodedString() }
    return r
  }

  private func apriSegnalibro(_ s: String, _ result: @escaping FlutterResult) {
    guard let data = Data(base64Encoded: s) else {
      result(nil)
      return
    }
    var scaduto = false
    do {
      let url = try URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &scaduto)
      if url.startAccessingSecurityScopedResource() { accessi.append(url) }
      let nuovo = scaduto ? (try? creaSegnalibro(url)) : nil
      result(risposta(url, nuovo))
    } catch {
      result(nil)
    }
  }

  private func concludiScelta(_ url: URL?) -> Any? {
    guard let url = url else { return nil }
    let ok = url.startAccessingSecurityScopedResource()
    if ok { accessi.append(url) }
    do {
      return risposta(url, try creaSegnalibro(url))
    } catch {
      return FlutterError(code: "segnalibro", message: error.localizedDescription, details: nil)
    }
  }

  private func scegliCartella(_ result: @escaping FlutterResult) {
    guard let vc = PicturaNativoPlugin.controllerInCima() else {
      result(nil)
      return
    }
    risultatoScelta = result
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.folder])
    picker.delegate = self
    picker.allowsMultipleSelection = false
    vc.present(picker, animated: true)
  }

  static func controllerInCima() -> UIViewController? {
    let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let finestre = scene.flatMap { $0.windows }
    var vc = (finestre.first { $0.isKeyWindow } ?? finestre.first)?.rootViewController
    while let p = vc?.presentedViewController { vc = p }
    return vc
  }

  // MARK: - Scaricamento dei file non ancora presenti

  static func scarica(_ url: URL) -> Int {
    let fm = FileManager.default
    var pendenti = 0
    let chiavi: [URLResourceKey] = [.isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey]
    if let en = fm.enumerator(at: url, includingPropertiesForKeys: chiavi, options: []) {
      for case let f as URL in en {
        let nome = f.lastPathComponent
        if nome.hasPrefix(".") && nome.hasSuffix(".icloud") {
          let vero = String(nome.dropFirst().dropLast(".icloud".count))
          try? fm.startDownloadingUbiquitousItem(at: f.deletingLastPathComponent().appendingPathComponent(vero))
          pendenti += 1
        } else if let v = try? f.resourceValues(forKeys: Set(chiavi)), v.isUbiquitousItem == true,
                  let st = v.ubiquitousItemDownloadingStatus, st != .current {
          try? fm.startDownloadingUbiquitousItem(at: f)
          pendenti += 1
        }
      }
    }
    // per gli altri servizi (Google Drive, OneDrive, Dropbox…): una lettura coordinata
    // della cartella chiede al servizio di renderne disponibile il contenuto
    let coord = NSFileCoordinator(filePresenter: nil)
    var err: NSError?
    coord.coordinate(readingItemAt: url, options: [], error: &err) { _ in }
    return pendenti
  }

  // MARK: - Immagini lette dal sistema (HEIC e altre)

  static func png(_ data: Data) -> Data? {
    guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
    let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any]
    let w = (props?[kCGImagePropertyPixelWidth] as? Int) ?? 0
    let h = (props?[kCGImagePropertyPixelHeight] as? Int) ?? 0
    let opzioni: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: max(1, max(w, h)),
      kCGImageSourceShouldCacheImmediately: true,
    ]
    guard let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opzioni as CFDictionary),
          let srgb = CGColorSpace(name: CGColorSpace.sRGB),
          let ctx = CGContext(data: nil, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: 0,
                              space: srgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
    guard let piatta = ctx.makeImage() else { return nil }
    let out = NSMutableData()
    guard let dest = CGImageDestinationCreateWithData(out as CFMutableData, "public.png" as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(dest, piatta, nil)
    guard CGImageDestinationFinalize(dest) else { return nil }
    return out as Data
  }
}

// MARK: - Scelta della cartella (come in Musicalia)
extension PicturaNativoPlugin {
  public func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    risultatoScelta?(concludiScelta(urls.first))
    risultatoScelta = nil
  }

  public func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    risultatoScelta?(nil)
    risultatoScelta = nil
  }
}
