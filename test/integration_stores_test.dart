// ignore_for_file: avoid_print

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:safemed/models/medication_history.dart';
import 'package:safemed/models/prescription_plan.dart';
import 'package:safemed/models/profile.dart';
import 'package:safemed/services/medication_history_store.dart';
import 'package:safemed/services/plan_store.dart';
import 'package:safemed/services/profile_store.dart';
import 'package:safemed/services/risk_engine.dart';
import 'package:safemed/services/llm_review_service.dart';
import 'package:safemed/config/secrets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';

// ─── Mock HTTP para o LLM ─────────────────────────────────────────────────────

class _MockHttpOverrides extends HttpOverrides {
  final _MockHttpClient client;
  _MockHttpOverrides(this.client);

  @override
  HttpClient createHttpClient(SecurityContext? context) => client;
}

class _MockHttpClient implements HttpClient {
  final List<_MockResponse> _responses;
  int _callCount = 0;

  _MockHttpClient(this._responses);

  int get callCount => _callCount;

  Future<HttpClientRequest> _handleReq() async {
    final response = _callCount < _responses.length
        ? _responses[_callCount]
        : _responses.last;
    _callCount++;
    return _MockHttpRequest(response);
  }

  @override
  Future<HttpClientRequest> postUrl(Uri url) => _handleReq();

  // ── Restantes membros do contrato (não usados nos testes) ─────────────────
  @override
  bool autoUncompress = true;
  @override
  Duration? connectionTimeout;
  @override
  Duration idleTimeout = const Duration(seconds: 15);
  @override
  int? maxConnectionsPerHost;
  @override
  String? userAgent;
  @override
  void addCredentials(Uri url, String realm, HttpClientCredentials credentials) {}
  @override
  void addProxyCredentials(String host, int port, String realm, HttpClientCredentials credentials) {}
  @override
  set authenticate(Future<bool> Function(Uri url, String scheme, String? realm)? f) {}
  @override
  set authenticateProxy(Future<bool> Function(String host, int port, String scheme, String? realm)? f) {}
  @override
  set badCertificateCallback(bool Function(X509Certificate cert, String host, int port)? callback) {}
  @override
  set findProxy(String Function(Uri url)? f) {}
  @override
  void close({bool force = false}) {}
  @override
  Future<HttpClientRequest> delete(String host, int port, String path) => _handleReq();
  @override
  Future<HttpClientRequest> deleteUrl(Uri url) => _handleReq();
  @override
  Future<HttpClientRequest> get(String host, int port, String path) => _handleReq();
  @override
  Future<HttpClientRequest> getUrl(Uri url) => _handleReq();
  @override
  Future<HttpClientRequest> head(String host, int port, String path) => _handleReq();
  @override
  Future<HttpClientRequest> headUrl(Uri url) => _handleReq();
  @override
  Future<HttpClientRequest> open(String method, String host, int port, String path) => _handleReq();
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) => _handleReq();
  @override
  Future<HttpClientRequest> patch(String host, int port, String path) => _handleReq();
  @override
  Future<HttpClientRequest> patchUrl(Uri url) => _handleReq();
  @override
  Future<HttpClientRequest> post(String host, int port, String path) => _handleReq();
  @override
  Future<HttpClientRequest> put(String host, int port, String path) => _handleReq();
  @override
  Future<HttpClientRequest> putUrl(Uri url) => _handleReq();
  @override
  set connectionFactory(Future<ConnectionTask<Socket>> Function(Uri url, String? proxyHost, int? proxyPort)? f) {}
  @override
  set keyLog(Function(String line)? callback) {}
}

class _MockResponse {
  final int statusCode;
  final String body;
  const _MockResponse(this.statusCode, this.body);
}

class _MockHttpRequest implements HttpClientRequest {
  final _MockResponse _response;
  _MockHttpRequest(this._response);

  @override
  Future<HttpClientResponse> close() async => _MockHttpResponse(_response);

