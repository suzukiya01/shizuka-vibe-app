import Foundation
import CoreLocation
import MapKit

// 降りる駅に近づいたかを位置情報で見張る
final class StationWatcher: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var targetName = ""
    @Published var distanceText = ""
    @Published var watching = false

    var radius: Double = 1000
    var onArrive: (() -> Void)?
    // 本番の前に、もっと遠い距離で弱く予告する
    var onNear: (() -> Void)?
    private var nearDone = false

    private var target: CLLocation?
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 50
    }

    func search(_ name: String, completion: @escaping (Bool) -> Void) {
        let query = name.hasSuffix("駅") ? name : name + "駅"
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.resultTypes = .pointOfInterest
        MKLocalSearch(request: request).start { [weak self] response, _ in
            DispatchQueue.main.async {
                guard let self = self, let item = response?.mapItems.first else {
                    completion(false)
                    return
                }
                let c = item.placemark.coordinate
                self.target = CLLocation(latitude: c.latitude, longitude: c.longitude)
                self.targetName = item.name ?? query
                completion(true)
            }
        }
    }

    func start() {
        guard target != nil else { return }
        manager.requestWhenInUseAuthorization()
        manager.allowsBackgroundLocationUpdates = true
        manager.pausesLocationUpdatesAutomatically = false
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()
        nearDone = false
        watching = true
    }

    func stop() {
        manager.stopUpdatingLocation()
        watching = false
        distanceText = ""
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard watching, let loc = locations.last, let t = target else { return }
        let d = loc.distance(from: t)
        if d >= 1000 {
            distanceText = String(format: "駅まであと%.1fkm", d / 1000)
        } else {
            distanceText = "駅まであと\(Int(d))m"
        }
        if !nearDone && d <= radius * 3 && d > radius {
            nearDone = true
            onNear?()
        }
        if d <= radius {
            stop()
            onArrive?()
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    }
}
