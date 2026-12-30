import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/result.dart';
import '../domain/cafe.dart';

class FirestoreSource {
  final FirebaseFirestore db;
  final FirebaseAuth auth;
  final FirebaseFunctions functions;
  FirestoreSource(this.db, this.auth, this.functions);
  Query<RowData> query(String source, String branch, String role) {
    final uid = auth.currentUser?.uid;
    final q = db.collection(source);
    switch (source) {
      case 'orders':
        final filter = switch (role) {
          'guest' => q.where('guestId', isEqualTo: uid),
          'courier' =>
            q
                .where('branchId', isEqualTo: branch)
                .where('courierId', isEqualTo: uid),
          'kitchen' =>
            db
                .collection('kitchenTickets')
                .where('branchId', isEqualTo: branch),
          _ => q.where('branchId', isEqualTo: branch),
        };
        return filter.orderBy('createdAt', descending: true);
      case 'deliveryCalls':
        return q
            .where('branchId', isEqualTo: branch)
            .orderBy('readyAt', descending: true);
      case 'bookings':
        return (role == 'guest'
                ? q.where('guestId', isEqualTo: uid)
                : q.where('branchId', isEqualTo: branch))
            .orderBy('start');
      case 'bonusHistory':
        return q
            .where('uid', isEqualTo: uid)
            .orderBy('createdAt', descending: true);
      case 'users':
        return q
            .where('branchId', isEqualTo: branch)
            .where('role', isEqualTo: 'courier');
      case 'dishes':
        return role == 'admin'
            ? q.orderBy('order')
            : q.where('isHidden', isEqualTo: false).orderBy('order');
      default:
        return q;
    }
  }
}

class DocumentDto {
  final String id;
  final RowData fields;
  const DocumentDto(this.id, this.fields);
  RowData toEntity() => Map.unmodifiable({...fields, 'id': id});
}

class FirebaseCafeRepository implements CafeRepository {
  final FirestoreSource source;
  FirebaseCafeRepository(this.source);
  @override
  Stream<Result<List<RowData>>> watch(
    String name,
    String branch,
    String role,
    int limit,
  ) async* {
    try {
      if (name.startsWith('order:')) {
        final id = name.substring(6);
        final path = role == 'kitchen' ? 'kitchenTickets' : 'orders';
        await for (final doc
            in source.db.collection(path).doc(id).snapshots()) {
          final data = doc.data();
          yield Success<List<RowData>>([
            if (data != null) DocumentDto(id, data).toEntity(),
          ]);
        }
        return;
      }
      final q = source.query(name, branch, role);
      await for (final page in q.limit(limit).snapshots()) {
        yield Success(
          page.docs.map((d) => DocumentDto(d.id, d.data()).toEntity()).toList(),
        );
      }
    } on Exception {
      yield const Err(
        ServerFailure(
          'Не удалось получить данные. Проверьте сеть и права доступа.',
        ),
      );
    }
  }

  @override
  Future<Result<String>> send(String operation, RowData input) async {
    try {
      final db = source.db;
      if (operation == 'stop') {
        final doc = db
            .collection('branches')
            .doc(input['branchId'])
            .collection('stopList')
            .doc(input['id']);
        if (input['stop'] == true) {
          await doc.set({'since': FieldValue.serverTimestamp()});
        } else {
          await doc.delete();
        }
      } else if (['menu', 'promo', 'address', 'settings'].contains(operation)) {
        final uid = source.auth.currentUser!.uid;
        final path = switch (operation) {
          'menu' => input['category'] == true ? 'categories' : 'dishes',
          'promo' => 'promoCodes',
          'settings' => 'users',
          _ => 'users/$uid/addresses',
        };
        await db
            .collection(path)
            .doc(operation == 'settings' ? uid : input['id'])
            .set(
              Map<String, dynamic>.from(input['fields']),
              SetOptions(merge: true),
            );
      } else {
        final result = await source.functions.httpsCallable('action').call({
          ...input,
          'op': operation,
        });
        return Success(result.data.toString());
      }
      return const Success('ok');
    } on FirebaseFunctionsException catch (e) {
      return Err(ServerFailure(e.message ?? 'Ошибка сервера'));
    } on Exception {
      return const Err(
        ServerFailure('Операция не выполнена. Проверьте подключение.'),
      );
    }
  }
}
