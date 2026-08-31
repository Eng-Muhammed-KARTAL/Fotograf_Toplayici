import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// API türleri
enum ApiType {
  serpApi,      // SerpAPI - Google Images
  googleCustom, // Google Custom Search (CSE ID gerekli)
  pixabay,      // Pixabay
  pexels,       // Pexels
  unsplash,     // Unsplash
}

/// API Key yapılandırma modeli
class ApiKeyConfig {
  final String id;
  final String name;
  final ApiType type;
  final Map<String, String> credentials; // apiKey, cseId vb.
  final DateTime createdAt;

  ApiKeyConfig({
    required this.id,
    required this.name,
    required this.type,
    required this.credentials,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  /// API tipine göre gerekli alan bilgileri
  static List<ApiFieldInfo> getRequiredFields(ApiType type) {
    switch (type) {
      case ApiType.serpApi:
        return [
          ApiFieldInfo(key: 'apiKey', label: 'API Key', hint: 'SerpAPI key girin...'),
        ];
      case ApiType.googleCustom:
        return [
          ApiFieldInfo(key: 'apiKey', label: 'API Key', hint: 'Google API key girin...'),
          ApiFieldInfo(key: 'cseId', label: 'Search Engine ID (CSE ID)', hint: 'CSE ID girin...'),
        ];
      case ApiType.pixabay:
        return [
          ApiFieldInfo(key: 'apiKey', label: 'API Key', hint: 'Pixabay API key girin...'),
        ];
      case ApiType.pexels:
        return [
          ApiFieldInfo(key: 'apiKey', label: 'API Key', hint: 'Pexels API key girin...'),
        ];
      case ApiType.unsplash:
        return [
          ApiFieldInfo(key: 'accessKey', label: 'Access Key', hint: 'Unsplash Access Key girin...'),
        ];
    }
  }

  /// API tipinin görünen adı
  static String getTypeName(ApiType type) {
    switch (type) {
      case ApiType.serpApi:
        return 'SerpAPI (Google Images)';
      case ApiType.googleCustom:
        return 'Google Custom Search';
      case ApiType.pixabay:
        return 'Pixabay';
      case ApiType.pexels:
        return 'Pexels';
      case ApiType.unsplash:
        return 'Unsplash';
    }
  }

  /// API tipinin ikonu
  static String getTypeIcon(ApiType type) {
    switch (type) {
      case ApiType.serpApi:
        return '🔍';
      case ApiType.googleCustom:
        return '🌐';
      case ApiType.pixabay:
        return '📸';
      case ApiType.pexels:
        return '🖼️';
      case ApiType.unsplash:
        return '📷';
    }
  }

  /// JSON'a dönüştür
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'type': type.index,
    'credentials': credentials,
    'createdAt': createdAt.toIso8601String(),
  };

  /// JSON'dan oluştur
  factory ApiKeyConfig.fromJson(Map<String, dynamic> json) => ApiKeyConfig(
    id: json['id'],
    name: json['name'],
    type: ApiType.values[json['type']],
    credentials: Map<String, String>.from(json['credentials']),
    createdAt: DateTime.parse(json['createdAt']),
  );
}

/// API alanı bilgisi
class ApiFieldInfo {
  final String key;
  final String label;
  final String hint;

  ApiFieldInfo({required this.key, required this.label, required this.hint});
}

/// API Ayarları Yöneticisi
class ApiSettings {
  static List<ApiKeyConfig> _apiKeys = [];
  static String? _activeApiKeyId;
  
  static const String _apiKeysKey = 'api_keys_list';
  static const String _activeKeyKey = 'active_api_key_id';

  /// Tüm API key'leri
  static List<ApiKeyConfig> get apiKeys => List.unmodifiable(_apiKeys);
  
  /// Aktif API key
  static ApiKeyConfig? get activeApiKey {
    if (_activeApiKeyId == null) return null;
    try {
      return _apiKeys.firstWhere((k) => k.id == _activeApiKeyId);
    } catch (e) {
      return _apiKeys.isNotEmpty ? _apiKeys.first : null;
    }
  }

  /// Uygulama başlangıcında yükle
  static Future<void> loadKeys() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Kayıtlı API key'leri yükle
    final keysJson = prefs.getString(_apiKeysKey);
    if (keysJson != null && keysJson.isNotEmpty) {
      try {
        final List<dynamic> keysList = json.decode(keysJson);
        _apiKeys = keysList.map((k) => ApiKeyConfig.fromJson(k)).toList();
      } catch (e) {
        print('API key yükleme hatası: $e');
        _apiKeys = [];
      }
    }
    
    // Aktif key'i yükle
    _activeApiKeyId = prefs.getString(_activeKeyKey);
    
