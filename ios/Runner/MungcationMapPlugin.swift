import Flutter
import UIKit
import MapKit
import CryptoKit

private let koreaRegion = MKCoordinateRegion(
  center: CLLocationCoordinate2D(latitude: 35.6, longitude: 128.0),
  span: MKCoordinateSpan(latitudeDelta: 6.2, longitudeDelta: 8.0)
)

private func isInKorea(_ coordinate: CLLocationCoordinate2D) -> Bool {
  (32.5...38.7).contains(coordinate.latitude) &&
    (124.0...132.0).contains(coordinate.longitude)
}

final class MungcationMapPlugin: NSObject, FlutterPlugin {
  private var searches: [UUID: MKLocalSearch] = [:]
  private var directions: [UUID: MKDirections] = [:]
  static func register(with registrar: FlutterPluginRegistrar) {
    let plugin = MungcationMapPlugin()
    let channel = FlutterMethodChannel(name: "mungcation/maps", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(plugin, channel: channel)
  }
  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "search":
      guard let rawQuery = args["query"] as? String else {
        result(FlutterError(code: "query", message: "검색어를 입력해 주세요.", details: nil)); return
      }
      let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !query.isEmpty, query.count <= 200 else {
        result(FlutterError(code: "query", message: "검색어는 200자 이하로 입력해 주세요.", details: nil)); return
      }
      let request = MKLocalSearch.Request()
      request.naturalLanguageQuery = query
      request.resultTypes = [.address, .pointOfInterest]
      request.region = koreaRegion
      if let lat = args["lat"] as? Double, let lon = args["lon"] as? Double {
        let center = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        guard CLLocationCoordinate2DIsValid(center) else {
          result(FlutterError(code: "coordinates", message: "현재 위치가 올바르지 않아요.", details: nil)); return
        }
        if isInKorea(center) {
          request.region = MKCoordinateRegion(center: center, latitudinalMeters: 5000, longitudinalMeters: 5000)
        }
      }
      let token = UUID(), search = MKLocalSearch(request: request)
      searches[token] = search
      search.start { [weak self] response, error in
        self?.searches.removeValue(forKey: token)
        guard let response = response else { result(FlutterError(code: "search", message: error?.localizedDescription ?? "장소를 찾지 못했어요.", details: nil)); return }
        result(response.mapItems.filter { isInKorea($0.placemark.coordinate) }.prefix(30).map { item -> [String: Any] in
          let c = item.placemark.coordinate
          let identity = String(format: "%.5f,%.5f", c.latitude, c.longitude)
          let identifier = SHA256.hash(data: Data(identity.utf8)).map { String(format: "%02x", $0) }.joined()
          let rawName = item.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
          let address = item.placemark.title ?? ""
          let name = rawName.isEmpty ? (address.isEmpty ? "이름 정보 없음" : address) : rawName
          let category: String
          if item.pointOfInterestCategory == .park { category = "park" }
          else if item.pointOfInterestCategory == .cafe { category = "cafe" }
          else if item.pointOfInterestCategory == .restaurant { category = "restaurant" }
          else if item.pointOfInterestCategory == .store || item.pointOfInterestCategory == .foodMarket { category = "shopping" }
          else if item.pointOfInterestCategory == .hotel { category = "stay" }
          else { category = "unknown" }
          return ["id": identifier, "name": name, "address": address, "roadName": item.placemark.thoroughfare ?? "", "buildingNumber": item.placemark.subThoroughfare ?? "", "lat": c.latitude, "lon": c.longitude, "phone": item.phoneNumber ?? "", "url": item.url?.absoluteString ?? "", "category": category]
        })
      }
    case "directions":
      guard let lat = args["lat"] as? Double, let lon = args["lon"] as? Double, let endLat = args["endLat"] as? Double, let endLon = args["endLon"] as? Double, CLLocationCoordinate2DIsValid(CLLocationCoordinate2D(latitude: lat, longitude: lon)), CLLocationCoordinate2DIsValid(CLLocationCoordinate2D(latitude: endLat, longitude: endLon)) else {
        result(FlutterError(code: "coordinates", message: "출발지와 목적지가 필요해요.", details: nil)); return
      }
      guard isInKorea(CLLocationCoordinate2D(latitude: lat, longitude: lon)), isInKorea(CLLocationCoordinate2D(latitude: endLat, longitude: endLon)) else {
        result(FlutterError(code: "coordinates", message: "국내 산책 경로만 안내할 수 있어요.", details: nil)); return
      }
      let request = MKDirections.Request()
      request.source = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon)))
      request.destination = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: endLat, longitude: endLon)))
      request.transportType = .walking
      request.requestsAlternateRoutes = true
      let token = UUID(), service = MKDirections(request: request)
      directions[token] = service
      service.calculate { [weak self] response, error in
        self?.directions.removeValue(forKey: token)
        guard let response = response else { result(FlutterError(code: "directions", message: error?.localizedDescription ?? "이 지역의 도보 경로를 제공하지 못해요.", details: nil)); return }
        result(response.routes.map { route -> [String: Any] in
          var points = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid, count: route.polyline.pointCount)
          route.polyline.getCoordinates(&points, range: NSRange(location: 0, length: points.count))
          return ["name": route.name, "meters": route.distance, "seconds": route.expectedTravelTime, "coordinates": points.map { ["lat": $0.latitude, "lon": $0.longitude] }, "instructions": route.steps.map { $0.instructions }.filter { !$0.isEmpty }]
        })
      }
    case "openUrl":
      guard let raw = args["url"] as? String, let url = URL(string: raw), url.scheme == "https", let host = url.host, !host.isEmpty, url.user == nil, url.password == nil else { result(false); return }
      UIApplication.shared.open(url, options: [:]) { opened in result(opened) }
    case "openPlace":
      guard let lat = args["lat"] as? Double, let lon = args["lon"] as? Double, CLLocationCoordinate2DIsValid(CLLocationCoordinate2D(latitude: lat, longitude: lon)) else { result(false); return }
      let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon)))
      item.name = args["name"] as? String
      result(item.openInMaps())
    default: result(FlutterMethodNotImplemented)
    }
  }
}
