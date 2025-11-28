import Foundation
import CoreLocation
import UserNotifications
internal import Combine

class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var authorizationStatus: CLAuthorizationStatus
    @Published var isMonitoring: Bool = false
    @Published var currentLocation: CLLocation?
    @Published var lastError: Error?

    private let manager = CLLocationManager()

    static let exampleHome = CLLocationCoordinate2D(latitude: 37.3349, longitude: -122.0090)

    // Home target coordinates (user requested)
    private let homeCoordinate = CLLocationCoordinate2D(latitude: 40.724050, longitude: -74.291737)
    private let homeRadius: CLLocationDistance = 5 // meters
    private var hasNotifiedHome = false

    var readableAuthorization: String {
        switch authorizationStatus {
        case .notDetermined: return "Not determined"
        case .restricted: return "Restricted"
        case .denied: return "Denied"
        case .authorizedWhenInUse: return "When In Use"
        case .authorizedAlways: return "Always"
        @unknown default: return "Unknown"
        }
    }

    override init() {
        self.authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 5 // meters
    // Ask for local notification permission so we can send the "reached home" alert
    NotificationManager.shared.requestAuthorization()
    }

    func requestWhenInUse() {
        manager.requestWhenInUseAuthorization()
    }

    func requestAlways() {
        manager.requestAlwaysAuthorization()
    }

    func startMonitoring(homeCoordinate: CLLocationCoordinate2D, radius: CLLocationDistance, identifier: String) {
        let region = CLCircularRegion(center: homeCoordinate, radius: radius, identifier: identifier)
        region.notifyOnEntry = true
        region.notifyOnExit = false
    manager.startMonitoring(for: region)
    isMonitoring = true
    manager.requestLocation()
    }

    func stopAllMonitoring() {
        for region in manager.monitoredRegions {
            manager.stopMonitoring(for: region)
        }
    isMonitoring = false
    }

    func startUpdatingLocation() {
        manager.startUpdatingLocation()
    }

    func stopUpdatingLocation() {
        manager.stopUpdatingLocation()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if authorizationStatus == .authorizedAlways || authorizationStatus == .authorizedWhenInUse {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        if let circularRegion = region as? CLCircularRegion {
            // Keep behavior but send the requested short title as well
            NotificationManager.shared.sendNotification(title: "You have reached home, do not forget to check mailbox", body: "Entered monitored region: \(circularRegion.identifier)")
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        lastError = error
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        currentLocation = locations.last
        guard let loc = currentLocation else { return }

        // compute distance to the target home coordinate
        let homeLocation = CLLocation(latitude: homeCoordinate.latitude, longitude: homeCoordinate.longitude)
        let distance = loc.distance(from: homeLocation)
        print("Distance to home: \(distance) meters")
        print(homeRadius)
        if !hasNotifiedHome && distance <= homeRadius {
            print("User has reached home radius, sending notification.")
            //hasNotifiedHome = true
            NotificationManager.shared.sendNotification(title: "You have reached home, do not forget to check mailbox", body: "You are within ~\(Int(homeRadius)) meters of home.")
        } else if hasNotifiedHome && distance > homeRadius * 1.5 {
            // reset so we can notify again the next time user returns
            hasNotifiedHome = false
        }
    }
}
