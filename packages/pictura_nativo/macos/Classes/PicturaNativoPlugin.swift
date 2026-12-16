#if os(iOS)
import Flutter
import UIKit
import UniformTypeIdentifiers
#else
import FlutterMacOS
import AppKit
#endif
import Foundation
import ImageIO

public class PicturaNativoPlugin: NSObject, FlutterPlugin {
  private var accessi: [URL] = []
  #if os(iOS)
  private var risultatoScelta: FlutterResult?
  #endif

  public static func register(with registrar: FlutterPluginRegistrar) {
    #if os(iOS)
    let channel = FlutterMethodChannel(name: "pictura_nativo", binaryMessenger: registrar.messenger())
    #else
    let channel = FlutterMethodChannel(name: "pictura_nativo", binaryMessenger: registrar.messenger)
    #endif
    let instance = PicturaNativoPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let path = args["path"] as? String ?? ""
    switch call.method {
    case "scegliCartella":
      scegliCartella(result)
    case "apriSegnalibro":
      apriSegnalibro(args["segnalibro"] as? String ?? "", result)
    case "mostraNelFinder":
      #if os(macOS)
      NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
      #endif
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
    #if os(macOS)
    return try url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
    #else
    return try url.bookmarkData(options: [.minimalBookmark], includingResourceValuesForKeys: nil, relativeTo: nil)
    #endif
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
      #if os(macOS)
      let url = try URL(resolvingBookmarkData: data, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &scaduto)
      #else
      let url = try URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &scaduto)
      #endif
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

  #if os(macOS)
  private func scegliCartella(_ result: @escaping FlutterResult) {
    let p = NSOpenPanel()
    p.canChooseDirectories = true
    p.canChooseFiles = false
    p.canCreateDirectories = true
    p.allowsMultipleSelection = false
    p.prompt = "Usa questa cartella"
    p.message = "Scegliere la cartella dei disegni, per esempio in iCloud Drive, OneDrive, Google Drive, Dropbox o MEGA"
    p.begin { resp in
      if resp == .OK {
        result(self.concludiScelta(p.url))
      } else {
        result(nil)
      }
    }
  }
  #else
  private func scegliCartella(_ result: @escaping FlutterResult) {
    guard let vc = PicturaNativoPlugin.controllerInCima() else {
      result(nil)
      return
    }
    let picker: UIDocumentPickerViewController
    if #available(iOS 14.0, *) {
      picker = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.folder])
    } else {
      picker = UIDocumentPickerViewController(documentTypes: ["public.folder"], in: .open)
    }
    picker.delegate = self
    picker.allowsMultipleSelection = false
    risultatoScelta = result
    vc.present(picker, animated: true)
  }

  static func controllerInCima() -> UIViewController? {
    let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let finestre = scene.flatMap { $0.windows }
    var vc = (finestre.first { $0.isKeyWindow } ?? finestre.first)?.rootViewController
    while let p = vc?.presentedViewController { vc = p }
    return vc
  }
  #endif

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

#if os(iOS)
extension PicturaNativoPlugin: UIDocumentPickerDelegate {
  public func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    risultatoScelta?(concludiScelta(urls.first))
    risultatoScelta = nil
  }

  public func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    risultatoScelta?(nil)
    risultatoScelta = nil
  }
}
#endif
