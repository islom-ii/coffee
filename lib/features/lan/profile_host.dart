import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import '../../core/cafe_store.dart';
import '../../core/auth/user_session.dart';
import 'kitchen_client.dart';
import 'profile_queue.dart';

const localChannel = MethodChannel('foodpoint/local');
const kitchenPort = 8792;

class ProfileHost {
  ProfileHost(this.queue, this.verify);
  final ProfileQueue queue;
  final Future<UserProfileSession> Function(String, String) verify;
  final sessions = <String, ({Actor user, DateTime until})>{};
  final attempts = <String, List<DateTime>>{};
  HttpServer? server;

  Future<void> start() async {
    final home = await localChannel.invokeMethod<String>('kitchenHome');
    final ctx = SecurityContext()
      ..useCertificateChain('$home/kitchen.crt')
      ..usePrivateKey('$home/kitchen.key');
    await bind(ctx);
    await localChannel.invokeMethod<bool>('announceKitchen');
  }

  Future<void> bind(SecurityContext ctx) async {
    final listener = await HttpServer.bindSecure(
      InternetAddress.anyIPv4,
      kitchenPort,
      ctx,
    );
    server = listener;
    listener.listen(handle, onError: (_) {});
  }

  Future<Data> login(Data data, String peer) async {
    final now = DateTime.now();
    sessions.removeWhere((_, s) => s.until.isBefore(now));
    if (sessions.length >= 512) {
      throw const KitchenError('Подождите и попробуйте позже');
    }
    late final Actor user;
    UserProfileSession? account;
    if (data['guest'] is String &&
        RegExp(r'^[a-zA-Z0-9_-]{43}=$').hasMatch(data['guest'])) {
      user = (
        role: 'guest',
        id: sha256.convert(utf8.encode(data['guest'])).toString(),
      );
    } else {
      final history = attempts.putIfAbsent(peer, () => []);
      history.removeWhere((d) => now.difference(d).inSeconds >= 60);
      if (history.length >= 8) {
        throw const KitchenError('Повторите вход через минуту');
      }
      history.add(now);
      try {
        final login = data['login'] as String,
            secret = data['password'] as String;
        if (login.isEmpty ||
            login.length > 64 ||
            secret.isEmpty ||
            secret.length > 128) {
          throw const FormatException();
        }
        account = await verify(login, secret);
        if (!['courier', 'kitchen'].contains(account.role)) {
          throw const FormatException();
        }
        user = (role: account.role, id: account.accountId);
        history.remove(now);
      } catch (_) {
        throw const KitchenError('Проверьте логин и пароль сотрудника кафе');
      }
    }
    final token = randomToken();
    sessions[token] = (user: user, until: now.add(const Duration(hours: 12)));
    return {
      'token': token,
      'role': user.role,
      if (account != null) ...{
        'name': account.name,
        'login': account.login,
        'phone': account.phone,
      },
    };
  }

  Future<void> handle(HttpRequest req) async {
    final response = req.response;
    response.headers.contentType = ContentType.json;
    response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
    try {
      final peer = req.connectionInfo?.remoteAddress.address ?? '';
      if (!KitchenClient.isPrivate(peer) ||
          req.method != 'POST' ||
          req.headers.value('Origin') != null ||
          req.headers.contentType?.mimeType != 'application/json' ||
          req.contentLength <= 0 ||
          req.contentLength > 65536) {
        response.statusCode = 403;
        throw const KitchenError('Доступ закрыт');
      }
      final data = jsonDecode(
        await utf8.decoder.bind(req).join().timeout(const Duration(seconds: 6)),
      ) as Data;
      final path = req.uri.path.substring(1);
      if (path == 'profile') {
        response.write(jsonEncode(await login(data, peer)));
      } else {
        final token = (req.headers.value(HttpHeaders.authorizationHeader) ?? '')
            .replaceFirst(RegExp(r'^Bearer '), '');
        final session = sessions[token];
        if (session == null || session.until.isBefore(DateTime.now())) {
          response.statusCode = 401;
          throw const KitchenError('Войдите в профиль заново');
        }
        if (path == 'logout') {
          sessions.remove(token);
          response.write('{}');
        } else {
          response.write(
            jsonEncode(await queue.call(session.user, path, data)),
          );
        }
      }
    } on KitchenError catch (e) {
      if (response.statusCode == 200) response.statusCode = 400;
      response.write(jsonEncode({'error': e.message}));
    } catch (_) {
      response.statusCode = 400;
      response.write(jsonEncode({'error': 'Ошибка запроса'}));
    } finally {
      try {
        await response.close();
      } catch (_) {}
    }
  }
}
