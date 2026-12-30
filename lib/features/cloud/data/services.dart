import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/cafe.dart';
import '../../../core/result.dart';

class Services {
  final FirebaseAuth auth;
  final FirebaseFirestore db;
  final FirebaseMessaging push;
  final FirebaseDatabase realtime;
  final FirebaseStorage storage;
  final FirebaseAnalytics analytics;
  final SharedPreferences prefs;
  final Talker logger;
  final bool dev;
  final Map<String, Command> actions;
  Services(
    this.auth,
    this.db,
    this.push,
    this.realtime,
    this.storage,
    this.analytics,
    this.prefs,
    this.logger,
    this.dev,
    this.actions,
  );
  final secure = const FlutterSecureStorage();
  final notices = FlutterLocalNotificationsPlugin();
  String get uid => auth.currentUser?.uid ?? '';
  String get branch => prefs.getString('branch') ?? '';
  Future<void> select(String id) async {
    if (branch.isNotEmpty && uid.isNotEmpty && branch != id) {
      await push.unsubscribeFromTopic('promo_$branch').catchError((_) {});
    }
    await prefs.setString('branch', id);
    event('branch_selected', {'branch_id': id});
  }

  void event(String name, [Map<String, Object>? args]) {
    logger.info(name);
    analytics.logEvent(name: name, parameters: args).catchError((_) {});
  }

  Future<String> run(String op, [RowData data = const {}]) async {
    final r = await actions[op]!(data);
    return switch (r) {
      Success<String>(:final value) => value,
      Err<String>(:final failure) => throw failure.message,
    };
  }

  // A Firebase phone session proves number ownership only. Do not expose
  // any protected view until the server has issued a second-factor session.
  Stream<RowData?> get session => auth.idTokenChanges().asyncMap((user) async {
    if (user == null) return null;
    final token = await user.getIdTokenResult();
    if (token.signInProvider != 'custom' ||
        token.claims?['foodpoint'] != true) {
      return null;
    }
    return <String, dynamic>{'id': user.uid, 'role': token.claims?['role']};
  });
  Stream<RowData?> profile(String id) =>
      db.doc('users/$id').snapshots().map((d) => d.data());
  Stream<List<RowData>> collection(String name) => db
      .collection(name)
      .snapshots()
      .map((s) => s.docs.map((d) => {...d.data(), 'id': d.id}).toList());
  Stream<List<RowData>> locks(String id) => db
      .collection('locks')
      .where('branchId', isEqualTo: id)
      .snapshots()
      .map((s) => s.docs.map((d) => d.data()).toList());
  Future<List<RowData>> range(String id, int start) async {
    final q = db
        .collection('orders')
        .where('branchId', isEqualTo: id)
        .orderBy('createdAt', descending: true)
        .where('createdAt', isGreaterThanOrEqualTo: start);
    final rows = <RowData>[];
    QueryDocumentSnapshot<RowData>? last;
    while (true) {
      final snap = await (last == null ? q : q.startAfterDocument(last))
          .limit(20)
          .get();
      rows.addAll(snap.docs.map((d) => d.data()));
      if (snap.docs.length < 20) return rows;
      last = snap.docs.last;
    }
  }

  Future<RowData?> getDoc(String path) async =>
      (await db.doc(path).get()).data();
  Future<String> requestSms(String phone, {int? resend}) async {
    final result = Completer<String>();
    void fail(Object e) {
      if (!result.isCompleted) result.completeError(e);
    }

    unawaited(
      auth
          .verifyPhoneNumber(
            phoneNumber: phone,
            forceResendingToken: resend,
            verificationCompleted: (_) {
              // Manual input only. Never turn Android instant verification into
              // a signed-in session without a code supplied by the user.
            },
            verificationFailed: fail,
            codeSent: (id, token) {
              if (!result.isCompleted) {
                resendToken = token;
                result.complete(id);
              }
            },
            codeAutoRetrievalTimeout: (_) {
              if (!result.isCompleted) {
                fail('Не удалось отправить SMS. Запросите код заново.');
              }
            },
          )
          .catchError(fail),
    );
    return result.future.timeout(const Duration(seconds: 65));
  }

