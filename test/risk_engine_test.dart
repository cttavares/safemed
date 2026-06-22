// ignore_for_file: avoid_print

import 'package:flutter_test/flutter_test.dart';
import 'package:safemed/models/prescription_plan.dart';
import 'package:safemed/models/profile.dart';
import 'package:safemed/services/risk_engine.dart';

// ─── Helpers ─────────────────────────────────────────────────────────────────

Profile _makeProfile({
  int age = 35,
  BiologicalSex sex = BiologicalSex.male,
  bool isPregnant = false,
  bool renalDisease = false,
  bool hepaticDisease = false,
  bool diabetes = false,
  bool hypertension = false,
  List<String> allergies = const [],
}) {
  return Profile(
    id: 'test-profile',
    name: 'Test',
    age: age,
    sex: sex,
    isPregnant: isPregnant,
    renalDisease: renalDisease,
    hepaticDisease: hepaticDisease,
    diabetes: diabetes,
    hypertension: hypertension,
    healthIssues: '',
    allergies: allergies,
    category: ProfileType.fromAge(age),
  );
}

PrescriptionPlan _makePlan(List<PlanMedication> meds) {
  return PrescriptionPlan(
    id: 'test-plan',
    profileId: 'test-profile',
    name: 'Test Plan',
    startDate: DateTime.now(),
    medications: meds,
  );
}

PlanMedication _med(String name, {String? substancia}) {
  return PlanMedication(
    id: 'med-$name',
    name: name,
    dose: '1 cp',
    times: const ['08:00'],
    notes: '',
    substanciaAtiva: substancia,
  );
}

// ─── 1. Testes unitários — Motor de Risco (analyzeplan) ──────────────────────

