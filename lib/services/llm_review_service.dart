import 'dart:convert';
import 'dart:io';

import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:safemed/config/secrets.dart';
import 'package:safemed/models/prescription_plan.dart';
import 'package:safemed/models/profile.dart';
import 'package:safemed/services/risk_engine.dart';

/// Thin wrapper that tries **Groq** first (free, fast) then falls back to
/// **Gemini** if Groq is not configured or returns an error.
///
/// To activate Groq, paste your key into [Secrets.groqApiKey].
/// To activate Gemini, paste your key into [Secrets.geminiApiKey].
class LlmReviewService {
  LlmReviewService._();

  // ── Public API ────────────────────────────────────────────────────────────

  /// Reviews [plan] for patient [profile] and returns a Markdown string.
  ///
  /// Strategy:
  ///   1. If [Secrets.geminiApiKey] is non-empty → call Gemini.
  ///   2. On failure, or if key is empty → call Groq ([Secrets.groqApiKey]).
  static Future<String> reviewPlan(
    Profile profile,
    PrescriptionPlan plan,
  ) async {
    final prompt = _buildPrompt(profile, plan);
    final systemPrompt =
        'És um farmacêutico clínico experiente e especialista em segurança de '
        'medicação. A tua única função é rever planos de prescrição e '
        'identificar riscos clínicos (interações, contraindicações, doses '
        'inadequadas, alergias, ajustes por condição/idade/gravidez). '
        'Responde EXCLUSIVAMENTE em Português de Portugal. '
        'Usa formatação Markdown (títulos, listas, negrito). '
        'Nunca recomendas tratamentos novos — apenas analisas o que é '
        'apresentado e sinalizas problemas.';

    // ── 1. Try Gemini ──────────────────────────────────────────────────────
    if (Secrets.geminiApiKey.isNotEmpty) {
      try {
        return await _callGemini(systemPrompt, prompt);
      } catch (geminiError) {
        // Log and fall through to Groq if available
        // ignore: avoid_print
        print('[LlmReviewService] Gemini failed: $geminiError — trying Groq…');
        
        // If Groq is not configured, we should show the user why Gemini failed
        // instead of saying no key is configured.
        if (Secrets.groqApiKey.isEmpty) {
          throw Exception(geminiError.toString().replaceFirst('Exception: ', ''));
        }
      }
    }

    // ── 2. Groq fallback ───────────────────────────────────────────────
    if (Secrets.groqApiKey.isNotEmpty) {
      try {
        return await _callGroq(systemPrompt, prompt);
      } catch (groqError) {
        throw Exception(groqError.toString().replaceFirst('Exception: ', ''));
      }
    }

    throw Exception(
      'Nenhuma chave de API configurada. '
      'Adiciona a tua chave Groq ou Gemini em lib/config/secrets.dart.',
    );
  }

  // ── Groq (OpenAI-compatible REST) ─────────────────────────────────────────

  static Future<String> _callGroq(String system, String user) async {
    final uri = Uri.parse('https://api.groq.com/openai/v1/chat/completions');

    final body = jsonEncode({
      'model': 'llama-3.3-70b-versatile',
      'messages': [
        {'role': 'system', 'content': system},
        {'role': 'user', 'content': user},
      ],
      'temperature': 0.3,
      'max_tokens': 2048,
    });

    final client = HttpClient();
    try {
      final request = await client.postUrl(uri);
      request.headers
        ..set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8')
        ..set(HttpHeaders.authorizationHeader, 'Bearer ${Secrets.groqApiKey}');
      request.add(utf8.encode(body));

      final response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();

      if (response.statusCode != 200) {
        throw Exception(
            'Groq HTTP ${response.statusCode}: $responseBody');
      }

      final json = jsonDecode(responseBody) as Map<String, dynamic>;
      final choices = json['choices'] as List<dynamic>?;
      String? text;
      if (choices != null && choices.isNotEmpty) {
        final msg = (choices.first as Map<String, dynamic>)['message'];
        text = (msg as Map<String, dynamic>?)?['content'] as String?;
      }

      if (text == null || text.trim().isEmpty) {
        throw Exception('Groq devolveu resposta vazia.');
      }
      return text;
    } finally {
      client.close();
    }
  }

  // ── Gemini (google_generative_ai SDK) ────────────────────────────────────

  static Future<String> _callGemini(String system, String user) async {
    final model = GenerativeModel(
      model: 'gemini-2.0-flash',
      apiKey: Secrets.geminiApiKey,
      systemInstruction: Content.system(system),
      safetySettings: [
        SafetySetting(HarmCategory.dangerousContent, HarmBlockThreshold.none),
        SafetySetting(HarmCategory.harassment, HarmBlockThreshold.none),
        SafetySetting(HarmCategory.hateSpeech, HarmBlockThreshold.none),
        SafetySetting(HarmCategory.sexuallyExplicit, HarmBlockThreshold.none),
      ],
    );

    try {
      final response =
          await model.generateContent([Content.text(user)]);
      final text = response.text;
      if (text == null || text.trim().isEmpty) {
        return 'O modelo não devolveu resposta. Tente novamente.';
      }
      return text;
    } catch (e) {
      throw Exception('Erro ao comunicar com o Gemini: $e');
    }
  }

