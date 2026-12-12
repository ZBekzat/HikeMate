import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/env.dart';
import '../../../core/theme/theme_model.dart';
import '../state/auth_model.dart';

// Профиль экраны AuthModel күйінен пайдаланушы атын/поштасын көрсетіп, шығу әрекетін ұсынады.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Your profile')),
    body: Consumer<AuthModel>(
      builder: (context, auth, _) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const CircleAvatar(radius: 42, child: Icon(Icons.person, size: 42)),
          const SizedBox(height: 14),
          Text(
            auth.user?.name ?? '',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(auth.user?.email ?? '', textAlign: TextAlign.center),
          const SizedBox(height: 28),
          ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('Settings & About'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Sign out'),
            onTap: auth.submitting ? null : auth.logout,
          ),
        ],
      ),
    ),
  );
}

// Баптауларда сақталатын қараңғы тақырып пен API/дереккөз туралы ақпарат көрсетіледі.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings & About')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Consumer<ThemeModel>(
          builder: (context, theme, _) => SwitchListTile(
            title: const Text('Dark theme'),
            value: theme.dark,
            onChanged: theme.setDark,
          ),
        ),
        const Divider(),
        const ListTile(
          title: Text('HikeMate'),
          subtitle: Text(
            'A hiking planner for discovering trails and organizing mountain trips.',
          ),
        ),
        const ListTile(title: Text('Version'), subtitle: Text('1.0.0')),
        ListTile(
          title: const Text('Environment'),
          subtitle: Text(
            '${Env.environment} · ${Env.useFakes ? 'Fake mode' : 'Mixed mode: MockAPI Trips, Overpass Trails and Open-Meteo weather; fake Account'}',
          ),
        ),
        ListTile(
          title: const Text('Configured API hosts'),
          subtitle: Text(
            'Overpass: ${Env.overpassHost}\nWeather: ${Env.openMeteoHost}\nTrips: ${Env.tripsHost}',
          ),
        ),
        ListTile(
          title: const Text('Weather mode'),
          subtitle: Text(Env.useFakes ? 'Demo (not live)' : 'Live Open-Meteo'),
        ),
        ListTile(
          title: const Text('Open-Meteo attribution'),
          subtitle: const Text(
            'Weather data by Open-Meteo.com\nCreative Commons Attribution 4.0 International (CC BY 4.0)\nhttps://creativecommons.org/licenses/by/4.0/',
          ),
          onTap: () => launchUrl(Uri.parse('https://open-meteo.com/')),
        ),
        const ListTile(
          title: Text('Attributions'),
          subtitle: Text(
            'Map data and tiles: © OpenStreetMap contributors. OpenStreetMap data is available under the Open Database License (ODbL).\nhttps://www.openstreetmap.org/copyright',
          ),
        ),
      ],
    ),
  );
}
