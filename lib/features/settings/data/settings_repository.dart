import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SettingsRepository {
  SettingsRepository(this._storage);

  final FlutterSecureStorage _storage;

  Future<SettingsState> load() async {
    return SettingsState(
      apiKey: await _storage.read(key: 'user_api_key') ?? '',
      provider: await _storage.read(key: 'llm_provider') ?? 'groq',
    );
  }

  Future<void> save({required String apiKey, required String provider}) async {
    if (apiKey.trim().isEmpty) {
      await _storage.delete(key: 'user_api_key');
    } else {
      await _storage.write(key: 'user_api_key', value: apiKey.trim());
    }
    await _storage.write(key: 'llm_provider', value: provider);
  }
}

class SettingsState {
  const SettingsState({required this.apiKey, required this.provider});

  final String apiKey;
  final String provider;
}
