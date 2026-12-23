import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// One synced item. A null [value] means it was deleted.
class CloudRecord {
  const CloudRecord({
    required this.key,
    required this.value,
    required this.rev,
    this.size,
    this.hasOriginal = false,
  });

  final String key;
  final String? value;

  /// Changes on every write.
  final String rev;

  /// For books: length of the stored text and cover.
  final int? size;

  /// For books: whether the original file is stored too.
  final bool hasOriginal;
}

/// One account's data in the cloud.
abstract class CloudStore {
  /// Everything stored, again after every change.
  Stream<Map<String, CloudRecord>> watch();
  Future<void> write(CloudRecord record);
  Future<void> upload(String path, Uint8List bytes);
  Future<Uint8List> download(String path);
  Future<void> remove(String path);
}

class FirebaseCloudStore implements CloudStore {
  FirebaseCloudStore(this.uid);

  final String uid;
  static const _quick = Duration(seconds: 30);
  static const _slow = Duration(minutes: 5);

  CollectionReference<Map<String, dynamic>> get _records =>
      FirebaseFirestore.instance.collection('users/$uid/records');

  Reference _file(String path) =>
      FirebaseStorage.instance.ref('users/$uid/$path');

  static CloudRecord _record(Map<String, dynamic> data) => CloudRecord(
        key: data['key'] as String,
        value: data['value'] as String?,
        rev: data['rev'] as String,
        size: data['size'] as int?,
        hasOriginal: data['original'] == true,
      );

  @override
  Stream<Map<String, CloudRecord>> watch() => _records
      .snapshots(includeMetadataChanges: true)
      // A partial local cache must not be mistaken for the whole library.
      .where((snapshot) => !snapshot.metadata.isFromCache)
      .map((snapshot) => {
            for (final doc in snapshot.docs)
              doc.data()['key'] as String: _record(doc.data()),
          });

  @override
  Future<void> write(CloudRecord record) => _records
      .doc(Uri.encodeComponent(record.key))
      .set({
        'key': record.key,
        'value': record.value,
        'rev': record.rev,
        'size': record.size,
        'original': record.hasOriginal,
      })
      .timeout(_quick);

  @override
  Future<void> upload(String path, Uint8List bytes) async {
    await _file(path).putData(bytes).timeout(_slow);
  }

  @override
  Future<Uint8List> download(String path) async {
    final bytes = await _file(path).getData(100 * 1024 * 1024).timeout(_slow);
    if (bytes == null) throw StateError('Empty download: $path');
    return bytes;
  }

  @override
  Future<void> remove(String path) async {
    try {
      await _file(path).delete().timeout(_quick);
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') rethrow;
    }
  }
}
