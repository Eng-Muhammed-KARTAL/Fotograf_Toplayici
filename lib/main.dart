import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:cached_network_image/cached_network_image.dart';
import 'services/image_search_service.dart';
import 'services/download_service.dart';
import 'services/api_settings.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiSettings.loadKeys();
  runApp(const FotoToplayiciApp());
}

class FotoToplayiciApp extends StatelessWidget {
  const FotoToplayiciApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fotoğraf Toplayıcı',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6366F1),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF0F0F23),
        fontFamily: 'Segoe UI',
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _folderController = TextEditingController();
  final TextEditingController _countController = TextEditingController(text: '10');
  
  bool _isAutoMode = true;
  bool _isSearching = false;
  bool _isDownloading = false;
  List<String> _imageUrls = [];
  Set<int> _selectedIndices = {};
  String _statusMessage = '';
  
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeInOut);
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _searchController.dispose();
    _folderController.dispose();
    _countController.dispose();
    super.dispose();
  }

  Future<void> _searchImages() async {
    if (_searchController.text.trim().isEmpty) {
      _showSnackBar('Lütfen bir arama terimi girin!', isError: true);
      return;
    }
    
    if (_folderController.text.trim().isEmpty) {
      _showSnackBar('Lütfen bir klasör adı girin!', isError: true);
      return;
    }

    setState(() {
      _isSearching = true;
      _imageUrls = [];
      _selectedIndices = {};
      _statusMessage = 'Fotoğraflar aranıyor...';
    });

    try {
      final count = int.tryParse(_countController.text) ?? 20;
      final images = await ImageSearchService.searchImages(
        _searchController.text.trim(),
        count: count > 500 ? 500 : count,
      );
      
      setState(() {
        _imageUrls = images;
        _isSearching = false;
        _statusMessage = '${images.length} fotoğraf bulundu';
      });

      if (_isAutoMode && images.isNotEmpty) {
        await _downloadImages(images.take(count).toList());
      }
    } catch (e) {
      setState(() {
        _isSearching = false;
        _statusMessage = 'Hata: $e';
      });
      _showSnackBar('Arama sırasında hata oluştu: $e', isError: true);
    }
  }

  Future<void> _downloadImages(List<String> urls) async {
    setState(() {
      _isDownloading = true;
      _statusMessage = 'İndirme başlıyor...';
    });

    try {
      final folderName = _folderController.text.trim();
      final searchTerm = _searchController.text.trim();
      
      int successCount = 0;
      for (int i = 0; i < urls.length; i++) {
        try {
          final response = await http.get(Uri.parse(urls[i]));
          if (response.statusCode == 200) {
            final fileName = '${folderName}_${searchTerm}_${i + 1}.jpg';
            
            await DownloadService.downloadFile(
              response.bodyBytes,
              fileName,
              folderName,
            );
            
            successCount++;
            setState(() {
              _statusMessage = '$successCount / ${urls.length} indiriliyor...';
            });
            
            // Küçük gecikme
            await Future.delayed(const Duration(milliseconds: 100));
          }
        } catch (e) {
          print('Dosya indirme hatası: $e');
        }
      }

      setState(() {
        _isDownloading = false;
        _statusMessage = kIsWeb 
            ? '$successCount fotoğraf indirildi! (İndirilenler klasörüne bakın)'
            : '$successCount fotoğraf "$folderName" klasörüne kaydedildi!';
      });
      
      _showSnackBar('$successCount fotoğraf başarıyla indirildi!', isError: false);
    } catch (e) {
      setState(() {
        _isDownloading = false;
        _statusMessage = 'İndirme hatası: $e';
      });
      _showSnackBar('İndirme sırasında hata oluştu!', isError: true);
    }
  }

  void _toggleImageSelection(int index) {
    setState(() {
      if (_selectedIndices.contains(index)) {
        _selectedIndices.remove(index);
      } else {
        _selectedIndices.add(index);
      }
    });
  }

  Future<void> _downloadSelectedImages() async {
    if (_selectedIndices.isEmpty) {
      _showSnackBar('Lütfen indirmek istediğiniz fotoğrafları seçin!', isError: true);
      return;
    }
    
    final selectedUrls = _selectedIndices.map((i) => _imageUrls[i]).toList();
    await _downloadImages(selectedUrls);
    setState(() {
      _selectedIndices = {};
    });
  }

  void _showSnackBar(String message, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0F0F23),
              Color(0xFF1A1A3E),
              Color(0xFF0F0F23),
            ],
          ),
        ),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnim,
            child: Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSearchCard(),
                        const SizedBox(height: 16),
                        _buildModeSelector(),
                        const SizedBox(height: 16),
                        if (_isAutoMode) _buildCountInput(),
                        const SizedBox(height: 20),
                        _buildSearchButton(),
                        const SizedBox(height: 16),
                        _buildStatusIndicator(),
                        const SizedBox(height: 16),
                        if (!_isAutoMode && _imageUrls.isNotEmpty) ...[
                          _buildManualModeActions(),
                          const SizedBox(height: 16),
                          _buildImageGrid(),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF6366F1).withOpacity(0.4),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(Icons.photo_library_rounded, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fotoğraf Toplayıcı',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
                Text(
                  'İstediğin fotoğrafları kolayca topla',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white54,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _showApiKeyDialog,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.settings,
                color: ApiSettings.hasValidKey() ? const Color(0xFF10B981) : Colors.white54,
                size: 24,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showApiKeyDialog() {
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A3E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.key, color: Color(0xFF6366F1)),
              const SizedBox(width: 12),
              const Expanded(child: Text('API Yönetimi', style: TextStyle(color: Colors.white))),
              // Yeni API Ekle butonu
              GestureDetector(
                onTap: () => _showAddApiDialog(context, setDialogState),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.add, color: Color(0xFF10B981), size: 22),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aktif API\'ye tıklayarak değiştirebilirsin',
                  style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12),
                ),
                const SizedBox(height: 16),
                
                // API Listesi
                if (ApiSettings.apiKeys.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    child: const Center(
                      child: Text(
                        'Henüz API eklenmedi\n+ butonuna tıklayarak ekle',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white54),
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 350),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: ApiSettings.apiKeys.length,
                      itemBuilder: (context, index) {
                        final apiKey = ApiSettings.apiKeys[index];
                        final isActive = ApiSettings.activeApiKey?.id == apiKey.id;
                        
                        return GestureDetector(
                          onTap: () async {
                            await ApiSettings.setActiveApiKey(apiKey.id);
                            setDialogState(() {});
                            setState(() {});
                            _showSnackBar('${apiKey.name} aktif edildi!', isError: false);
                          },
                          onLongPress: () => _showApiOptionsDialog(context, apiKey, setDialogState),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isActive 
                                  ? const Color(0xFF6366F1).withOpacity(0.2)
                                  : Colors.white.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isActive 
                                    ? const Color(0xFF6366F1) 
                                    : Colors.white.withOpacity(0.1),
                                width: isActive ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                // İkon
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isActive 
                                        ? const Color(0xFF6366F1).withOpacity(0.3)
                                        : Colors.white.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    ApiKeyConfig.getTypeIcon(apiKey.type),
                                    style: const TextStyle(fontSize: 20),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                // Bilgiler
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              apiKey.name,
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                                                fontSize: 15,
                                              ),
                                            ),
                                          ),
                                          if (isActive)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF10B981),
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: const Text(
                                                'AKTİF',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        ApiKeyConfig.getTypeName(apiKey.type),
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.5),
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                // Ok işareti
                                Icon(
                                  isActive ? Icons.check_circle : Icons.radio_button_unchecked,
                                  color: isActive ? const Color(0xFF10B981) : Colors.white30,
                                  size: 22,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Kapat', style: TextStyle(color: Colors.white54)),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddApiDialog(BuildContext parentContext, StateSetter setParentState) {
    ApiType? selectedType;
    final nameController = TextEditingController();
    final Map<String, TextEditingController> fieldControllers = {};
    
    showDialog(
      context: parentContext,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A3E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.add_circle, color: Color(0xFF10B981)),
              SizedBox(width: 12),
              Text('Yeni API Ekle', style: TextStyle(color: Colors.white)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // API Tipi Seçimi
                const Text('API Türü:', style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ApiType.values.map((type) {
                    final isSelected = selectedType == type;
                    return GestureDetector(
                      onTap: () {
                        setDialogState(() {
                          selectedType = type;
                          fieldControllers.clear();
                          for (var field in ApiKeyConfig.getRequiredFields(type)) {
                            fieldControllers[field.key] = TextEditingController();
                          }
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected 
                              ? const Color(0xFF6366F1).withOpacity(0.3)
                              : Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected 
                                ? const Color(0xFF6366F1) 
                                : Colors.white.withOpacity(0.1),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(ApiKeyConfig.getTypeIcon(type)),
                            const SizedBox(width: 6),
                            Text(
                              ApiKeyConfig.getTypeName(type).split(' ').first,
                              style: TextStyle(
                                color: isSelected ? Colors.white : Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                
                if (selectedType != null) ...[
                  const SizedBox(height: 20),
                  
                  // API Adı
                  const Text('API Adı:', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'örn: Kişisel Google API',
                      hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.05),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  
                  // Gerekli Alanlar
                  ...ApiKeyConfig.getRequiredFields(selectedType!).map((field) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${field.label}:', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                        const SizedBox(height: 8),
                        TextField(
                          controller: fieldControllers[field.key],
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: field.hint,
                            hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
                            filled: true,
                            fillColor: Colors.white.withOpacity(0.05),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    );
                  }),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal', style: TextStyle(color: Colors.white54)),
            ),
            if (selectedType != null)
              ElevatedButton(
                onPressed: () async {
                  if (nameController.text.trim().isEmpty) {
                    _showSnackBar('Lütfen API adı girin!', isError: true);
                    return;
                  }
                  
                  // Tüm alanları kontrol et
                  final credentials = <String, String>{};
                  for (var entry in fieldControllers.entries) {
                    if (entry.value.text.trim().isEmpty) {
                      _showSnackBar('Lütfen tüm alanları doldurun!', isError: true);
                      return;
                    }
                    credentials[entry.key] = entry.value.text.trim();
                  }
                  
                  // Yeni API ekle
                  final newApi = ApiKeyConfig(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    name: nameController.text.trim(),
                    type: selectedType!,
                    credentials: credentials,
                  );
                  
                  await ApiSettings.addApiKey(newApi);
                  Navigator.pop(context);
                  setParentState(() {});
                  setState(() {});
                  _showSnackBar('${newApi.name} eklendi!', isError: false);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Ekle', style: TextStyle(color: Colors.white)),
              ),
          ],
        ),
      ),
    );
  }

  void _showApiOptionsDialog(BuildContext parentContext, ApiKeyConfig apiKey, StateSetter setParentState) {
    showDialog(
      context: parentContext,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A3E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(apiKey.name, style: const TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.check_circle, color: Color(0xFF10B981)),
              title: const Text('Aktif Yap', style: TextStyle(color: Colors.white)),
              onTap: () async {
                await ApiSettings.setActiveApiKey(apiKey.id);
                Navigator.pop(context);
                setParentState(() {});
                setState(() {});
                _showSnackBar('${apiKey.name} aktif edildi!', isError: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Sil', style: TextStyle(color: Colors.red)),
              onTap: () async {
                await ApiSettings.deleteApiKey(apiKey.id);
                Navigator.pop(context);
                setParentState(() {});
                setState(() {});
                _showSnackBar('${apiKey.name} silindi!', isError: false);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '🔍 Ne aramak istiyorsun?',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'örn: kedi, araba, manzara...',
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
              prefixIcon: const Icon(Icons.search, color: Color(0xFF6366F1)),
              filled: true,
              fillColor: Colors.white.withOpacity(0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '📁 Klasör Adı',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _folderController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'örn: Kediler, Arabalar...',
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
              prefixIcon: const Icon(Icons.folder_rounded, color: Color(0xFF8B5CF6)),
              filled: true,
              fillColor: Colors.white.withOpacity(0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFF8B5CF6), width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeSelector() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _isAutoMode = true),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  gradient: _isAutoMode
                      ? const LinearGradient(
                          colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                        )
                      : null,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: _isAutoMode
                      ? [
                          BoxShadow(
                            color: const Color(0xFF6366F1).withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.auto_awesome,
                      color: _isAutoMode ? Colors.white : Colors.white54,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Otomatik',
                      style: TextStyle(
                        color: _isAutoMode ? Colors.white : Colors.white54,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _isAutoMode = false),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  gradient: !_isAutoMode
                      ? const LinearGradient(
                          colors: [Color(0xFFEC4899), Color(0xFFF472B6)],
                        )
                      : null,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: !_isAutoMode
                      ? [
                          BoxShadow(
                            color: const Color(0xFFEC4899).withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.touch_app,
                      color: !_isAutoMode ? Colors.white : Colors.white54,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Manuel',
                      style: TextStyle(
                        color: !_isAutoMode ? Colors.white : Colors.white54,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountInput() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '🔢 Kaç fotoğraf indirilsin?',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _countController,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white, fontSize: 18),
            textAlign: TextAlign.center,
            decoration: InputDecoration(
              hintText: '10',
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
              filled: true,
              fillColor: Colors.white.withOpacity(0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Maksimum 500 fotoğraf seçebilirsiniz',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withOpacity(0.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchButton() {
    return GestureDetector(
      onTap: (_isSearching || _isDownloading) ? null : _searchImages,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          gradient: (_isSearching || _isDownloading)
              ? LinearGradient(
                  colors: [Colors.grey.shade700, Colors.grey.shade600],
                )
              : const LinearGradient(
                  colors: [Color(0xFF6366F1), Color(0xFF8B5CF6), Color(0xFFEC4899)],
                ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            if (!_isSearching && !_isDownloading)
              BoxShadow(
                color: const Color(0xFF6366F1).withOpacity(0.4),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_isSearching || _isDownloading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            else
              const Icon(Icons.rocket_launch, color: Colors.white, size: 22),
            const SizedBox(width: 12),
            Text(
              _isSearching
                  ? 'Aranıyor...'
                  : _isDownloading
                      ? 'İndiriliyor...'
                      : _isAutoMode
                          ? 'Ara ve İndir'
                          : 'Fotoğrafları Ara',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusIndicator() {
    if (_statusMessage.isEmpty) return const SizedBox.shrink();
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          if (_isSearching || _isDownloading)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFF6366F1),
              ),
            )
          else
            const Icon(Icons.info_outline, color: Color(0xFF6366F1), size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _statusMessage,
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManualModeActions() {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${_selectedIndices.length} fotoğraf seçildi',
              style: const TextStyle(color: Colors.white70),
            ),
          ),
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: _isDownloading ? null : _downloadSelectedImages,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF10B981), Color(0xFF34D399)],
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10B981).withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(
                  Icons.download_rounded,
                  color: Colors.white.withOpacity(0.9),
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Seçilenleri İndir',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImageGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1,
      ),
      itemCount: _imageUrls.length,
      itemBuilder: (context, index) {
        final isSelected = _selectedIndices.contains(index);
        return GestureDetector(
          onTap: () => _toggleImageSelection(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? const Color(0xFF10B981) : Colors.transparent,
                width: 3,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: const Color(0xFF10B981).withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: _imageUrls[index],
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      color: Colors.white.withOpacity(0.05),
                      child: const Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF6366F1),
                        ),
                      ),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: Colors.white.withOpacity(0.05),
                      child: const Icon(Icons.error, color: Colors.red),
                    ),
                  ),
                  if (isSelected)
                    Container(
                      color: const Color(0xFF10B981).withOpacity(0.3),
                      child: const Center(
                        child: Icon(
                          Icons.check_circle,
                          color: Colors.white,
                          size: 48,
                        ),
                      ),
                    ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${index + 1}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
