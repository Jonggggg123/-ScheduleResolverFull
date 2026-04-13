import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/tasks_model.dart';
import '../models/schedule_analysis.dart';

class AiScheduleService extends ChangeNotifier {
  ScheduleAnalysis? _currentAnalysis;
  bool _isLoading = false;
  String? _errorMessage;

  // WARNING: In a real app, move this to a .env file or secure storage
  final String _apiKey = "AIzaSyD2kT-rjpp_fovSYyfkKJVWGmWPCfdxTRI";

  ScheduleAnalysis? get currentAnalysis => _currentAnalysis;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  // Add a method to clear analysis (useful when tasks change)
  void clearAnalysis() {
    _currentAnalysis = null;
    notifyListeners();
  }

  Future<void> analyzeSchedule(List<TaskModel> tasks) async {
    if (_apiKey.isEmpty) {
      _errorMessage = "API Key is missing";
      notifyListeners();
      return;
    }

    if (tasks.isEmpty) return;

    _isLoading = true;
    _errorMessage = null;
    _currentAnalysis = null; // Reset previous result while loading
    notifyListeners();

    try {
      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: _apiKey,
      );

      // Convert tasks to JSON for the AI to understand
      final tasksJson = jsonEncode(tasks.map((t) => t.toJson()).toList());

      final prompt = '''
      You are an expert student scheduling assistant. 
      The user has provided the following tasks for their day in JSON format:
      $tasksJson

      Please analyze these tasks and provide exactly 4 sections using "### " as headers:
      
      ### Detected Conflicts
      Identify overlapping times or high-stress periods.
      
      ### Ranked Tasks
      Prioritize tasks based on urgency and importance.
      
      ### Recommended Schedule
      Suggest a specific timeline (HH:mm) that resolves conflicts.
      
      ### Explanation
      Briefly explain why you made these adjustments.
      ''';

      final content = [Content.text(prompt)];
      final response = await model.generateContent(content);

      if (response.text != null && response.text!.isNotEmpty) {
        _currentAnalysis = _parseResponse(response.text!);
      } else {
        _errorMessage = "AI returned an empty response.";
      }
    } catch (e) {
      _errorMessage = 'Connection Error: Check your internet or API key.';
      debugPrint('AI Error: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  ScheduleAnalysis _parseResponse(String fullText) {
    String conflicts = "No conflicts found.",
        rankedTasks = "No tasks to rank.",
        recommendedSchedule = "No schedule generated.",
        explanation = "No explanation provided.";

    // Split by the header marker
    final sections = fullText.split('###');

    for (var section in sections) {
      final trimmedSection = section.trim();
      if (trimmedSection.startsWith('Detected Conflicts')) {
        conflicts = trimmedSection.replaceFirst('Detected Conflicts', '').trim();
      } else if (trimmedSection.startsWith('Ranked Tasks')) {
        rankedTasks = trimmedSection.replaceFirst('Ranked Tasks', '').trim();
      } else if (trimmedSection.startsWith('Recommended Schedule')) {
        recommendedSchedule = trimmedSection.replaceFirst('Recommended Schedule', '').trim();
      } else if (trimmedSection.startsWith('Explanation')) {
        explanation = trimmedSection.replaceFirst('Explanation', '').trim();
      }
    }

    return ScheduleAnalysis(
      conflicts: conflicts,
      rankedTasks: rankedTasks,
      recommendedSchedule: recommendedSchedule,
      explanation: explanation,
    );
  }
}