  int? resendToken;
  Future<void> verify(String id, String code) async {
    await auth.signInWithCredential(
      PhoneAuthProvider.credential(verificationId: id, smsCode: code),
    );
  }

  Future<bool> beginAccess(String role) async {
    final result = await FirebaseFunctions.instance
        .httpsCallable('access')
        .call({'step': 'begin', 'role': role});
    return result.data['create'] == true;
  }

  Future<void> finishAccess(
    String role,
    String nick,
    String secret,
    bool create,
  ) async {
    final result = await FirebaseFunctions.instance
        .httpsCallable('access')
        .call({
          'step': 'finish',
          'role': role,
          'nick': nick,
          'secret': secret,
          'create': create,
        });
    await auth.signInWithCustomToken(result.data['token'] as String);
    event(create ? 'sign_up' : 'login', {'method': 'phone'});
  }

  Future<void> discardProof() => auth.signOut();

  final notificationState = ValueNotifier<String>('Проверяем разрешение…');
  String? _pushOwner;
  Future<void> logout() async {
    _pushOwner = null;
    final id = uid;
    if (id.isNotEmpty) {
      try {
        // The assignment and Admin SDK target FCM tokens, not Firebase Installation IDs.
        // ignore: deprecated_member_use
        final token = await push.getToken();
        if (token != null) {
          await db
              .doc('users/$id')
              .update({
                'fcmTokens': FieldValue.arrayRemove([token]),
              })
              .timeout(const Duration(seconds: 5));
        }
        if (branch.isNotEmpty) await push.unsubscribeFromTopic('promo_$branch');
      } catch (_) {
        logger.warning('FCM cleanup unavailable');
      }
    }
    try {
      // ignore: deprecated_member_use
      await push.deleteToken().timeout(const Duration(seconds: 5));
    } catch (_) {
      logger.warning('Token reset unavailable');
    }
    await notices.cancelAll().catchError((_) {});
    await secure.delete(key: 'foodpoint.session');
    await auth.signOut();
  }

  Future<void> trackUser(RowData profile) async {
    final id = uid;
    if (id.isEmpty) return;
    _pushOwner = id;
    notificationState.value = 'Проверяем разрешение…';
    try {
      await secure.write(
        key: 'foodpoint.session',
        value: jsonEncode({'uid': id, 'role': profile['role']}),
      );
      await analytics.setUserProperty(name: 'role', value: profile['role']);
      await analytics.setUserProperty(
        name: 'loyalty_level',
        value: profile['loyaltyLevel'],
      );
    } catch (_) {
      logger.warning('Profile metadata unavailable');
    }
    if (_pushOwner != id || uid != id) return;
    try {
      final permission = await push.requestPermission();
      if (_pushOwner != id || uid != id) return;
      if (permission.authorizationStatus == AuthorizationStatus.denied) {
        notificationState.value =
            'Уведомления запрещены. Разрешите их в настройках телефона.';
        return;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        for (int i = 0; i < 12 && uid == id && _pushOwner == id; i++) {
          if (await push.getAPNSToken() != null) break;
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
      if (uid != id || _pushOwner != id) return;
      // The assignment and Admin SDK target FCM tokens, not Firebase Installation IDs.
      // ignore: deprecated_member_use
      final token = await push.getToken();
      if (uid != id || _pushOwner != id) return;
      await saveToken(token);
      if (uid != id || _pushOwner != id || token == null) return;
      if (branch.isNotEmpty) {
        if (profile['notifySettings']?['promo'] == false) {
          await push.unsubscribeFromTopic('promo_$branch');
        } else {
          await push.subscribeToTopic('promo_$branch');
        }
      }
    } catch (_) {
      if (uid == id &&
          _pushOwner == id &&
          !notificationState.value.startsWith('Устройство зарегистрировано')) {
        notificationState.value =
            'Регистрация не завершена. Проверьте соединение и повторите.';
      }
      logger.warning('FCM unavailable');
    }
  }

  Future<void> saveToken(String? token) async {
    final owner = _pushOwner;
    if (owner == null || owner != uid) return;
    if (token == null || token.isEmpty) {
      notificationState.value = 'Нет токена устройства. Повторите проверку.';
      return;
    }
    try {
      await db.doc('users/$owner').update({
        'fcmTokens': FieldValue.arrayUnion([token]),
      });
      if (owner == uid && _pushOwner == owner) {
        notificationState.value = 'Устройство зарегистрировано для уведомлений';
      }
    } catch (_) {
      if (owner == uid && _pushOwner == owner) {
        notificationState.value = 'Не удалось сохранить настройки уведомлений';
      }
    }
  }

  bool guestOrderFeedActive = false;
  Stream<List<RowData>> guestOrders(String owner) => db
      .collection('orders')
      .where('guestId', isEqualTo: owner)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map(
        (snap) => [
          for (final d in snap.docs) {...d.data(), 'id': d.id},
        ],
      );

  Future<void> notifications(void Function(RowData) open) async {
    await notices.initialize(
      settings: const InitializationSettings(
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload != null) open(jsonDecode(r.payload!));
      },
    );
    // The assignment and Admin SDK target FCM tokens, not Firebase Installation IDs.
    // ignore: deprecated_member_use
    push.onTokenRefresh.listen(
      saveToken,
      onError: (Object _) {
        logger.warning('FCM refresh unavailable');
      },
    );
    await notices
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            'foodpoint',
            'Заказы и сообщения',
            importance: Importance.high,
            playSound: true,
          ),
        );