void main() {
  group('analyzeplan — plano vazio e plano seguro', () {
    test('plano sem medicamentos devolve lista vazia', () {
      final profile = _makeProfile();
      final plan = _makePlan([]);
      final alerts = analyzeplan(plan, profile);
      expect(alerts, isEmpty);
    });

    test('plano clinicamente seguro nao gera alertas', () {
      final profile = _makeProfile();
      // Vitamina D é inofensiva para um adulto saudável sem condições
      final plan = _makePlan([_med('Vitamina D', substancia: 'colecalciferol')]);
      final alerts = analyzeplan(plan, profile);
      // Pode ter alertas informativos mas não críticos ou altos
      final serious = alerts.where(
        (a) => a.severity == RiskSeverity.critical || a.severity == RiskSeverity.high,
      );
      expect(serious, isEmpty);
    });
  });

  // ─── 2. Condições clínicas ────────────────────────────────────────────────

  group('analyzeplan — contraindicações por patologia', () {
    test('NSAID contraindicado em doenca renal — ibuprofen', () {
      final profile = _makeProfile(renalDisease: true);
      final plan = _makePlan([_med('Brufen 400mg', substancia: 'ibuprofen')]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any(
          (a) =>
              a.severity == RiskSeverity.critical &&
              a.category == 'Condition' &&
              a.title.toLowerCase().contains('renal'),
        ),
        isTrue,
        reason: 'Deve gerar alerta critico de NSAID em doenca renal',
      );
    });

    test('paracetamol com doenca hepatica gera alerta alto', () {
      final profile = _makeProfile(hepaticDisease: true);
      final plan = _makePlan([_med('Ben-u-ron', substancia: 'paracetamol')]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any(
          (a) =>
              a.severity == RiskSeverity.high &&
              a.category == 'Condition' &&
              a.title.toLowerCase().contains('hepat'),
        ),
        isTrue,
        reason: 'Deve gerar alerta alto de paracetamol em doenca hepatica',
      );
    });

    test('corticosteroide em diabetico gera alerta de hiperglicemia', () {
      final profile = _makeProfile(diabetes: true);
      final plan = _makePlan([_med('Prednisona', substancia: 'prednisolone')]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any(
          (a) => a.category == 'Condition' && a.severity == RiskSeverity.high,
        ),
        isTrue,
        reason: 'Corticosteroide em diabetico deve gerar alerta alto',
      );
    });

    test('NSAID em hipertenso gera aviso de pressao arterial', () {
      final profile = _makeProfile(hypertension: true);
      final plan = _makePlan([_med('Voltaren', substancia: 'diclofenac')]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any(
          (a) => a.category == 'Condition' && a.title.toLowerCase().contains('blood pressure'),
        ),
        isTrue,
      );
    });
  });

  // ─── 3. Gravidez ──────────────────────────────────────────────────────────

  group('analyzeplan — contraindicacoes na gravidez', () {
    test('varfarina em gravidez gera alerta critico', () {
      final profile = _makeProfile(
        sex: BiologicalSex.female,
        isPregnant: true,
      );
      final plan = _makePlan([_med('Varfarina', substancia: 'warfarin')]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any(
          (a) =>
              a.severity == RiskSeverity.critical &&
              a.category == 'Pregnancy',
        ),
        isTrue,
        reason: 'Varfarina em gravidez e absolutamente contraindicada',
      );
    });

    test('isotretinoina em gravidez gera alerta critico', () {
      final profile = _makeProfile(
        sex: BiologicalSex.female,
        isPregnant: true,
      );
      final plan = _makePlan([_med('Roaccutan', substancia: 'isotretinoin')]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any(
          (a) =>
              a.severity == RiskSeverity.critical &&
              a.category == 'Pregnancy',
        ),
        isTrue,
      );
    });

    test('gravidez em perfil masculino nao gera alertas de gravidez', () {
      // isPregnant=true num perfil masculino deve ser ignorado pelo motor
      final profile = _makeProfile(
        sex: BiologicalSex.male,
        isPregnant: true,
      );
      final plan = _makePlan([_med('Varfarina', substancia: 'warfarin')]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any((a) => a.category == 'Pregnancy'),
        isFalse,
        reason: 'Perfil masculino nao deve receber alertas de gravidez',
      );
    });
  });

  // ─── 4. Idade ─────────────────────────────────────────────────────────────

  group('analyzeplan — restricoes por idade', () {
    test('acido acetilsalicilico em crianca gera alerta critico', () {
      final profile = _makeProfile(age: 10);
      final plan = _makePlan([
        _med('Aspirina Infantil', substancia: 'aspirin'),
      ]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any(
          (a) =>
              a.severity == RiskSeverity.critical &&
              a.category == 'Age' &&
              a.title.toLowerCase().contains('aspirin'),
        ),
        isTrue,
        reason: 'Aspirina em criancas (sindrome de Reye) deve gerar critico',
      );
    });

    test('benzodiazepina em idoso gera alerta alto (criterios de Beers)', () {
      final profile = _makeProfile(age: 72);
      final plan = _makePlan([_med('Valium', substancia: 'diazepam')]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any(
          (a) => a.severity == RiskSeverity.high && a.category == 'Age',
        ),
        isTrue,
        reason: 'Benzodiazepina em idoso deve gerar alerta alto (Beers)',
      );
    });

    test('benzodiazepina em adulto jovem nao gera alerta de idade', () {
      final profile = _makeProfile(age: 30);
      final plan = _makePlan([_med('Valium', substancia: 'diazepam')]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any((a) => a.category == 'Age'),
        isFalse,
        reason: 'Adulto saudavel nao deve ter alertas por idade',
      );
    });
  });

  // ─── 5. Alergias ──────────────────────────────────────────────────────────

  group('analyzeplan — conflitos com alergias', () {
    test('amoxicilina em perfil alérgico a penicilina gera critico', () {
      final profile = _makeProfile(allergies: ['Penicilina']);
      final plan = _makePlan([_med('Amoxicilina 500mg', substancia: 'amoxicillin')]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any(
          (a) =>
              a.category == 'Allergy' &&
              (a.severity == RiskSeverity.critical ||
                  a.severity == RiskSeverity.high),
        ),
        isTrue,
        reason: 'Amoxicilina com alergia a penicilina deve gerar alerta',
      );
    });

    test('medicamento sem relacao com a alergia nao gera falso positivo', () {
      final profile = _makeProfile(allergies: ['Penicilina']);
      // Paracetamol não tem qualquer relação com penicilinas
      final plan = _makePlan([_med('Ben-u-ron', substancia: 'paracetamol')]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any((a) => a.category == 'Allergy'),
        isFalse,
        reason: 'Paracetamol nao deve disparar alerta de alergia a penicilina',
      );
    });
  });

  // ─── 6. Interações DDI ────────────────────────────────────────────────────

  group('analyzeplan — interacoes medicamento-medicamento (DDI)', () {
    test('anticoagulante + NSAID gera alerta critico de hemorragia', () {
      final profile = _makeProfile();
      final plan = _makePlan([
        _med('Varfarina', substancia: 'warfarin'),
        _med('Brufen 400mg', substancia: 'ibuprofen'),
      ]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any(
          (a) =>
              a.severity == RiskSeverity.critical &&
              a.category == 'Interaction',
        ),
        isTrue,
        reason: 'Warfarin + NSAID deve gerar alerta critico de hemorragia',
      );
    });

    test('SSRI + tramadol gera alerta de sindrome serotonergica', () {
      final profile = _makeProfile();
      final plan = _makePlan([
        _med('Prozac', substancia: 'fluoxetine'),
        _med('Tramal', substancia: 'tramadol'),
      ]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any(
          (a) =>
              a.severity == RiskSeverity.critical &&
              a.category == 'Interaction' &&
              a.title.toLowerCase().contains('serotonin'),
        ),
        isTrue,
        reason: 'SSRI + tramadol deve gerar alerta critico de serotonina',
      );
    });

    test('inibidor PDE5 + nitrato gera hipotensao critica', () {
      final profile = _makeProfile();
      final plan = _makePlan([
        _med('Viagra', substancia: 'sildenafil'),
        _med('Nitroglicerina', substancia: 'nitroglycerin'),
      ]);
      final alerts = analyzeplan(plan, profile);
      expect(
        alerts.any(
          (a) =>
              a.severity == RiskSeverity.critical &&
              a.category == 'Interaction',
        ),
        isTrue,
        reason: 'PDE5 + nitrato causa hipotensao grave — deve ser critico',
      );
    });

    test('par de farmacos sem interacao conhecida nao gera falso positivo DDI', () {
      final profile = _makeProfile();
      // Vitamina C + Omeprazol — sem interação conhecida nas regras
      final plan = _makePlan([
        _med('Vitamina C', substancia: 'ascorbic acid'),
        _med('Losec', substancia: 'omeprazole'),
      ]);
      final alerts = analyzeplan(plan, profile);
      // Pode existir um alerta moderado de clopidogrel+PPI mas não para este par
      final ddiCritical = alerts.where(
        (a) =>
            a.category == 'Interaction' &&
            a.severity == RiskSeverity.critical,
      );
      expect(ddiCritical, isEmpty,
          reason: 'Vitamina C + Omeprazol nao tem interacao critica conhecida');
    });

    test('alertas sao devolvidos por ordem de severidade (critico primeiro)', () {
      final profile = _makeProfile(renalDisease: true);
      final plan = _makePlan([
        _med('Varfarina', substancia: 'warfarin'),
        _med('Brufen', substancia: 'ibuprofen'), // NSAID: critico renal + DDI
      ]);
      final alerts = analyzeplan(plan, profile);
      expect(alerts, isNotEmpty);
      // Verificar que nenhum alerta com severidade maior aparece depois de um menor
      for (int i = 1; i < alerts.length; i++) {
        expect(
          alerts[i].severity.index,
          greaterThanOrEqualTo(alerts[i - 1].severity.index),
          reason: 'Alertas devem estar ordenados do mais critico para o menos',
        );
      }
    });

    test('alertas duplicados sao removidos', () {
      final profile = _makeProfile(renalDisease: true);
      // Dois NSAIDs diferentes — ambos disparam a regra renal, mas o mesmo titulo
      // nao deve aparecer duplicado se ambos gerarem o mesmo tipo de alerta
      final plan = _makePlan([
        _med('Brufen', substancia: 'ibuprofen'),
        _med('Naprosyn', substancia: 'naproxen'),
      ]);
      final alerts = analyzeplan(plan, profile);
      final titles = alerts.map((a) => a.title).toList();
      final uniqueTitles = titles.toSet().toList();
      // Pode haver titulos repetidos para medicamentos diferentes, mas sem duplicados exactos
      expect(alerts.length, equals(uniqueTitles.length),
          reason: 'Nao deve haver alertas com o mesmo titulo duplicados');
    });
  });
}
