import CoreLocation
import Foundation

/// Trova il nome della località attuale (con il permesso di chi usa l'app).
final class Localita: NSObject, CLLocationManagerDelegate {
  private let mgr = CLLocationManager()
  private var fine: ((String?) -> Void)?
  private var attesa: DispatchWorkItem?

  func trova(_ completion: @escaping (String?) -> Void) {
    if fine != nil {
      completion(nil)
      return
    }
    fine = completion
    mgr.delegate = self
    mgr.desiredAccuracy = kCLLocationAccuracyKilometer
    let scadenza = DispatchWorkItem { [weak self] in self?.chiudi(nil) }
    attesa = scadenza
    DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: scadenza)
    guard CLLocationManager.locationServicesEnabled() else {
      chiudi(nil)
      return
    }
    valuta()
  }

  private func stato() -> CLAuthorizationStatus {
    if #available(iOS 14.0, macOS 11.0, *) { return mgr.authorizationStatus }
    return CLLocationManager.authorizationStatus()
  }

  private func valuta() {
    switch stato() {
    case .notDetermined:
      mgr.requestWhenInUseAuthorization()
    case .denied, .restricted:
      chiudi(nil)
    default:
      mgr.requestLocation()
    }
  }

  private func chiudi(_ nome: String?) {
    attesa?.cancel()
    attesa = nil
    let f = fine
    fine = nil
    f?(nome)
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    if fine != nil && stato() != .notDetermined { valuta() }
  }

  func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
    if fine != nil && status != .notDetermined { valuta() }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard fine != nil, let loc = locations.last else { return }
    let geo = CLGeocoder()
    let fatto: ([CLPlacemark]?, Error?) -> Void = { [weak self] luoghi, _ in
      let p = luoghi?.first
      let nome = p?.locality ?? p?.subAdministrativeArea ?? p?.administrativeArea ?? p?.name
      DispatchQueue.main.async { self?.chiudi(nome) }
    }
    if #available(iOS 11.0, macOS 10.13, *) {
      geo.reverseGeocodeLocation(loc, preferredLocale: Locale(identifier: "it_IT"), completionHandler: fatto)
    } else {
      geo.reverseGeocodeLocation(loc, completionHandler: fatto)
    }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    chiudi(nil)
  }
}
