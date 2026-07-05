import '../core/storage/json_file_store.dart';
import '../models/app_config.dart';

class AppConfigService {
  AppConfigService(this._store);

  static const _fileName = 'app_config.json';

  final JsonFileStore _store;
  AppConfig? _config;

  AppConfig? get cachedConfig => _config;

  Future<AppConfig> load() async {
    final json = await _store.readMap(_fileName);
    _config = json == null ? AppConfig.defaults() : AppConfig.fromJson(json);
    await save(_config!);
    return _config!;
  }

  Future<void> save(AppConfig config) async {
    _config = config;
    await _store.writeMap(_fileName, config.toJson());
  }
}
