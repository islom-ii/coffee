import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'kitchen_identity.dart';

typedef Ticket = Map<String, dynamic>;

class KitchenError implements Exception {
  const KitchenError(this.message, [this.expired = false]);
  final String message;
  final bool expired;
}

class KitchenClient {
  final int servicePort;
  KitchenClient(this.host, {this.servicePort = 8790}) {
    if (!isPrivate(host)) {
      throw const KitchenError('Введите локальный адрес Mac с экрана кухни');
    }
    _http.connectionTimeout = const Duration(seconds: 6);
    _http.findProxy = (_) => 'DIRECT';
    // No system roots. A phone can only pair with the kitchen whose exact
    // public certificate was included when this application was built.
    _http.badCertificateCallback = (cert, name, port) =>
        name == host &&
        port == servicePort &&
        cert.endValidity.isAfter(DateTime.now()) &&
        cert.startValidity.isBefore(DateTime.now()) &&
        base64Encode(cert.der) == kitchenCertificate;
  }

  final String host;
  final _http = HttpClient(context: SecurityContext(withTrustedRoots: false));
  String _token = '';
  void resume(String token) => _token = token;

  static bool isPrivate(String input) {
    final ip = InternetAddress.tryParse(input);
    if (ip == null ||
        ip.type != InternetAddressType.IPv4 ||
        ip.address != input) {
      return false;
    }
    final b = ip.rawAddress;
    return b[0] == 10 ||
        b[0] == 192 && b[1] == 168 ||
        b[0] == 172 && b[1] >= 16 && b[1] <= 31;
  }

  Future<Ticket> call(String path, Ticket data) async {
    final body = utf8.encode(jsonEncode(data));
    final request = await _http
        .postUrl(Uri.https('$host:$servicePort', '/$path'))
        .timeout(const Duration(seconds: 8));
    request.followRedirects = false;
    request.headers.contentType = ContentType.json;
    if (_token.isNotEmpty) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_token');
    }
    request.contentLength = body.length;
    request.add(body);
    final reply = await request.close().timeout(
      Duration(seconds: path == 'watch' ? 19 : 8),
      onTimeout: () {
        request.abort();
        throw TimeoutException('FoodPoint');
      },
    );
    final result = jsonDecode(
      await utf8.decoder.bind(reply).join().timeout(const Duration(seconds: 6)),
    ) as Ticket;
    if (reply.statusCode != 200) {
      throw KitchenError(
        result['error'] ?? 'Нет связи с кухней',
        reply.statusCode == 401,
      );
    }
    if (result['token'] is String) _token = result['token'];
    return result;
  }

  void close() => _http.close(force: true);
}

String placeName(Ticket o) {
  final int? seat = o['seat'];
  if (seat != null) {
    return 'Стол ${(seat - 1) ~/ 4 + 1} · место ${(seat - 1) % 4 + 1}';
  }
  return o['mode'] == 'pickup' ? 'Самовывоз' : 'Доставка';
}

String ticketStatus(Ticket o) {
  if (o['stage'] == 7) {
    return switch (o['mode']) {
      'table' => 'Подано к столу',
      'pickup' => 'Заказ выдан',
      _ => 'Доставлено',
    };
  }
  if (o['stage'] == 2) {
    return switch (o['mode']) {
      'table' => 'Готово! Скоро подадим к столу',
      'pickup' => 'Готово! Заберите на стойке',
      _ => 'Заказ готов к отправке',
    };
  }
  return const [
    'Заказ на кухне',
    'Готовится',
    'Готово',
    'Курьер вызван',
    'Курьер принял заказ',
    'В пути',
    'Курьер у вас',
  ][o['stage']];
}

String? ticketAlert(String role, Ticket order, int? previous) {
  final stage = order['stage'];
  if (previous == stage) return null;
  if (role == 'guest') return ticketStatus(order);
  if (role == 'courier' && order['mode'] == 'delivery') {
    if (stage == 3) return 'Кухня вызывает курьера. Заказ готов!';
    if (stage == 0) return 'Новая доставка. Кухня получила заказ.';
  }
  if (role == 'kitchen' && stage == 0) {
    return 'Новый заказ · ${placeName(order)}';
  }
  return null;
}
