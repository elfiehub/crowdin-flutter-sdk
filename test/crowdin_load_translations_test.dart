import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus_platform_interface/connectivity_plus_platform_interface.dart';
import 'package:crowdin_sdk/crowdin_sdk.dart';
import 'package:crowdin_sdk/src/crowdin_storage.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PathProvider extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  _PathProvider(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

class _Connectivity extends Fake
    with MockPlatformInterfaceMixin
    implements ConnectivityPlatform {
  ConnectivityResult result = ConnectivityResult.wifi;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => [result];
}

const _locale = Locale('en');
const _timestampKey = 'crowdin_sdk.translation_timestamp';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late File cacheFile;
  late _Connectivity connectivity;
  late int requests;

  /// The server: a manifest of [timestamp] (null: it cannot be reached) and one
  /// file that holds [text].
  void serve({required int? timestamp, String text = 'new'}) {
    Crowdin.api.client = MockClient((request) async {
      requests++;
      if (timestamp == null) throw const SocketException('offline');
      return request.url.path.endsWith('manifest.json')
          ? http.Response(
              jsonEncode({
                'timestamp': timestamp,
                'languages': ['en'],
                'mapping': [],
                'content': {
                  'en': ['/content/app.arb']
                },
              }),
              200)
          : http.Response(jsonEncode({'title': text}), 200);
    });
  }

  Future<void> cache({required int timestamp}) async {
    SharedPreferences.setMockInitialValues({_timestampKey: timestamp});
    final storage = CrowdinStorage();
    await storage.init();
    await storage.setDistribution({'@@locale': 'en', 'title': 'cached'});
  }

  Future<int?> savedTimestamp() async =>
      (await SharedPreferences.getInstance()).getInt(_timestampKey);

  setUp(() async {
    requests = 0;
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('crowdin_test_');
    cacheFile = File('${tempDir.path}/crowdin_translations/en.json');
    PathProviderPlatform.instance = _PathProvider(tempDir.path);
    ConnectivityPlatform.instance = connectivity = _Connectivity();
    Crowdin.arb = null;
    Crowdin.manifest = null;
  });

  tearDown(() => tempDir.delete(recursive: true));

  test('a download is shown and cached with its timestamp', () async {
    serve(timestamp: 2);
    await Crowdin.init(distributionHash: 'hash');
    await Crowdin.loadTranslations(_locale);

    expect(Crowdin.getText('en', 'title'), 'new');
    expect(jsonDecode(cacheFile.readAsStringSync())['title'], 'new');
    expect(await savedTimestamp(), 2);
  });

  test(
      'the timestamp is not saved when the file cannot be written, and the download is still shown',
      () async {
    serve(timestamp: 2);
    await Crowdin.init(distributionHash: 'hash');
    // a folder in the place of the file: the write fails
    Directory(cacheFile.path).createSync(recursive: true);
    await Crowdin.loadTranslations(_locale);

    expect(Crowdin.getText('en', 'title'), 'new');
    expect(await savedTimestamp(), isNull);
  });

  test(
      'an outdated cached translation is shown when downloading is not allowed',
      () async {
    await cache(timestamp: 1);
    serve(timestamp: 2);
    connectivity.result = ConnectivityResult.mobile;
    await Crowdin.init(
        distributionHash: 'hash', connectionType: InternetConnectionType.wifi);
    await Crowdin.loadTranslations(_locale);

    expect(Crowdin.getText('en', 'title'), 'cached');
    expect(await savedTimestamp(), 1);
  });

  test('nothing is read or downloaded when Crowdin is disabled', () async {
    await cache(timestamp: 1);
    serve(timestamp: 2);
    await Crowdin.init(distributionHash: 'hash', isEnabled: false);
    await Crowdin.loadTranslations(_locale);

    expect(Crowdin.getText('en', 'title'), isNull);
    expect(requests, 0);
  });

  test('disabling Crowdin drops the translation loaded before', () async {
    serve(timestamp: 2);
    await Crowdin.init(distributionHash: 'hash');
    await Crowdin.loadTranslations(_locale);
    await Crowdin.init(distributionHash: 'hash', isEnabled: false);

    expect(Crowdin.getText('en', 'title'), isNull);
  });

  test('a manifest that takes too long is given up', () async {
    Crowdin.api.client = MockClient((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      return http.Response('{}', 200);
    });

    final manifest = await Crowdin.api.getManifest(
        distributionHash: 'hash', timeout: const Duration(milliseconds: 20));

    expect(manifest, isNull);
  });
}
