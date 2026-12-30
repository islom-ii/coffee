import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodpoint/core/services/osm_routing_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('OSRM route response becomes road geometry and trip metrics', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'router.project-osrm.org');
      expect(request.url.path, contains('/route/v1/driving/'));
      expect(request.headers['User-Agent'], contains('FoodPoint'));
      return http.Response(
        jsonEncode({
          'routes': [
            {
              'distance': 1250,
              'duration': 300,
              'geometry': {
                'coordinates': [
                  [72.798, 40.514],
                  [72.799, 40.515],
                ],
              },
            },
          ],
        }),
        200,
      );
    });

    final route = await OsmRoutingService(client: client).buildRoadRoute(
      const LatLng(40.514, 72.798),
      const LatLng(40.515, 72.799),
    );

    expect(route.points, const [
      LatLng(40.514, 72.798),
      LatLng(40.515, 72.799),
    ]);
    expect(route.distanceMeters, 1250);
    expect(route.durationSeconds, 300);
  });

  test('Reverse geocoding returns the formatted street address', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'nominatim.openstreetmap.org');
      expect(request.url.queryParameters['accept-language'], 'ru');
      return http.Response.bytes(
        utf8.encode(jsonEncode({'display_name': 'Ош, улица Ленина, 214'})),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final address = await OsmRoutingService(client: client)
        .reverseGeocode(const LatLng(40.523, 72.798));

    expect(address, 'Ош, улица Ленина, 214');
  });

  test('Routing service surfaces an unavailable OSRM response', () async {
    final client = MockClient((_) async => http.Response('unavailable', 503));

    expect(
      () => OsmRoutingService(client: client).buildRoadRoute(
        const LatLng(40.514, 72.798),
        const LatLng(40.523, 72.798),
      ),
      throwsA(isA<HttpException>()),
    );
  });
}