    // İlk kez açılıyorsa varsayılan API'leri ekle
    if (_apiKeys.isEmpty) {
      await _addDefaultApis();
    }
    
    // Aktif key yoksa ilkini seç
    if (_activeApiKeyId == null && _apiKeys.isNotEmpty) {
      _activeApiKeyId = _apiKeys.first.id;
      await prefs.setString(_activeKeyKey, _activeApiKeyId!);
    }
    
    print('🔑 ${_apiKeys.length} API key yüklendi');
    print('   Aktif: ${activeApiKey?.name ?? "Yok"}');
  }

  /// Varsayılan API'leri ekle
  static Future<void> _addDefaultApis() async {
    // Google API (mevcut)
    await addApiKey(ApiKeyConfig(
      id: 'default_serp',
      name: 'Google API',
      type: ApiType.serpApi,
      credentials: {
        'apiKey': '8a8395cdf28d3e79f59fdfc44843c87e30713096c73648b667da17f37450c539',
      },
    ));
  }

  /// Yeni API key ekle
  static Future<void> addApiKey(ApiKeyConfig config) async {
    _apiKeys.add(config);
    await _saveKeys();
    
    // İlk eklenen ise aktif yap
    if (_apiKeys.length == 1) {
      await setActiveApiKey(config.id);
    }
  }

  /// API key güncelle
  static Future<void> updateApiKey(String id, ApiKeyConfig newConfig) async {
    final index = _apiKeys.indexWhere((k) => k.id == id);
    if (index != -1) {
      _apiKeys[index] = newConfig;
      await _saveKeys();
    }
  }

  /// API key sil
  static Future<void> deleteApiKey(String id) async {
    _apiKeys.removeWhere((k) => k.id == id);
    await _saveKeys();
    
    // Silinen aktifse, ilkini aktif yap
    if (_activeApiKeyId == id && _apiKeys.isNotEmpty) {
      await setActiveApiKey(_apiKeys.first.id);
    } else if (_apiKeys.isEmpty) {
      _activeApiKeyId = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_activeKeyKey);
    }
  }

  /// Aktif API key'i değiştir
  static Future<void> setActiveApiKey(String id) async {
    _activeApiKeyId = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeKeyKey, id);
    print('✅ Aktif API değişti: ${activeApiKey?.name}');
  }

  /// Key'leri kaydet
  static Future<void> _saveKeys() async {
    final prefs = await SharedPreferences.getInstance();
    final keysJson = json.encode(_apiKeys.map((k) => k.toJson()).toList());
    await prefs.setString(_apiKeysKey, keysJson);
  }

  /// Aktif API'nin bilgilerini al (eski kodlarla uyumluluk için)
  static String? get serpApiKey {
    final active = activeApiKey;
    if (active?.type == ApiType.serpApi) {
      return active?.credentials['apiKey'];
    }
    // SerpAPI tipinde herhangi bir key var mı?
    for (var key in _apiKeys) {
      if (key.type == ApiType.serpApi) {
        return key.credentials['apiKey'];
      }
    }
    return null;
  }

  static String? get googleApiKey {
    final active = activeApiKey;
    if (active?.type == ApiType.googleCustom) {
      return active?.credentials['apiKey'];
    }
    for (var key in _apiKeys) {
      if (key.type == ApiType.googleCustom) {
        return key.credentials['apiKey'];
      }
    }
    return null;
  }

  static String? get googleSearchEngineId {
    final active = activeApiKey;
    if (active?.type == ApiType.googleCustom) {
      return active?.credentials['cseId'];
    }
    for (var key in _apiKeys) {
      if (key.type == ApiType.googleCustom) {
        return key.credentials['cseId'];
      }
    }
    return null;
  }

  static String? get pixabayApiKey {
    final active = activeApiKey;
    if (active?.type == ApiType.pixabay) {
      return active?.credentials['apiKey'];
    }
    for (var key in _apiKeys) {
      if (key.type == ApiType.pixabay) {
        return key.credentials['apiKey'];
      }
    }
    return null;
  }

  static String? get pexelsApiKey {
    final active = activeApiKey;
    if (active?.type == ApiType.pexels) {
      return active?.credentials['apiKey'];
    }
    for (var key in _apiKeys) {
      if (key.type == ApiType.pexels) {
        return key.credentials['apiKey'];
      }
    }
    return null;
  }

  static bool hasValidKey() {
    return _apiKeys.isNotEmpty;
  }

  static bool hasSerpApiKey() {
    return serpApiKey != null && serpApiKey!.isNotEmpty;
  }

  static bool hasGoogleKey() {
    return googleApiKey != null && googleApiKey!.isNotEmpty && 
           googleSearchEngineId != null && googleSearchEngineId!.isNotEmpty;
  }
}
