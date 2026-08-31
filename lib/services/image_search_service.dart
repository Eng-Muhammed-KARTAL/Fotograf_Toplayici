import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_settings.dart';

class ImageSearchService {
  /// Arama terimine uygun fotoğraflar
  
  static Future<List<String>> searchImages(String query, {int count = 20}) async {
    List<String> allImages = [];
    
    print('🔍 Arama başlıyor: "$query" - $count adet');
    
    // 1. Pixabay API (eğer key varsa)
    if (ApiSettings.pixabayApiKey != null && ApiSettings.pixabayApiKey!.isNotEmpty) {
      try {
        print('📸 Pixabay deneniyor...');
        final pixabayImages = await _searchPixabay(query, count);
        if (pixabayImages.isNotEmpty) {
          print('✅ Pixabay: ${pixabayImages.length} fotoğraf bulundu');
          allImages.addAll(pixabayImages);
        }
      } catch (e) {
        print('❌ Pixabay hatası: $e');
      }
    }
    
    // 2. Pexels API (eğer key varsa)
    if (allImages.length < count && ApiSettings.pexelsApiKey != null && ApiSettings.pexelsApiKey!.isNotEmpty) {
      try {
        print('📸 Pexels deneniyor...');
        final pexelsImages = await _searchPexels(query, count - allImages.length);
        if (pexelsImages.isNotEmpty) {
          print('✅ Pexels: ${pexelsImages.length} fotoğraf bulundu');
          allImages.addAll(pexelsImages);
        }
      } catch (e) {
        print('❌ Pexels hatası: $e');
      }
    }
    
    // 3. SerpAPI (Google Images - CSE ID gerektirmez)
    if (allImages.length < count && ApiSettings.hasSerpApiKey()) {
      try {
        print('🔍 SerpAPI (Google Images) deneniyor...');
        final serpImages = await _searchSerpApi(query, count - allImages.length);
        if (serpImages.isNotEmpty) {
          print('✅ SerpAPI: ${serpImages.length} fotoğraf bulundu');
          allImages.addAll(serpImages);
        }
      } catch (e) {
        print('❌ SerpAPI hatası: $e');
      }
    }
    
    // 4. Google Custom Search API (eğer key varsa)
    if (allImages.length < count && ApiSettings.hasGoogleKey()) {
      try {
        print('🔍 Google Custom Search deneniyor...');
        final googleImages = await _searchGoogle(query, count - allImages.length);
        if (googleImages.isNotEmpty) {
          print('✅ Google: ${googleImages.length} fotoğraf bulundu');
          allImages.addAll(googleImages);
        }
      } catch (e) {
        print('❌ Google hatası: $e');
      }
    }
    
    // 5. API key yoksa veya yeterli sonuç bulunamadıysa
    if (allImages.isEmpty) {
      print('⚠️ API key girilmemiş veya sonuç bulunamadı!');
      print('💡 Ayarlardan Pixabay API key girin (ücretsiz: pixabay.com/api/docs/)');
      // Demo için Picsum kullan
      allImages.addAll(_getLoremPicsumImages(query, count));
    }
    
    print('✅ Toplam ${allImages.length} fotoğraf hazır');
    return allImages.take(count).toList();
  }
  
  /// Pixabay API
  static Future<List<String>> _searchPixabay(String query, int count) async {
    final List<String> imageUrls = [];
    final encodedQuery = Uri.encodeComponent(query);
    final apiKey = ApiSettings.pixabayApiKey!;
    
    int page = 1;
    int perPage = count > 200 ? 200 : count;
    int maxPages = (count / perPage).ceil();
    if (maxPages > 5) maxPages = 5;
    
    while (imageUrls.length < count && page <= maxPages) {
      try {
        final url = 'https://pixabay.com/api/?key=$apiKey&q=$encodedQuery&image_type=photo&per_page=$perPage&page=$page&safesearch=true';
        print('Pixabay sayfa $page...');
        
        final response = await http.get(Uri.parse(url)).timeout(
          const Duration(seconds: 15),
        );
        
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          
          if (data['hits'] != null && data['hits'] is List) {
            final hits = data['hits'] as List;
            if (hits.isEmpty) break;
            
            for (var hit in hits) {
              final imgUrl = hit['webformatURL'] ?? hit['largeImageURL'];
              if (imgUrl != null && imgUrl.toString().isNotEmpty) {
                imageUrls.add(imgUrl.toString());
              }
            }
            print('Sayfa $page: ${hits.length} fotoğraf');
          }
        } else {
          print('Pixabay hata: ${response.statusCode} - ${response.body}');
          break;
        }
        
        page++;
        if (page <= maxPages) {
          await Future.delayed(const Duration(milliseconds: 200));
        }
      } catch (e) {
        print('Pixabay sayfa $page hatası: $e');
        break;
      }
    }
    
