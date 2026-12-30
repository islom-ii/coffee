import Flutter
import MapKit

private typealias Point = CLLocationCoordinate2D
private func point(_ data: Any?) -> Point? {
  guard let values = data as? [Double], values.count == 2 else { return nil }
  let p = Point(latitude: values[0], longitude: values[1])
  return CLLocationCoordinate2DIsValid(p) ? p : nil
}

enum FoodPointMaps {
  static func connect(_ messenger: FlutterBinaryMessenger) {
    let api = FlutterMethodChannel(name: "foodpoint/places", binaryMessenger: messenger)
    api.setMethodCallHandler { call, reply in
      let input = call.arguments as? [String: Any]
      if call.method == "search", let query = input?["query"] as? String,
         let center = point(input?["center"]) {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.region = MKCoordinateRegion(center: center, latitudinalMeters: 28000, longitudinalMeters: 28000)
        let search = MKLocalSearch(request: request)
        search.start { [search] response, error in
          _ = search
          guard let items = response?.mapItems else {
            reply(FlutterError(code: "search", message: "Address unavailable", details: nil))
            return
          }
          reply(items.prefix(6).compactMap { item -> [String: Any]? in
            let coordinate: Point
            let label: String?
            if #available(iOS 26.0, *) {
              coordinate = item.location.coordinate
              label = item.address?.fullAddress ?? item.name
            } else {
              coordinate = item.placemark.coordinate
              label = item.placemark.title ?? item.name
            }
            guard let title = label, !title.isEmpty else { return nil }
            return ["label": title, "latitude": coordinate.latitude, "longitude": coordinate.longitude]
          })
        }
      } else if call.method == "route", let from = point(input?["from"]), let to = point(input?["to"]) {
        func mapItem(_ p: Point) -> MKMapItem {
          if #available(iOS 26.0, *) {
            return MKMapItem(location: CLLocation(latitude: p.latitude, longitude: p.longitude), address: nil)
          }
          return MKMapItem(placemark: MKPlacemark(coordinate: p))
        }
        let request = MKDirections.Request()
        request.source = mapItem(from)
        request.destination = mapItem(to)
        request.transportType = .automobile
        let directions = MKDirections(request: request)
        directions.calculate { [directions] response, error in
          _ = directions
          guard let route = response?.routes.first else {
            reply(FlutterError(code: "route", message: "No driving route", details: nil))
            return
          }
          let line = route.polyline
          let coordinates = (0..<line.pointCount).map { i -> [Double] in
            let p = line.points()[i].coordinate
            return [p.latitude, p.longitude]
          }
          reply(["points": coordinates, "distance": route.distance, "duration": route.expectedTravelTime])
        }
      } else {
        reply(FlutterMethodNotImplemented)
      }
    }
  }
}

final class FoodPointMapFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  init(_ messenger: FlutterBinaryMessenger) { self.messenger = messenger }
  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
  func create(withFrame frame: CGRect, viewIdentifier id: Int64, arguments args: Any?) -> FlutterPlatformView {
    DeliveryMap(frame, id, args, messenger)
  }
}

private final class SizedMap: MKMapView {
  var onLayout: (() -> Void)?
  private var lastSize = CGSize.zero
  override func layoutSubviews() {
    super.layoutSubviews()
    guard bounds.width > 120, bounds.height > 160, bounds.size != lastSize else { return }
    lastSize = bounds.size
    DispatchQueue.main.async { [weak self] in self?.onLayout?() }
  }
}

private final class DeliveryMap: NSObject, FlutterPlatformView, MKMapViewDelegate {
  let map: SizedMap
  let channel: FlutterMethodChannel
  var data: [String: Any] = [:]
  var line: MKPolyline?
  func view() -> UIView { map }

  init(_ frame: CGRect, _ id: Int64, _ args: Any?, _ messenger: FlutterBinaryMessenger) {
    map = SizedMap(frame: frame)
    channel = FlutterMethodChannel(name: "foodpoint/map/\(id)", binaryMessenger: messenger)
    super.init()
    map.onLayout = { [weak self] in self?.fit() }
    map.delegate = self
    map.isRotateEnabled = false
    map.showsCompass = false
    map.pointOfInterestFilter = .excludingAll
    map.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped(_:))))
    channel.setMethodCallHandler { [weak self] call, reply in
      guard let self = self else { reply(nil); return }
      switch call.method {
      case "update": self.update(call.arguments)
      case "fit": self.fit()
      case "center":
        if let p = point(call.arguments) { self.focus(p) }
      default: reply(FlutterMethodNotImplemented); return
      }
      reply(nil)
    }
    update(args)
    DispatchQueue.main.async { [weak self] in self?.fit() }
  }
  deinit { map.delegate = nil; channel.setMethodCallHandler(nil) }

  @objc func tapped(_ gesture: UITapGestureRecognizer) {
    guard data["editable"] as? Bool == true else { return }
    let p = map.convert(gesture.location(in: map), toCoordinateFrom: map)
    channel.invokeMethod("tap", arguments: [p.latitude, p.longitude])
  }

  func focus(_ p: Point) {
    map.setRegion(MKCoordinateRegion(center: p, latitudinalMeters: 420, longitudinalMeters: 420), animated: true)
  }

  func update(_ args: Any?) {
    guard let next = args as? [String: Any] else { return }
    let refit = (data["path"] as? [[Double]]) != (next["path"] as? [[Double]])
    data = next
    let satellite = data["satellite"] as? Bool == true
    if #available(iOS 16.0, *) {
      map.preferredConfiguration = satellite ? MKHybridMapConfiguration() : MKStandardMapConfiguration()
    } else { map.mapType = satellite ? .hybrid : .standard }
    map.removeAnnotations(map.annotations)
    for key in ["origin", "destination"] {
      if let p = point(data[key]) {
        let pin = MKPointAnnotation()
        pin.coordinate = p
        pin.title = key == "origin" ? "FoodPoint" : "Вход"
        map.addAnnotation(pin)
      }
    }
    if let line = line { map.removeOverlay(line) }
    line = nil
    let path = (data["path"] as? [[Double]] ?? []).compactMap { point($0) }
    if path.count > 1 {
      let route = MKPolyline(coordinates: path, count: path.count)
      line = route
      map.addOverlay(route, level: .aboveRoads)
    }
    if refit { fit() }
  }
  func fit() {
    guard map.bounds.width > 120, map.bounds.height > 160, let center = point(data["center"]) else { return }
    if map.annotations.count < 2 {
      let meters = data["editable"] as? Bool == true ? 680.0 : 1250.0
      map.setRegion(MKCoordinateRegion(center: center, latitudinalMeters: meters, longitudinalMeters: meters), animated: false)
      return
    }
    var bounds = line?.boundingMapRect ?? MKMapRect.null
    for pin in map.annotations {
      let p = MKMapPoint(pin.coordinate)
      bounds = bounds.union(MKMapRect(x: p.x-250, y: p.y-250, width: 500, height: 500))
    }
    map.setVisibleMapRect(bounds, edgePadding: UIEdgeInsets(top: 100, left: 45, bottom: 48, right: 62), animated: false)
  }
  func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
    let renderer = MKPolylineRenderer(overlay: overlay)
    renderer.strokeColor = .systemBlue
    renderer.lineWidth = 5
    renderer.lineJoin = .round
    return renderer
  }
  func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
    let marker = MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: nil)
    let origin = annotation.title == "FoodPoint"
    marker.markerTintColor = origin ? .systemOrange : .systemBlue
    marker.glyphImage = UIImage(systemName: origin ? "fork.knife" : "door.left.hand.open")
    return marker
  }
}