  @override
  void add(List<int> data) {}
  @override
  void addError(Object error, [StackTrace? stackTrace]) {}
  @override
  Future<void> addStream(Stream<List<int>> stream) async {}
  @override
  void write(Object? object) {}
  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) {}
  @override
  void writeCharCode(int charCode) {}
  @override
  void writeln([Object? object = '']) {}
  @override
  HttpConnectionInfo? get connectionInfo => null;
  @override
  List<Cookie> get cookies => [];
  @override
  Future<HttpClientResponse> get done => close();
  @override
  bool get bufferOutput => true;
  @override
  set bufferOutput(bool value) {}
  @override
  int get contentLength => -1;
  @override
  set contentLength(int value) {}
  @override
  Encoding get encoding => utf8;
  @override
  set encoding(Encoding value) {}
  @override
  bool get followRedirects => true;
  @override
  set followRedirects(bool value) {}
  @override
  int get maxRedirects => 5;
  @override
  set maxRedirects(int value) {}
  @override
  bool get persistentConnection => true;
  @override
  set persistentConnection(bool value) {}
  @override
  String get method => 'POST';
  @override
  Uri get uri => Uri.parse('https://mock');
  @override
  HttpHeaders get headers => _FakeHeaders();
  @override
  Future<void> flush() async {}
  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}
}

class _MockHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  final _MockResponse _mock;
  final Stream<List<int>> _stream;
  
  _MockHttpResponse(this._mock) : _stream = Stream.value(utf8.encode(_mock.body));

  @override
  int get statusCode => _mock.statusCode;
  @override
  String get reasonPhrase => statusCode == 200 ? 'OK' : 'Error';
  
  @override
  StreamSubscription<List<int>> listen(void Function(List<int> event)? onData,
      {Function? onError, void Function()? onDone, bool? cancelOnError}) {
    return _stream.listen(onData,
        onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  }

  @override
  X509Certificate? get certificate => null;
  @override
  HttpClientResponseCompressionState get compressionState => HttpClientResponseCompressionState.notCompressed;
  @override
  HttpConnectionInfo? get connectionInfo => null;
  @override
  int get contentLength => utf8.encode(_mock.body).length;
  @override
  List<Cookie> get cookies => [];
  @override
  Future<Socket> detachSocket() async => throw Exception('detachSocket called');
  @override
  HttpHeaders get headers {
    final h = _FakeHeaders();
    h.set('content-type', 'application/json');
    return h;
  }
  @override
  bool get isRedirect => false;
  @override
  bool get persistentConnection => true;
  @override
  Future<HttpClientResponse> redirect([String? method, Uri? url, bool? followLoops]) async => this;
  @override
  List<RedirectInfo> get redirects => [];
  @override
  Stream<List<int>> distinct([bool Function(List<int> previous, List<int> next)? equals]) => this;
  @override
  Future<E> drain<E>([E? futureValue]) async => futureValue as E;
  @override
  Future pipe(StreamConsumer<List<int>> streamConsumer) async {}
}

class _FakeHeaders implements HttpHeaders {
  final Map<String, List<String>> _map = {};
  @override
  List<String>? operator [](String name) => _map[name];
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    _map.putIfAbsent(name, () => []).add(value.toString());
  }
  @override
  void clear() => _map.clear();
  @override
  void forEach(void Function(String name, List<String> values) action) => _map.forEach(action);
  @override
  void noFolding(String name) {}
  @override
  void remove(String name, Object value) {}
  @override
  void removeAll(String name) => _map.remove(name);
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _map[name] = [value.toString()];
  }
  @override
  String? value(String name) => _map[name]?.join(',');
  @override
  bool get chunkedTransferEncoding => false;
  @override
  set chunkedTransferEncoding(bool value) {}
  @override
  int get contentLength => -1;
  @override
  set contentLength(int value) {}
  @override
  ContentType? get contentType => null;
  @override
  set contentType(ContentType? value) {}
  @override
  DateTime? get date => null;
  @override
  set date(DateTime? value) {}
  @override
  DateTime? get expires => null;
  @override
  set expires(DateTime? value) {}
  @override
  String? get host => null;
  @override
  set host(String? value) {}
  @override
  DateTime? get ifModifiedSince => null;
  @override
  set ifModifiedSince(DateTime? value) {}
  @override
  bool get persistentConnection => true;
  @override
  set persistentConnection(bool value) {}
  @override
  int? get port => null;
  @override
  set port(int? value) {}
}

// ─── Helpers ─────────────────────────────────────────────────────────────────

Profile _testProfile({
  String id = 'p1',
  String name = 'Test User',
  int age = 40,
  bool renalDisease = false,
  bool hepaticDisease = false,
}) {
  return Profile(
    id: id,
    name: name,
    age: age,
    renalDisease: renalDisease,
    hepaticDisease: hepaticDisease,
    healthIssues: '',
    category: ProfileType.fromAge(age),
  );
}

PrescriptionPlan _testPlan({
  String id = 'plan1',
  String profileId = 'p1',
  List<PlanMedication> meds = const [],
}) {
  return PrescriptionPlan(
    id: id,
    profileId: profileId,
    name: 'Plano Teste',
    startDate: DateTime(2025, 1, 1),
    medications: meds,
  );
}