  // ── Prompt builder ────────────────────────────────────────────────────────

  static String _buildPrompt(Profile profile, PrescriptionPlan plan) {
    final buffer = StringBuffer();

    // ── Patient profile ──────────────────────────────────────────────────
    buffer.writeln('## Perfil do Utente');
    buffer.writeln('- **Nome:** ${profile.name}');
    buffer.writeln('- **Idade:** ${profile.age} anos');

    final sexStr =
        profile.sex == BiologicalSex.male ? 'Masculino' : 'Feminino';
    buffer.writeln('- **Sexo Biológico:** $sexStr');

    if (profile.sex == BiologicalSex.female) {
      buffer.writeln(
          '- **Grávida:** ${profile.isPregnant ? "Sim" : "Não"}');
    }

    buffer.writeln('- **Categoria:** ${profile.category.displayName}');

    if (profile.allergies.isNotEmpty) {
      buffer.writeln(
          '- **Alergias conhecidas:** ${profile.allergies.join(", ")}');
    } else {
      buffer.writeln('- **Alergias conhecidas:** Nenhuma');
    }

    if (profile.medicalRestrictions.isNotEmpty) {
      buffer.writeln(
          '- **Restrições médicas:** ${profile.medicalRestrictions.join(", ")}');
    }

    final conditions = <String>[];
    if (profile.renalDisease) conditions.add('Doença Renal');
    if (profile.hepaticDisease) conditions.add('Doença Hepática');
    if (profile.diabetes) conditions.add('Diabetes');
    if (profile.hypertension) conditions.add('Hipertensão');
    if (profile.asma) conditions.add('Asma');
    if (profile.dopc) conditions.add('DPOC');
    if (profile.healthIssues.trim().isNotEmpty) {
      conditions.add(profile.healthIssues.trim());
    }

    if (conditions.isNotEmpty) {
      buffer.writeln('- **Condições/Doenças:** ${conditions.join(", ")}');
    } else {
      buffer.writeln('- **Condições/Doenças:** Nenhuma reportada');
    }

    // ── Medication plan ──────────────────────────────────────────────────
    buffer.writeln('\n## Plano de Medicação: ${plan.name}');
    buffer.writeln('- **Início:** ${_formatDate(plan.startDate)}');
    if (plan.endDate != null) {
      buffer.writeln('- **Fim:** ${_formatDate(plan.endDate!)}');
    }

    if (plan.medications.isEmpty) {
      buffer.writeln('*Nenhum medicamento adicionado ainda.*');
    } else {
      for (final med in plan.medications) {
        buffer.writeln('\n### ${med.name}');
        if (med.dose.trim().isNotEmpty) {
          buffer.writeln('- **Dose:** ${med.dose}');
        }
        if (med.intervalHours != null && med.firstDoseAt != null) {
          buffer.writeln(
            '- **Agendamento:** A cada ${med.intervalHours} horas '
            'a partir de ${_formatDate(med.firstDoseAt!)}',
          );
        } else if (med.times.isNotEmpty) {
          buffer.writeln('- **Horários fixos:** ${med.times.join(", ")}');
        }
        if (med.notes.trim().isNotEmpty) {
          buffer.writeln('- **Notas:** ${med.notes.trim()}');
        }
      }
    }

    // ── Local risk-engine alerts ─────────────────────────────────────────
    final alerts = analyzeplan(plan, profile);
    if (alerts.isNotEmpty) {
      buffer.writeln(
          '\n## Alertas já detectados pelo sistema de segurança local');
      buffer.writeln(
          '*(Confirma, aprofunda ou corrige cada um na tua análise.)*');
      for (final alert in alerts) {
        buffer.writeln(
            '\n- **[${alert.severity.label}] ${alert.title}** — ${alert.detail}');
      }
    }

    // ── Final instruction ────────────────────────────────────────────────
    buffer.writeln('\n---');
    buffer.writeln(
      '\nFaz uma análise clínica completa do plano acima. '
      'Estrutura a resposta com:\n'
      '1. **Avaliação global** (o plano é adequado ao perfil?)\n'
      '2. **Problemas identificados** (por medicamento, se aplicável)\n'
      '3. **Recomendações** (o que deve ser revisto pelo médico/farmacêutico)\n'
      '4. **Conclusão**',
    );

    return buffer.toString();
  }

  static String _formatDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final mi = dt.minute.toString().padLeft(2, '0');
    return '$y-$mo-$d $h:$mi';
  }
}