    FirebaseMessaging.onMessageOpenedApp.listen((m) => open(m.data));
    FirebaseMessaging.onMessage.listen((m) {
      if (guestOrderFeedActive && m.data['route'] == 'orders') return;
      if (uid.isEmpty || _pushOwner != uid) return;
      notices
          .show(
            id: Object.hash(m.data['route'], m.data['id']) & 0x7fffffff,
            title: m.notification?.title,
            body: m.notification?.body,
            payload: jsonEncode(m.data),
            notificationDetails: const NotificationDetails(
              iOS: DarwinNotificationDetails(
                presentAlert: true,
                presentSound: true,
                presentBanner: true,
                presentList: true,
              ),
              android: AndroidNotificationDetails(
                'foodpoint',
                'Заказы и сообщения',
                importance: Importance.high,
                priority: Priority.high,
              ),
            ),
          )
          .catchError((_) {
            logger.warning('Cannot show notification');
          });
    });
    final initial = await push.getInitialMessage();
    if (initial != null) open(initial.data);
    final launch = await notices.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true &&
        launch?.notificationResponse?.payload != null) {
      open(jsonDecode(launch!.notificationResponse!.payload!));
    }
  }

  Stream<RowData> live(String path) => realtime
      .ref(path)
      .onValue
      .map((s) => Map<String, dynamic>.from(s.snapshot.value as Map? ?? {}));
  Stream<RowData> messages(String path) => realtime
      .ref(path)
      .orderByChild('createdAt')
      .limitToLast(100)
      .onValue
      .map((s) => Map<String, dynamic>.from(s.snapshot.value as Map? ?? {}));
  Future<void> signal(String path, bool? value) async {
    final node = realtime.ref('$path/$uid');
    if (value == true) await node.onDisconnect().remove();
    await node.set(value);
  }

  Future<void> readChat(String room) =>
      realtime.ref('support/$room/read/$uid').set(ServerValue.timestamp);
  Future<void> message(
    String room,
    String text,
    String? order,
    Uint8List? image,
  ) async {
    final msg = realtime.ref('support/$room/messages').push();
    if (image != null) {
      await storage
          .ref('support/$room/${msg.key}')
          .putData(image, SettableMetadata(contentType: 'image/jpeg'));
    }
    await msg.set({
      'text': text,
      'senderId': uid,
      'createdAt': ServerValue.timestamp,
      'orderId': order,
      'photo': image != null,
    });
  }

  Future<Uint8List?> photo(String room, String id) =>
      storage.ref('support/$room/$id').getData(5242880);
  Future<String> menuPhoto(Uint8List bytes) async {
    final f = storage.ref('menu/${DateTime.now().microsecondsSinceEpoch}.jpg');
    await f.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
    return f.getDownloadURL();
  }
}
