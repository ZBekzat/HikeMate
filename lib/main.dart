import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/api/api_client.dart';
import 'core/api/http_client_factory.dart';
import 'core/env.dart';
import 'core/storage/secure_store.dart';
import 'core/theme/theme_model.dart';
import 'features/account/data/auth_token_store.dart';
import 'features/account/data/fake_auth_repository.dart';
import 'features/account/state/auth_model.dart';
import 'features/account/screens/account_screens.dart';
import 'features/trails/data/fake_trail_repository.dart';
import 'features/trails/data/overpass_trail_repository.dart';
import 'features/trails/data/trail_repository.dart';
import 'features/trails/data/weather_repository.dart';
import 'features/trails/data/fake_weather_repository.dart';
import 'features/trails/data/open_meteo_weather_repository.dart';
import 'features/trails/state/trails_model.dart';
import 'features/trails/screens/trails_screen.dart';
import 'features/trips/data/fake_trip_repository.dart';
import 'features/trips/data/api_trip_repository.dart';
import 'features/trips/data/trip_repository.dart';
import 'features/trips/data/trip_detail_repository.dart';
import 'features/trips/state/trips_model.dart';
import 'features/trips/screens/trips_screen.dart';

// Қолданбаның composition root нүктесі: іске асырымдарды таңдап, ортақ тәуелділіктерді біріктіреді.
// Feature-first құрылымда Trails, Trips және Account өз экран/модель/репозиторий файлдарын бөлек ұстайды.
void main() {
  // main — композицияның жалғыз құрастырылатын жері: UI ішіндегі экрандар host таңдамайды.
  // Demo auth екі режимде де Secure Storage арқылы бірдей сақталады.
  final secureStore = SecureStore();
  final AuthTokenStore store = SecureAuthTokenStore(secureStore);
  // Fake режимі жергілікті Trips/Trails/Weather деректерін, Mixed режимі сол функцияларға API-лерді қолданады.
  // Картадағы көрініп тұрған OSM тайлдары екі режимде де жүктелуі мүмкін.
  // Сапарлар MockAPI-мен, ал тірі маршрут іздеуі Overpass endpoint-імен жұмыс істейді.
  final TripRepository tripsRepository = Env.useFakes
      ? FakeTripRepository()
      : ApiTripRepository(
          ApiClient(
            createHttpClient(),
            host: Env.tripsHost,
            secureStore: secureStore,
          ),
        );
  // FakeTrailRepository бастапқы каталогты жергілікті береді; Overpass іздеу сұрауларына арналған.
  final TrailRepository trailsRepository = Env.useFakes
      ? FakeTrailRepository()
      : OverpassTrailRepository(
          ApiClient(
            createHttpClient(),
            host: Env.overpassHost,
            secureStore: secureStore,
            timeout: const Duration(seconds: 30),
          ),
        );
  // Fake/live ауа райы нұсқалары экрандарға бір ортақ интерфейс арқылы беріледі.
  final WeatherRepository weatherRepository = Env.useFakes
      ? const FakeWeatherRepository()
      : OpenMeteoWeatherRepository(
          ApiClient(
            createHttpClient(),
            host: Env.openMeteoHost,
            secureStore: secureStore,
            timeout: const Duration(seconds: 15),
          ),
        );
  // Provider модельдерді экрандарға береді; ChangeNotifier күйі өзгерсе, тыңдаушы экран қайта салынады.
  // MultiProvider әр feature-дің model/repository тәуелділіктерін widget tree-ге береді.
  runApp(
    MultiProvider(
      providers: [
        // create Provider иелігіндегі модельді құрады; restore/load бірден басталып, UI async күйге өтеді.
        ChangeNotifierProvider(
          create: (_) => AuthModel(FakeAuthRepository(store))..restore(),
        ),
        ChangeNotifierProvider(
          create: (_) => TrailsModel(trailsRepository)..load(),
        ),
        Provider<WeatherRepository>.value(value: weatherRepository),
        ChangeNotifierProvider(
          create: (_) => TripsModel(tripsRepository)..load(),
        ),
        Provider(
          // Бір detail операциясы TripsModel мен TrailsModel репозиторийлерін бір жауапқа біріктіреді.
          create: (context) => TripDetailRepository(
            context.read<TripsModel>().repository,
            context.read<TrailsModel>().repository,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => ThemeModel(PreferencesThemeSettings())..load(),
        ),
      ],
      child: const HikeMateApp(),
    ),
  );
}

class HikeMateApp extends StatelessWidget {
  // Қолданба қабығы бір ортақ Material theme-ді барлық экранға таратады.
  const HikeMateApp({super.key});
  static const forest = Color(0xFF173F35);
  @override
  // ThemeModel сақталған тақырыпты жүктеп, MaterialApp көрінісін басқарады.
  Widget build(BuildContext context) => Consumer<ThemeModel>(
    // Consumer ThemeModel-оос dark утгыг уншаад MaterialApp-ийн сонгосон темаг шинэчилнэ.
    builder: (context, model, _) => MaterialApp(
      title: 'HikeMate',
      debugShowCheckedModeBanner: false,
      themeMode: model.dark ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: forest,
          surface: const Color(0xFFF7F7F0),
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F7F0),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: forest,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    ),
  );
}

