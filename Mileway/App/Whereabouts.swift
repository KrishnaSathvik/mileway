import CoreLocation
import MilewayKit
import SwiftUI

/// Asks where the phone is, only after the person taps the location button.
@MainActor @Observable final class Whereabouts: NSObject, CLLocationManagerDelegate {
    enum Status { case notAsked, off, looking, found, lost }
    private(set) var status = Status.notAsked
    private(set) var at: Coordinate?
    /// Which way the phone moves, in degrees, when it moves.
    private(set) var course: Double?
    @ObservationIgnored private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        if Launch.isDenied { status = .off } else { read() }
    }

    func look() {
        if Launch.isDenied { status = .off; return }
        if let text = Launch.at, let c = Self.parse(text) { (at, course, status) = (c.0, c.1, .found); return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: status = .off
        default:
            if at == nil { status = .looking }
            manager.startUpdatingLocation()
        }
    }
    func rest() { manager.stopUpdatingLocation() }

    private func read() {
        switch manager.authorizationStatus {
        case .notDetermined: status = .notAsked
        case .denied, .restricted: status = .off
        default: if at == nil { status = .looking }
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated {
            guard !Launch.isDenied, Launch.at == nil else { return }
            let before = status
            read()
            if before == .notAsked || before == .off, status == .looking { self.manager.startUpdatingLocation() }
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let l = locations.last, l.horizontalAccuracy >= 0, l.horizontalAccuracy < 1500 else { return }
        let c = Coordinate(lon: l.coordinate.longitude, lat: l.coordinate.latitude), way = l.speed > 4 && l.course >= 0 ? l.course : nil
        MainActor.assumeIsolated {
            at = c
            if let way { course = way }
            status = .found
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        MainActor.assumeIsolated { if at == nil, status == .looking { status = .lost } }
    }

    /// "-105.9,39.7,90" for tests.
    private static func parse(_ t: String) -> (Coordinate, Double?)? {
        let v = t.split(separator: ",").compactMap { Double($0) }
        return v.count > 1 ? (Coordinate(lon: v[0], lat: v[1]), v.count > 2 ? v[2] : nil) : nil
    }
}
