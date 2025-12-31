import 'dart:convert';
import 'dart:typed_data';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/scan_result.dart';

/// Gemini 2.5 Flash Vision Service for waste classification
class GeminiVisionService {
  late final GenerativeModel _model;

  // API Key from environment (G2: No hardcoded keys)
  static const String _apiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );

  GeminiVisionService() {
    if (_apiKey.isEmpty) {
      throw Exception(
        'GEMINI_API_KEY not provided. Run with: '
        '--dart-define=GEMINI_API_KEY=your_key_here',
      );
    }

    _model = GenerativeModel(
      model: 'gemini-2.5-flash',
      apiKey: _apiKey,
      generationConfig: GenerationConfig(
        temperature: 0.4,
        maxOutputTokens: 1024,
        responseMimeType: 'application/json',
      ),
    );
  }

  /// Analyze waste image and return classification
  Future<ScanResult> analyzeWasteImage(Uint8List imageBytes) async {
    try {
      const prompt = '''
Analyze this campus waste image. Detect UP TO 5 recyclable items.
Categorize each: Plastic, Paper, Metal, Glass, E-Waste, Organic, or Other.

RULES:
1. If NO recyclable waste detected, return: {"error": "NON_WASTE_DETECTED"}
2. Maximum 5 items per scan
3. Points: Plastic=10, Paper=5, Metal=15, Glass=12, E-Waste=25, Organic=3, Other=1

Campus bin system:
- Blue bins: Plastic and metal waste
- Green bins: Paper and general recyclable waste

Return ONLY valid JSON:
{
  "items": [{"item": string, "material": string, "points": int}],
  "total_points": int,
  "item_count": int,
  "fun_fact": string,
  "campus_tip": string
}
''';

      final response = await _model.generateContent([
        Content.multi([TextPart(prompt), DataPart('image/jpeg', imageBytes)]),
      ]);

      final text = response.text;
      if (text == null || text.isEmpty) {
        return ScanResult.error('No response from AI. Please try again.');
      }

      // Parse JSON response
      try {
        final json = jsonDecode(text) as Map<String, dynamic>;
        return ScanResult.fromJson(json);
      } catch (e) {
        // Try to extract JSON from response if wrapped in markdown
        final jsonMatch = RegExp(r'\{[\s\S]*\}').firstMatch(text);
        if (jsonMatch != null) {
          final json = jsonDecode(jsonMatch.group(0)!) as Map<String, dynamic>;
          return ScanResult.fromJson(json);
        }
        return ScanResult.error(
          'Failed to parse AI response. Please try again.',
        );
      }
    } on GenerativeAIException catch (e) {
      return ScanResult.error('AI Error: ${e.message}');
    } catch (e) {
      return ScanResult.error('Unexpected error: $e');
    }
  }

  /// Check if service is configured
  static bool get isConfigured => _apiKey.isNotEmpty;
}
