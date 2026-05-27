import 'dart:io';

import 'package:flutter/material.dart';
import 'package:safemed/models/medication_history.dart';
import 'package:safemed/models/profile.dart';
import 'package:safemed/screens/plan_form_screen.dart';
import 'package:safemed/services/alert_store.dart';
import 'package:safemed/services/medication_history_store.dart';
import 'package:safemed/services/plan_store.dart';
import 'package:safemed/services/profile_store.dart';
import 'package:safemed/utils/plan_schedule.dart';

/// Displays medication alerts that are currently due.
///
/// Sound and vibration are handled entirely by the system notification channel
/// and [AlarmActivity] — this tab is intentionally silent.
class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final planStore    = PlanStore.instance;
    final profileStore = ProfileStore.instance;
    final alertStore   = AlertStore.instance;
    final listenable   = Listenable.merge([planStore, profileStore, alertStore]);

    return Scaffold(
      appBar: AppBar(title: const Text('Alerts')),
      body: AnimatedBuilder(
        animation: listenable,
        builder: (context, _) {
          final now = DateTime.now();
          final occurrences = buildDueOccurrences(
            now: now,
            plans: planStore.plans,
            profiles: profileStore.profiles,
            dismissedIds: alertStore.dismissedIds,
          );

          if (occurrences.isEmpty) {
            return const Center(child: Text('No alerts right now.'));
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: occurrences.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final occurrence = occurrences[index];
              final profile    = occurrence.profile;
              final time       = _formatTime(occurrence.scheduledAt);
              final subtitle   =
                  '${profile.name} | ${occurrence.plan.name} | ${occurrence.medication.name}';

              // How late is the dismissal?
              final minutesLate =
                  now.difference(occurrence.scheduledAt).inMinutes;

              return Card(
                child: ListTile(
                  leading: _Avatar(profile: profile),
                  title: Text('Due at $time'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(subtitle),
                      if (minutesLate > 0)
                        Text(
                          '${minutesLate}m late',
                          style: TextStyle(
                            fontSize: 12,
                            color: minutesLate >= 60
                                ? Colors.red.shade700
                                : Colors.orange.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  isThreeLine: minutesLate > 0,
                  trailing: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.green.shade600,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () =>
                        _onDismiss(context, occurrence, now),
                    child: const Text('Taken'),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// Called when the user taps "Taken" on an alert card.
  ///
  /// 1. Records a taken-dose entry in [MedicationHistoryStore].
  /// 2. Dismisses the occurrence in [AlertStore].
  /// 3. If the dismissal is ≥ 60 minutes late, asks whether the user wants
  ///    to update the medication schedule and, if so, navigates to [PlanFormScreen].
  Future<void> _onDismiss(
    BuildContext context,
    PlanOccurrence occurrence,
    DateTime now,
  ) async {
    final minutesLate = now.difference(occurrence.scheduledAt).inMinutes;

    // ── 1. Record the taken dose in history ──────────────────────────────
    final takenEntry = MedicationHistory(
      id: 'taken-${occurrence.id}-${now.millisecondsSinceEpoch}',
      profileId: occurrence.profile.id,
      planId: occurrence.plan.id,
      planName: occurrence.plan.name,
      medicationName: occurrence.medication.name,
      dose: occurrence.medication.dose,
      // startDate = actual moment the dose was taken
      startDate: now,
      // Single-dose event → same day end
      endDate: DateTime(now.year, now.month, now.day, 23, 59, 59),
      reasonForTaking: 'Dose tomada às ${_formatTime(now)} '
          '(agendada para ${_formatTime(occurrence.scheduledAt)})',
      notes: minutesLate > 0 ? 'Tomada com ${minutesLate}m de atraso.' : '',
    );

    await MedicationHistoryStore.instance.add(takenEntry);

    // ── 2. Mark as dismissed ─────────────────────────────────────────────
    await AlertStore.instance.dismiss(occurrence.id);

    // ── 3. Late-dismiss prompt ───────────────────────────────────────────
    if (minutesLate >= 60 && context.mounted) {
      await _showLatePrompt(context, occurrence, minutesLate);
    }
  }

  /// Shows the "you're late — do you want to update the schedule?" dialog.
  Future<void> _showLatePrompt(
    BuildContext context,
    PlanOccurrence occurrence,
    int minutesLate,
  ) async {
    final hoursLate = (minutesLate / 60).toStringAsFixed(1);

    final shouldEdit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.schedule, color: Colors.orange, size: 32),
        title: const Text('Dose tomada tarde'),
        content: Text(
          'Esta dose de ${occurrence.medication.name} foi tomada com '
          '${hoursLate}h de atraso.\n\n'
          'Quer atualizar o horário da próxima toma?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Não'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.edit_calendar),
            label: const Text('Sim, editar'),
          ),
        ],
      ),
    );

    if (shouldEdit == true && context.mounted) {
      // Navigate to the plan edit form, pre-loading the current plan.
      // The user can then tap the edit icon on the specific medication.
      final plan = occurrence.plan;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlanFormScreen(
            plan: plan,
            // Pass the medication id so PlanFormScreen can open its editor
            // immediately (handled via the new focusMedicationId parameter).
            focusMedicationId: occurrence.medication.id,
          ),
        ),
      );
    }
  }

  String _formatTime(DateTime date) {
    final h = date.hour.toString().padLeft(2, '0');
    final m = date.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

class _Avatar extends StatelessWidget {
  final Profile profile;
  const _Avatar({required this.profile});

  @override
  Widget build(BuildContext context) {
    final photoPath = profile.photoPath;
    ImageProvider? imageProvider;
    if (photoPath != null && photoPath.isNotEmpty) {
      final file = File(photoPath);
      if (file.existsSync()) {
        imageProvider = FileImage(file);
      }
    }
    return CircleAvatar(
      backgroundImage: imageProvider,
      child: imageProvider == null ? Text(_initial(profile.name)) : null,
    );
  }

  String _initial(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed[0].toUpperCase();
  }
}