    return imageUrls;
  }
  
  /// Pexels API
  static Future<List<String>> _searchPexels(String query, int count) async {
    final List<String> imageUrls = [];
    final encodedQuery = Uri.encodeComponent(query);
    final apiKey = ApiSettings.pexelsApiKey!;
    
    int page = 1;
    int perPage = count > 80 ? 80 : count;
    int maxPages = (count / perPage).ceil();
    if (maxPages > 10) maxPages = 10;
    
    while (imageUrls.length < count && page <= maxPages) {
      try {
        final url = 'https://api.pexels.com/v1/search?query=$encodedQuery&per_page=$perPage&page=$page';
        
        final response = await http.get(
          Uri.parse(url),
          headers: {'Authorization': apiKey},
        ).timeout(const Duration(seconds: 15));
        
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          
          if (data['photos'] != null && data['photos'] is List) {
            final photos = data['photos'] as List;
            if (photos.isEmpty) break;
            
            for (var photo in photos) {
              if (photo['src'] != null) {
                final imgUrl = photo['src']['large'] ?? photo['src']['medium'];
                if (imgUrl != null) {
                  imageUrls.add(imgUrl.toString());
                }
              }
            }
          }
        } else {
          print('Pexels hata: ${response.statusCode}');
          break;
        }
        
        page++;
        if (page <= maxPages) {
          await Future.delayed(const Duration(milliseconds: 100));
        }
      } catch (e) {
        print('Pexels sayfa $page hatası: $e');
        break;
      }
    }
    
    return imageUrls;
  }
  
  /// SerpAPI - Google Images (CSE ID gerektirmez)
  static Future<List<String>> _searchSerpApi(String query, int count) async {
    final List<String> imageUrls = [];
    final encodedQuery = Uri.encodeComponent(query);
    final apiKey = ApiSettings.serpApiKey!;
    
    int start = 0;
    int maxRequests = (count / 100).ceil();
    if (maxRequests > 5) maxRequests = 5;
    
    while (imageUrls.length < count && start < maxRequests * 100) {
      try {
        final url = 'https://serpapi.com/search.json?engine=google_images&q=$encodedQuery&api_key=$apiKey&ijn=${start ~/ 100}';
        print('SerpAPI sayfa ${(start / 100).ceil() + 1}...');
        
        final response = await http.get(Uri.parse(url)).timeout(
          const Duration(seconds: 20),
        );
        
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          
          if (data['images_results'] != null && data['images_results'] is List) {
            final images = data['images_results'] as List;
            if (images.isEmpty) break;
            
            for (var img in images) {
              final imgUrl = img['original'] ?? img['thumbnail'];
              if (imgUrl != null && imgUrl.toString().isNotEmpty) {
                imageUrls.add(imgUrl.toString());
              }
            }
            print('Sayfa ${(start / 100).ceil() + 1}: ${images.length} fotoğraf');
          }
        } else {
          print('SerpAPI hata: ${response.statusCode} - ${response.body}');
          break;
        }
        
        start += 100;
        if (start < maxRequests * 100) {
          await Future.delayed(const Duration(milliseconds: 300));
        }
      } catch (e) {
        print('SerpAPI sayfa ${(start / 100).ceil() + 1} hatası: $e');
        break;
      }
    }
    
    return imageUrls;
  }

  /// Google Custom Search API
  static Future<List<String>> _searchGoogle(String query, int count) async {
    final List<String> imageUrls = [];
    final encodedQuery = Uri.encodeComponent(query);
    final apiKey = ApiSettings.googleApiKey!;
    final searchEngineId = ApiSettings.googleSearchEngineId!;
    
    int startIndex = 1;
    // Google API her sorguda max 10 sonuç döndürür
    int maxRequests = (count / 10).ceil();
    if (maxRequests > 10) maxRequests = 10; // Günlük limit için
    
    while (imageUrls.length < count && startIndex <= maxRequests * 10) {
      try {
        final url = 'https://www.googleapis.com/customsearch/v1?key=$apiKey&cx=$searchEngineId&q=$encodedQuery&searchType=image&num=10&start=$startIndex';
        print('Google sayfa ${(startIndex / 10).ceil()}...');
        
        final response = await http.get(Uri.parse(url)).timeout(
          const Duration(seconds: 15),
        );
        
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          
          if (data['items'] != null && data['items'] is List) {
            final items = data['items'] as List;
            if (items.isEmpty) break;
            
            for (var item in items) {
              final imgUrl = item['link'];
              if (imgUrl != null && imgUrl.toString().isNotEmpty) {
                imageUrls.add(imgUrl.toString());
              }
            }
            print('Sayfa ${(startIndex / 10).ceil()}: ${items.length} fotoğraf');
          }
        } else {
          print('Google hata: ${response.statusCode} - ${response.body}');
          break;
        }
        
        startIndex += 10;
        if (startIndex <= maxRequests * 10) {
          await Future.delayed(const Duration(milliseconds: 200));
        }
      } catch (e) {
        print('Google sayfa ${(startIndex / 10).ceil()} hatası: $e');
        break;
      }
    }
    
    return imageUrls;
  }

  /// Lorem Picsum - Demo/Fallback
  static List<String> _getLoremPicsumImages(String query, int count) {
    final List<String> images = [];
    final seed = query.hashCode.abs();
    
    for (int i = 0; i < count; i++) {
      images.add('https://picsum.photos/seed/${seed + i}/800/600');
    }
    
    return images;
  }
}
