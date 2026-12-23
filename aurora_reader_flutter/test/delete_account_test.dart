import 'dart:typed_data';

import 'package:aurora_reader/core/data/local_library.dart';
import 'package:aurora_reader/services/account/delete_account.dart';
import 'package:aurora_reader/services/auth/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'sync_test.dart' show FakeCloud;

class FakeAuth implements AuthService {
  bool deleted = false;
  bool failDelete = false;

  @override
  Future<void> reauthenticate({String? password}) async {
    if (password != 'right') throw const AuthException('Incorrect password.');
  }

  @override
  Future<void> deleteAccount() async {
    if (failDelete) throw const AuthException('Network error.');
    deleted = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeAuth auth;
  late FakeCloud cloud;
  late List<String> steps;

  setUp(() {
    auth = FakeAuth();
    cloud = FakeCloud()..files['books/a/original'] = Uint8List(1);
    steps = [];
  });

  Future<void> delete(String password) => deleteAccountAndData(
        auth: auth,
        cloud: cloud,
        password: password,
        stopSync: () async => steps.add('stop'),
        resumeSync: () async => steps.add('resume'),
        eraseLocal: () async => steps.add('erase'),
      );

  test('removes the cloud data, the account and the local copy', () async {
    await delete('right');
    expect(cloud.files, isEmpty);
    expect(cloud.refusingUploads, isTrue);
    expect(auth.deleted, isTrue);
    expect(steps, ['stop', 'erase']);
  });

  test('a wrong password deletes nothing', () async {
    await expectLater(delete('wrong'), throwsA(isA<AuthException>()));
    expect(cloud.files, isNotEmpty);
    expect(cloud.refusingUploads, isFalse);
    expect(steps, isEmpty);
  });

  test('a failure keeps the account and the local copy', () async {
    for (final fail in [
      () => cloud.failWipe = true,
      () => auth.failDelete = true,
    ]) {
      cloud = FakeCloud();
      auth = FakeAuth();
      steps = [];
      fail();
      await expectLater(delete('right'), throwsA(anything));
      expect(auth.deleted, isFalse);
      expect(cloud.refusingUploads, isFalse);
      expect(steps, ['stop', 'resume']);
    }
  });

  test('erasing keeps device settings and frees the library', () async {
    final box =
        await Hive.openBox(LocalLibrary.deviceBox, bytes: Uint8List(0));
    await LocalLibrary.open('me');
    await box.put('book_a', '{}');
    await box.put('llm_api_key_x', 'secret');
    await box.put('onboarding_seen', true);
    await LocalLibrary.erase();
    expect(box.keys, ['onboarding_seen']);
    await box.close();
  });
}
