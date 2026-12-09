import 'dart:convert';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;

class Cloud {
  static const List<String> _scopes = <String>[drive.DriveApi.driveAppdataScope];
  static const String _name = 'psybot-backup.json';
  static bool _ready = false;
  static GoogleSignInAccount? _user;

  static Future<void> _start() async {
    if (_ready) return;
    await GoogleSignIn.instance.initialize();
    _ready = true;
  }

  static Future<String?> signIn() async {
    try {
      await _start();
      _user = await GoogleSignIn.instance.authenticate(scopeHint: _scopes);
      await _user!.authorizationClient.authorizeScopes(_scopes);
      return _user!.email;
    } catch (_) {
      return null;
    }
  }

  static Future<void> signOut() async {
    try {
      await _start();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    _user = null;
  }

  static Future<drive.DriveApi?> _api() async {
    try {
      await _start();
      _user ??= await GoogleSignIn.instance.attemptLightweightAuthentication();
      final GoogleSignInAccount? u = _user;
      if (u == null) return null;
      final GoogleSignInClientAuthorization auth =
          await u.authorizationClient.authorizationForScopes(_scopes) ??
          await u.authorizationClient.authorizeScopes(_scopes);
      return drive.DriveApi(auth.authClient(scopes: _scopes));
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _find(drive.DriveApi api) async {
    final drive.FileList list = await api.files.list(
      spaces: 'appDataFolder',
      q: "name = '$_name'",
      $fields: 'files(id)',
    );
    final List<drive.File> files = list.files ?? <drive.File>[];
    return files.isEmpty ? null : files.first.id;
  }

  static Future<bool> upload(String text) async {
    final drive.DriveApi? api = await _api();
    if (api == null) return false;
    try {
      final List<int> bytes = utf8.encode(text);
      final drive.Media media = drive.Media(Stream<List<int>>.value(bytes), bytes.length);
      final String? id = await _find(api);
      if (id == null) {
        await api.files.create(
          drive.File()
            ..name = _name
            ..parents = <String>['appDataFolder'],
          uploadMedia: media,
        );
      } else {
        await api.files.update(drive.File(), id, uploadMedia: media);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> download() async {
    final drive.DriveApi? api = await _api();
    if (api == null) return null;
    try {
      final String? id = await _find(api);
      if (id == null) return null;
      final Object r = await api.files.get(
        id,
        downloadOptions: drive.DownloadOptions.fullMedia,
      );
      if (r is! drive.Media) return null;
      final List<int> bytes = <int>[];
      await for (final List<int> chunk in r.stream) {
        bytes.addAll(chunk);
      }
      return utf8.decode(bytes);
    } catch (_) {
      return null;
    }
  }
}
