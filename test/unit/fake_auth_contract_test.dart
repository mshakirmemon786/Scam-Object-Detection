import 'package:flutter_test/flutter_test.dart';
import 'package:scaim_project/features/auth/fake_auth_repository.dart';

import '../helpers/auth_contract.dart';

void main() {
  var n = 0;
  group('FakeAuthRepository follows the auth contract', () {
    authContract(
      create: () => FakeAuthRepository(latency: Duration.zero),
      uniqueEmail: () => 'user${n++}@example.com',
      setOffline: (repo, offline) async =>
          (repo as FakeAuthRepository).offline = offline,
      setRecentLogin: (repo, v) => (repo as FakeAuthRepository).recentLogin = v,
    );
  });
}