PlanMedication _planMed(String id, String name, {String? substancia}) =>
    PlanMedication(
      id: id,
      name: name,
      dose: '1 cp',
      times: const ['08:00'],
      notes: '',
      substanciaAtiva: substancia,
    );

// ═════════════════════════════════════════════════════════════════════════════
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (MethodCall methodCall) async {
        if (methodCall.method == 'initialize') return true;
        return null;
      },
    );
  });

  // ── 1. ProfileStore — persistência com SharedPreferences (mock) ────────────

  group('ProfileStore — persistência', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await ProfileStore.instance.clearAll();
    });

    test('guarda um perfil e recupera-o na integra', () async {
      final profile = _testProfile(id: 'p1', name: 'Maria');
      await ProfileStore.instance.add(profile);

      final freshStore = ProfileStore.instance;
      await freshStore.load();

      expect(freshStore.profiles.length, equals(1));
      expect(freshStore.profiles.first.name, equals('Maria'));
      expect(freshStore.profiles.first.id, equals('p1'));
    });

    test('dois perfis independentes — sem contaminacao de dados', () async {
      final p1 = _testProfile(id: 'p1', name: 'Ana');
      final p2 = _testProfile(id: 'p2', name: 'Rui');
      await ProfileStore.instance.add(p1);
      await ProfileStore.instance.add(p2);
      await ProfileStore.instance.load();

      final profiles = ProfileStore.instance.profiles;
      expect(profiles.length, equals(2));
      expect(profiles.any((p) => p.id == 'p1' && p.name == 'Ana'), isTrue);
      expect(profiles.any((p) => p.id == 'p2' && p.name == 'Rui'), isTrue);
    });

    test('removeForProfile elimina perfil mas preserva os restantes', () async {
      await ProfileStore.instance.add(_testProfile(id: 'p1', name: 'Ana'));
      await ProfileStore.instance.add(_testProfile(id: 'p2', name: 'Rui'));
      await ProfileStore.instance.remove('p1');
      await ProfileStore.instance.load();

      final profiles = ProfileStore.instance.profiles;
      expect(profiles.length, equals(1));
      expect(profiles.first.id, equals('p2'));
    });
  });

  // ── 2. PlanStore — isolamento de dados por perfil ─────────────────────────

  group('PlanStore — isolamento por perfil', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await PlanStore.instance.clearAll();
    });

    test('getPlansForProfile devolve apenas planos do perfil correto', () async {
      final plan1 = _testPlan(id: 'plan1', profileId: 'p1');
      final plan2 = _testPlan(id: 'plan2', profileId: 'p2');
      await PlanStore.instance.add(plan1);
      await PlanStore.instance.add(plan2);
      await PlanStore.instance.load();

      final plansForP1 = PlanStore.instance.plans
          .where((p) => p.profileId == 'p1')
          .toList();
      final plansForP2 = PlanStore.instance.plans
          .where((p) => p.profileId == 'p2')
          .toList();

      expect(plansForP1.length, equals(1));
      expect(plansForP1.first.id, equals('plan1'));
      expect(plansForP2.length, equals(1));
      expect(plansForP2.first.id, equals('plan2'));
    });
  });

  // ── 3. MedicationHistoryStore ─────────────────────────────────────────────

  group('MedicationHistoryStore — sincronizacao e persistencia', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await MedicationHistoryStore.instance.clearAll();
    });

    test('syncFromPlans cria entradas de historico com campos preenchidos', () async {
      final plan = _testPlan(
        id: 'plan1',
        profileId: 'p1',
        meds: [_planMed('m1', 'Amoxicilina', substancia: 'amoxicillin')],
      );
      await MedicationHistoryStore.instance.syncFromPlans([plan]);

      final history = MedicationHistoryStore.instance.getForProfile('p1');
      expect(history.length, equals(1));
      final entry = history.first;
      expect(entry.medicationName, equals('Amoxicilina'));
      expect(entry.profileId, equals('p1'));
      expect(entry.planId, equals('plan1'));
    });

    test('getForProfile filtra correctamente por perfil', () async {
      final planA = _testPlan(id: 'planA', profileId: 'p1',
          meds: [_planMed('m1', 'Med A')]);
      final planB = _testPlan(id: 'planB', profileId: 'p2',
          meds: [_planMed('m2', 'Med B')]);
      await MedicationHistoryStore.instance.syncFromPlans([planA, planB]);

      final historyP1 = MedicationHistoryStore.instance.getForProfile('p1');
      final historyP2 = MedicationHistoryStore.instance.getForProfile('p2');

      expect(historyP1.every((h) => h.profileId == 'p1'), isTrue);
      expect(historyP2.every((h) => h.profileId == 'p2'), isTrue);
    });

    test('estado de alarme dispensado persiste entre loads', () async {
      final entry = MedicationHistory(
        id: 'hist-1',
        profileId: 'p1',
        planId: 'plan1',
        planName: 'Plano A',
        medicationName: 'Varfarina',
        dose: '5mg',
        startDate: DateTime(2025, 1, 1),
        endDate: DateTime.now(), // inactivo
        reasonForTaking: 'Anticoagulacao',
        notes: '',
      );
      await MedicationHistoryStore.instance.add(entry);
      await MedicationHistoryStore.instance.load();

      final loaded = MedicationHistoryStore.instance.allHistory
          .firstWhere((h) => h.id == 'hist-1');
      expect(loaded.isActive, isFalse,
          reason: 'Estado inativo deve persistir entre sessoes');
    });
  });

  // ── 4. Motor de Risco + dados reais dos Stores ────────────────────────────

  group('analyzeplan — integracao com Stores', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await ProfileStore.instance.clearAll();
      await PlanStore.instance.clearAll();
    });

    test('alertas gerados correspondem ao estado persistido no Store', () async {
      final profile = _testProfile(id: 'p1', renalDisease: true);
      await ProfileStore.instance.add(profile);

      final plan = _testPlan(
        id: 'plan1',
        profileId: 'p1',
        meds: [_planMed('m1', 'Brufen 400mg', substancia: 'ibuprofen')],
      );
      await PlanStore.instance.add(plan);
      await ProfileStore.instance.load();
      await PlanStore.instance.load();

      final loadedProfile = ProfileStore.instance.profiles.first;
      final loadedPlan = PlanStore.instance.plans.first;

      final alerts = analyzeplan(loadedPlan, loadedProfile);
      expect(
        alerts.any((a) => a.severity == RiskSeverity.critical && a.category == 'Condition'),
        isTrue,
        reason: 'Motor deve detetar NSAID em perfil renal carregado do Store',
      );
    });
  });

  // ── 5. LLM Review Service — Fallbacks ─────────────────────────────────────

  group('LlmReviewService — Fallback Gemini para Groq', () {
    final profile = _testProfile();
    final plan = _testPlan();

    final geminiSuccessJson = jsonEncode({
      "candidates": [
        {
          "content": {
            "parts": [
              {"text": "Markdown válido do Gemini"}
            ],
            "role": "model"
          }
        }
      ]
    });

    final groqSuccessJson = jsonEncode({
      "choices": [
        {
          "message": {
            "content": "Markdown válido do Groq"
          }
        }
      ]
    });

    tearDown(() {
      HttpOverrides.global = null; // Clean up
    });

    test('Cenário 1: Gemini responde 200 OK — devolve sem usar Groq', () async {
      final mockClient = _MockHttpClient([
        _MockResponse(200, geminiSuccessJson),
      ]);
      HttpOverrides.global = _MockHttpOverrides(mockClient);

      final response = await LlmReviewService.reviewPlan(profile, plan);

      expect(response, equals('Markdown válido do Gemini'));
      expect(mockClient.callCount, equals(1));
    });

    test('Cenário 2: Gemini falha 500, fallback para Groq 200 OK — funciona transparente', () async {
      final mockClient = _MockHttpClient([
        _MockResponse(500, 'Internal Server Error'), // 1st call: Gemini fails
        _MockResponse(200, groqSuccessJson),         // 2nd call: Groq succeeds
      ]);
      HttpOverrides.global = _MockHttpOverrides(mockClient);

      final response = await LlmReviewService.reviewPlan(profile, plan);

      expect(response, equals('Markdown válido do Groq'));
      expect(mockClient.callCount, equals(2), reason: 'Deve chamar Gemini e depois Groq');
    });

    test('Cenário 3: Gemini falha e Groq falha — devolve excepção sem quebrar', () async {
      final mockClient = _MockHttpClient([
        _MockResponse(500, 'Internal Server Error'), // Gemini fails
        _MockResponse(500, 'Internal Server Error'), // Groq fails
      ]);
      HttpOverrides.global = _MockHttpOverrides(mockClient);

      await expectLater(
        () => LlmReviewService.reviewPlan(profile, plan),
        throwsA(isA<Exception>()),
      );
      expect(mockClient.callCount, equals(2));
    });
  });
}
