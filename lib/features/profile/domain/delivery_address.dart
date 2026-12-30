import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

const oshCenter = LatLng(40.514, 72.798);

LatLng? readPoint(Map? row) {
  final lat = row?['latitude'], lon = row?['longitude'];
  if (lat is! num ||
      lon is! num ||
      !lat.isFinite ||
      !lon.isFinite ||
      lat.abs() > 85 ||
      lon.abs() > 180 ||
      (lat == 0 && lon == 0)) {
    return null;
  }
  return LatLng(lat.toDouble(), lon.toDouble());
}

extension Coordinates on LatLng {
  List<double> get pair => [latitude, longitude];
  String get formattedPoint =>
      '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';
}

class DeliveryAddress {
  final String label;
  final double latitude, longitude;
  final String details;
  const DeliveryAddress({
    required this.label,
    required this.latitude,
    required this.longitude,
    this.details = '',
  });
  LatLng get point => LatLng(latitude, longitude);
  String get full => details.isEmpty ? label : '$label · $details';
  Map<String, dynamic> get fields => {
    'address': label,
    'latitude': latitude,
    'longitude': longitude,
    'details': details,
  };
  static DeliveryAddress? from(Map? row) {
    final pin = readPoint(row);
    final label = row?['address'] ?? row?['label'];
    if (pin == null || label is! String || label.trim().isEmpty) return null;
    return DeliveryAddress(
      label: label.trim(),
      latitude: pin.latitude,
      longitude: pin.longitude,
      details: row?['details'] is String ? row!['details'] : '',
    );
  }
}

// A starting camera location is not a confirmed delivery point.
const unsetAddress = DeliveryAddress(
  label: 'Укажите улицу, дом и вход',
  latitude: 0,
  longitude: 0,
);
final currentDeliveryAddress = ValueNotifier<DeliveryAddress>(unsetAddress);
