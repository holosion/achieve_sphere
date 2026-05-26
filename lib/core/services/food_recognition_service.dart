import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class FoodScanItem {
  const FoodScanItem({
    required this.name,
    required this.calories,
    this.proteinGrams,
    this.carbsGrams,
    this.fatGrams,
  });

  final String name;
  final int calories;
  final int? proteinGrams;
  final int? carbsGrams;
  final int? fatGrams;

  factory FoodScanItem.fromJson(Map<String, dynamic> json) {
    return FoodScanItem(
      name: (json['name'] as String? ?? 'Food').trim(),
      calories: (json['calories'] as num? ?? 0).round(),
      proteinGrams: (json['protein_g'] as num?)?.round(),
      carbsGrams: (json['carbs_g'] as num?)?.round(),
      fatGrams: (json['fat_g'] as num?)?.round(),
    );
  }
}

class FoodScanResult {
  const FoodScanResult({
    required this.items,
    required this.totalCalories,
    this.label,
  });

  final List<FoodScanItem> items;
  final int totalCalories;
  final String? label;
}

class FoodRecognitionException implements Exception {
  const FoodRecognitionException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FoodRecognitionService {
  static const _apiKey = String.fromEnvironment('OPENAI_API_KEY');
  static const _model = String.fromEnvironment(
    'OPENAI_VISION_MODEL',
    defaultValue: 'gpt-4o-mini',
  );

  Future<FoodScanResult> analyzeImage(String imagePath) async {
    if (_apiKey.isEmpty) {
      throw const FoodRecognitionException(
        'Add your OpenAI API key with --dart-define=OPENAI_API_KEY=your_key to scan food.',
      );
    }

    final file = File(imagePath);
    if (!await file.exists()) {
      throw const FoodRecognitionException('Image file could not be found.');
    }

    final bytes = await file.readAsBytes();
    final base64Image = base64Encode(bytes);
    final mimeType = _mimeTypeFor(imagePath);

    final response = await http.post(
      Uri.parse('https://api.openai.com/v1/responses'),
      headers: {
        'Authorization': 'Bearer $_apiKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'model': _model,
        'input': [
          {
            'role': 'user',
            'content': [
              {
                'type': 'input_text',
                'text': '''
Analyze this food photo for a calorie tracking app.
Return only valid JSON with this exact shape:
{
  "confidence": 0.0,
  "label": "short meal label",
  "items": [
    {"name": "Rice", "calories": 250, "protein_g": 4, "carbs_g": 55, "fat_g": 1}
  ],
  "total_calories": 250
}
If the image is unclear or not food, use confidence below 0.55 and an empty items array.
Calories and macros should be reasonable estimates for visible portions.
''',
              },
              {
                'type': 'input_image',
                'image_url': 'data:$mimeType;base64,$base64Image',
              },
            ],
          },
        ],
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FoodRecognitionException(
        'Food scan failed (${response.statusCode}). Please try again.',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final outputText = decoded['output_text'] as String?;
    if (outputText == null || outputText.trim().isEmpty) {
      throw const FoodRecognitionException(
        'Unable to confidently identify food. Please try again with a clearer image.',
      );
    }

    final parsed = jsonDecode(_stripJsonFence(outputText)) as Map<String, dynamic>;
    final confidence = (parsed['confidence'] as num? ?? 0).toDouble();
    final itemRows = (parsed['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(FoodScanItem.fromJson)
        .where((item) => item.name.isNotEmpty && item.calories > 0)
        .toList();

    if (confidence < 0.55 || itemRows.isEmpty) {
      throw const FoodRecognitionException(
        'Unable to confidently identify food. Please try again with a clearer image.',
      );
    }

    final total = (parsed['total_calories'] as num?)?.round() ??
        itemRows.fold<int>(0, (sum, item) => sum + item.calories);

    return FoodScanResult(
      items: itemRows,
      totalCalories: total,
      label: parsed['label'] as String?,
    );
  }

  String _mimeTypeFor(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  String _stripJsonFence(String text) {
    final trimmed = text.trim();
    if (!trimmed.startsWith('```')) return trimmed;
    return trimmed
        .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
        .replaceFirst(RegExp(r'\s*```$'), '')
        .trim();
  }
}
