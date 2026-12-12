import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../data/trail_repository.dart';
import '../models/trail.dart';

// Каталогтың іздеуін және экранға қажет күйін басқарады.
// ChangeNotifier арқылы өзгерістерді тыңдап тұрған Provider виджеттеріне жеткізеді.
class TrailsModel extends ChangeNotifier {
  // Repository және debounce уақыты constructor-дан беріледі, сондықтан модельді fake/live ортада қайта қолдануға болады.
  TrailsModel(
    this.repository, {
    this.searchDebounce = const Duration(milliseconds: 700),
  });
  // Интерфейс экранды нақты дерек көзінен ажыратып, тестте басқарылатын репозиторий қоюға мүмкіндік береді.
  final TrailRepository repository;
  // TrailsScreen бұл уақытты дебаунс кідірісін түсіндіру үшін UI-дан бөлек ұстайды.
  final Duration searchDebounce;
  // trails — ағымдағы сүзілген нәтиже, catalogue — бұрын жиналған карточкалар тізімі.
  List<Trail> trails = [];
  List<Trail> catalogue = [];
  List<Trail> curatedTrails = [];
  bool loaded = false;
  bool loading = false;
  String? error;
  String query = '';
  Trail? selectedTrail;
  // Әр жаңа әрекет ticket өсіреді; тек соңғы нөмірі бар жауап күйді өзгерте алады.
  int _request = 0;
  // Таймер жаңа таңба келгенде тоқтайды, ал сұраулардың кезегі Overpass-ті қатар жүктемейді.
  Timer? _debounce;
  Future<void>? _activeRequest;
  bool _disposed = false;