class AuthGate extends StatelessWidget {
  // Session restore-оос бұрын login-ды ерте салмау үшін auth loading шешімін бір жерде басқарады.
  const AuthGate({super.key});
  @override
  // Сессия тексеріліп жатқанда жүктеу көрсетіп, содан кейін Login не HomeShell таңдайды.
  Widget build(BuildContext context) => Consumer<AuthModel>(
    builder: (context, auth, _) {
      if (auth.loading) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return auth.user == null ? const LoginScreen() : const HomeShell();
    },
  );
}

class LoginScreen extends StatefulWidget {
  // Form-ның контроллерлері мен пароль көріну күйі өзгеретіндіктен экран stateful.
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // GlobalKey өрістерді тексеруге, екі контроллер мәтінді login шақыруына беруге қолданылады.
  final form = GlobalKey<FormState>();
  final email = TextEditingController(text: 'hiker@example.com');
  final password = TextEditingController(text: 'hike123');
  bool visible = false;
  @override
  void dispose() {
    // TextEditingController-лерді босатып, экраннан кейін listener қалдырмау керек.
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  // Форма demo credentials-ті AuthModel-ге береді; тек репозиторий олардың дұрыстығын шешеді.
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.terrain,
                    size: 54,
                    color: HikeMateApp.forest,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'HikeMate',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const Text(
                    'Plan your next day in the mountains.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  TextFormField(
                    controller: email,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                    validator: (v) => v != null && v.contains('@')
                        ? null
                        : 'Enter a valid email.',
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: password,
                    obscureText: !visible,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => visible = !visible),
                        icon: Icon(
                          visible ? Icons.visibility_off : Icons.visibility,
                        ),
                      ),
                    ),
                    validator: (v) => v != null && v.length >= 6
                        ? null
                        : 'Use at least 6 characters.',
                  ),
                  const SizedBox(height: 18),
                  Consumer<AuthModel>(
                    builder: (context, auth, _) => Column(
                      children: [
                        if (auth.error != null)
                          Text(
                            auth.error ?? 'Sign in failed.',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: auth.submitting
                                ? null
                                : () {
                                    // Әр өріс validator-дан өтпесе auth repository шақырылмайды.
                                    if (form.currentState?.validate() ??
                                        false) {
                                      auth.login(email.text, password.text);
                                    }
                                  },
                            child: auth.submitting
                                ? const CircularProgressIndicator()
                                : const Text('Sign in'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Demo access: hiker@example.com · hike123',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  // index төменгі навигациядағы үш бөлімнің қайсысын белсенді көрсететінін белгілейді.
  int index = 0;
  @override
  // IndexedStack үш негізгі бөлімді сақтап, төменгі NavigationBar арқылы белсенді экранды ауыстырады.
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(
      index: index,
      children: const [TrailsScreen(), MyTripsScreen(), ProfileScreen()],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: index,
      onDestinationSelected: (value) => setState(() => index = value),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.explore_outlined),
          label: 'Trails',
        ),
        NavigationDestination(
          icon: Icon(Icons.backpack_outlined),
          label: 'My Trips',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          label: 'Profile',
        ),
      ],
    ),
  );
}
