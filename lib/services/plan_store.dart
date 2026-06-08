import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:safemed/data/medications_database.dart';
import 'package:safemed/services/medication_alarm_scheduler.dart';
import 'package:safemed/models/prescription_plan.dart';
import 'package:safemed/services/medication_history_store.dart';
import 'package:safemed/services/profile_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PlanStore extends ChangeNotifier {
  PlanStore._();

  static final PlanStore instance = PlanStore._();

  static const _storageKey = 'plans';

  final List<PrescriptionPlan> _plans = [];

  List<PrescriptionPlan> get plans => List.unmodifiable(_plans);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      _plans.clear();
      notifyListeners();
      return;
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      _plans
        ..clear()
        ..addAll(
          decoded.whereType<Map<String, dynamic>>().map(
            PrescriptionPlan.fromJson,
          ),
        );

      // ── Migration: back-fill substanciaAtiva for plans saved before the fix.
      // Matches each medication's commercial name against the bundled database
      // and fills the active substance if it is missing.
      final needsMigration = _plans.any(
        (plan) => plan.medications.any((m) => m.substanciaAtiva == null),
      );
      if (needsMigration) {
        // Build a lookup map: nomeComercial (lower-case) → substanciaAtiva
        final dbLookup = <String, String>{
          for (final med in medicamentosBaseDados)
            med.nomeComercial.toLowerCase().trim(): med.substanciaAtiva,
        };
        final migrated = _plans.map((plan) {
          final updatedMeds = plan.medications.map((m) {
            if (m.substanciaAtiva != null) return m;
            final substance = dbLookup[m.name.toLowerCase().trim()];
            return substance != null
                ? m.copyWith(substanciaAtiva: substance)
                : m;
          }).toList();
          return plan.copyWith(medications: updatedMeds);
        }).toList();
        _plans
          ..clear()
          ..addAll(migrated);
        // Persist the migrated data so this only runs once.
        await _persist();
      }

      notifyListeners();
    } catch (_) {
      _plans.clear();
      await prefs.remove(_storageKey);
      notifyListeners();
    }
  }

  Future<void> add(PrescriptionPlan plan) async {
    _plans.add(plan);
    await _persist();
    await MedicationHistoryStore.instance.syncFromPlans(_plans);
    await MedicationAlarmScheduler.instance.syncWithPlans(
      plans: _plans,
      profiles: ProfileStore.instance.profiles,
    );
    notifyListeners();
  }

  Future<void> update(PrescriptionPlan plan) async {
    final index = _plans.indexWhere((p) => p.id == plan.id);
    if (index == -1) {
      return;
    }
    _plans[index] = plan;
    await _persist();
    await MedicationHistoryStore.instance.syncFromPlans(_plans);
    await MedicationAlarmScheduler.instance.syncWithPlans(
      plans: _plans,
      profiles: ProfileStore.instance.profiles,
    );
    notifyListeners();
  }

  Future<void> remove(String id) async {
    _plans.removeWhere((p) => p.id == id);
    await _persist();
    await MedicationHistoryStore.instance.syncFromPlans(_plans);
    await MedicationAlarmScheduler.instance.syncWithPlans(
      plans: _plans,
      profiles: ProfileStore.instance.profiles,
    );
    notifyListeners();
  }

  Future<void> clearAll() async {
    _plans.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
    await MedicationHistoryStore.instance.syncFromPlans(_plans);
    await MedicationAlarmScheduler.instance.syncWithPlans(
      plans: _plans,
      profiles: ProfileStore.instance.profiles,
    );
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final payload = _plans.map((p) => p.toJson()).toList();
    await prefs.setString(_storageKey, jsonEncode(payload));
  }

  Future<void> seedDemoData(List<String> profileIds) async {
    if (_plans.isNotEmpty || profileIds.isEmpty) {
      return;
    }
    final now = DateTime.now();
    final firstProfile = profileIds.first;
    final secondProfile = profileIds.length > 1 ? profileIds[1] : firstProfile;
    final demo = [
      PrescriptionPlan(
        id: 'plan-${now.millisecondsSinceEpoch}-1',
        profileId: firstProfile,
        name: 'Morning + Evening routine',
        startDate: now.subtract(const Duration(days: 2)),
        endDate: null,
        isActive: true,
        medications: [
          PlanMedication(
            id: 'med-${now.millisecondsSinceEpoch}-1',
            name: 'Metformin',
            dose: '500 mg',
            times: const ['08:00', '20:00'],
            notes: 'With food',
          ),
          PlanMedication(
            id: 'med-${now.millisecondsSinceEpoch}-2',
            name: 'Vitamin D',
            dose: '1000 IU',
            times: const ['09:00'],
            notes: '',
          ),
        ],
      ),
      PrescriptionPlan(
        id: 'plan-${now.millisecondsSinceEpoch}-2',
        profileId: secondProfile,
        name: 'Post-op antibiotics',
        startDate: now.subtract(const Duration(days: 10)),
        endDate: now.subtract(const Duration(days: 1)),
        isActive: true,
        medications: [
          PlanMedication(
            id: 'med-${now.millisecondsSinceEpoch}-3',
            name: 'Amoxicillin',
            dose: '500 mg',
            times: const ['07:00', '15:00', '23:00'],
            notes: 'Complete full course',
          ),
        ],
      ),
    ];
    _plans.addAll(demo);
    await _persist();
    await MedicationHistoryStore.instance.syncFromPlans(_plans);
    await MedicationAlarmScheduler.instance.syncWithPlans(
      plans: _plans,
      profiles: ProfileStore.instance.profiles,
    );
    notifyListeners();
  }
}