  // Экран жабылғанда таймерді тоқтатып, бұдан кейін тыңдаушыларға хабарлама жібермейді.
  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    super.dispose();
  }

  void _notify() {
    // dispose-тен кейін ChangeNotifier шақыруы қате болғандықтан барлық хабарлама осы қақпадан өтеді.
    if (!_disposed) notifyListeners();
  }

  // Алғашқы каталогты немесе қайта сұралған нәтижені жүктеп, әр сұрауға жеке нөмір береді.
  Future<void> load({String? search}) async {
    // Қолдан жасалған refresh бұрынғы күтіп тұрған debounce-ті жарамсыз етеді.
    _debounce?.cancel();
    if (search != null) query = search;
    final ticket = ++_request;
    await _fetch(query, ticket);
  }

  // 700 мс debounce бір-біріне жақын пернелерді біріктіріп, артық API сұрауларын азайтады.
  void search(String value) {
    // Әр жаңа енгізу ескі таймерді тоқтатады және күтіп тұрған жауапты ticket арқылы ескіртеді.
    _debounce?.cancel();
    query = value;
    error = null;
    final ticket = ++_request;
    final normalized = value.trim();
    // Бос сұрау бастапқы каталогқа қайта оралады; модель ішіндегі нәтиже дереу жүктеледі.
    if (normalized.isEmpty) {
      unawaited(_fetch('', ticket));
      return;
    }
    if (normalized.length < 2) {
      // Бір таңба серверге жіберілмейді, өйткені нәтиже тым кең әрі сұрау артық болады.
      trails = [];
      loading = false;
      _notify();
      return;
    }
    // Debounce біткенше алдыңғы жолдарды қалдырып, жүктеу индикаторын көрсете алады.
    loading = true;
    _notify();
    _debounce = Timer(searchDebounce, () {
      unawaited(_fetch(normalized, ticket));
    });
  }

  // Сұрауларды кезекпен орындайды; ескі ticket жаңа іздеу нәтижесін басып кетпеуі үшін тексеріледі.
  Future<void> _fetch(String requestedQuery, int ticket) async {
    if (ticket == _request && !_disposed) {
      loading = true;
      error = null;
      _notify();
    }
    final activeRequest = _activeRequest;
    // Алдыңғы репозиторий шақыруы аяқталғанша жаңа желі сұрауын кезекте ұстайды.
    if (activeRequest != null) await activeRequest;
    // Кезекте тұрған уақытта жаңа іздеу келген немесе экран жабылған болуы мүмкін.
    if (ticket != _request || _disposed) return;
    final turn = Completer<void>();
    final turnFuture = turn.future;
    _activeRequest = turnFuture;
    try {
      final result = await repository.getTrails(query: requestedQuery);
      // Жауап қайтқанша query өзгерген болса, ескі нәтиже UI-ға жазылмайды.
      if (ticket != _request || _disposed) return;
      trails = result;
      loaded = true;
      if (requestedQuery.trim().isEmpty) {
        // Бос каталогтан келген curated орындарды кейін remote search қатесі болса резервте ұстайды.
        curatedTrails = result
            .where((trail) => trail.id.startsWith('almaty-'))
            .toList(growable: false);
      }
      final knownById = {for (final trail in catalogue) trail.id: trail};
      // Бір ID бар болса жаңа жауап оны жаңартады, ал іздеулер арасында қалған карточкалар сақталады.
      for (final trail in result) {
        knownById[trail.id] = trail;
      }
      catalogue = knownById.values.toList(growable: false);
    } catch (e) {
      // Тек әлі өзекті сұрау қатесі көрсетіледі; кейінгі іздеудің қатесі ескісін алмастырмайды.
      if (ticket != _request || _disposed) return;
      error = _searchError(e);
      if (curatedTrails.isNotEmpty) {
        // Сервер қолжетімсіз кезде аты/балама атауы сәйкес дайын орындарды пайдаланушыға қалдырады.
        final needle = requestedQuery.trim().toLowerCase();
        final matches = curatedTrails
            .where((trail) {
              final names = <String>{
                trail.name,
                if (trail.nameRu != null) trail.nameRu!,
                if (trail.nameKk != null) trail.nameKk!,
                if (trail.altName != null) trail.altName!,
                ...trail.searchAliases,
              };
              return names.any((name) => name.toLowerCase().contains(needle));
            })
            .toList(growable: false);
        trails = matches.isEmpty ? curatedTrails : matches;
      }
    } finally {
      // Кезектің иесін тек оның өзі босатады; сонда келесі сұрау қате кезінде де тоқтап қалмайды.
      if (ticket == _request && !_disposed) {
        loading = false;
        _notify();
      }
      if (identical(_activeRequest, turnFuture)) _activeRequest = null;
      turn.complete();
    }
  }

  // Сервер, rate limit және байланыс қателерін пайдаланушыға арналған хабарламаға айналдырады.
  String _searchError(Object error) {
    // HTTP санаты бойынша түсінікті мәтін береді, бірақ техникалық себепті де жоғалтпайды.
    if (error is RateLimitException) {
      return 'The Overpass service is rate-limiting searches. Curated destinations remain available; wait a little before retrying.';
    }
    if (error is ServerException) {
      return 'The Overpass server returned HTTP ${error.statusCode}. Curated destinations remain available; try again later.';
    }
    if (error is NoConnectionException) {
      return 'Could not reach the Overpass service. Curated destinations remain available; check the connection and retry.';
    }
    return '${error.toString()} Curated destinations remain available.';
  }

  // Таңдалған маршрутты репозиторийден алып, күйде сақтайды.
  Future<void> select(String id) async {
    // Детальда ID бойынша lookup жасайды; нәтиже болмауы да заңды, сондықтан түрі nullable.
    selectedTrail = await repository.getTrailById(id);
    _notify();
  }

  // Іздеу мәтінін тазалап, бастапқы каталогты қайта жүктейді.
  void clearSearch() {
    // Таймерді тоқтатып бос query-мен load() шақыру арқылы бірдей stale-response қорғанысын қолданады.
    _debounce?.cancel();
    query = '';
    unawaited(load(search: ''));
  }
}
