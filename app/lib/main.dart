import 'package:flutter/material.dart';
import 'screens/dashboard_screen.dart';
import 'screens/health_screen.dart';
import 'screens/help_screen.dart';
import 'screens/history_screen.dart';
import 'state/app_controller.dart';
import 'theme.dart';
import 'widgets/glass.dart';

/// Contrôleur global de l'appli (état, Bluetooth, historique...).
final AppController app = AppController();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GreenGlassApp());
}

class GreenGlassApp extends StatefulWidget {
  const GreenGlassApp({super.key});

  @override
  State<GreenGlassApp> createState() => _GreenGlassAppState();
}

class _GreenGlassAppState extends State<GreenGlassApp> {
  @override
  void initState() {
    super.initState();
    app.init();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, app.settings]),
      builder: (context, _) {
        return EffectsScope(
          reduce: app.settings.reduceEffects,
          child: MaterialApp(
            title: 'GreenGlass',
            debugShowCheckedModeBanner: false,
            theme: GG.theme(),
            builder: (context, child) => GreenBackground(child: child ?? const SizedBox.shrink()),
            home: app.ready ? const _Shell() : const _Splash(),
          ),
        );
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PulseIcon(bpm: 70, color: GG.lime, size: 76),
            const SizedBox(height: 14),
            Text('GreenGlass', style: GG.title(30, color: GG.neon)),
            const SizedBox(height: 22),
            const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.4, color: GG.neon)),
          ],
        ),
      ),
    );
  }
}

class _Shell extends StatefulWidget {
  const _Shell();

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    if (!app.settings.disclaimerAccepted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showDisclaimer());
    }
  }

  Future<void> _showDisclaimer() async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: GG.bg2,
        title: Text('Prototype pédagogique', style: GG.title(16, color: GG.warning)),
        content: Text(
          'GreenGlass est un projet d’étude. Ce n’est pas un dispositif médical : les valeurs (surtout la SpO₂, la '
          'tension indicative et l’analyse IA) ne sont ni calibrées ni validées et ne remplacent jamais un avis médical.',
          style: GG.body(14),
        ),
        actions: [
          TextButton(
            onPressed: () {
              app.settings.acceptDisclaimer();
              Navigator.of(ctx).pop();
            },
            child: Text('J’ai compris', style: GG.body(14, color: GG.neon, weight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const pages = <Widget>[DashboardScreen(), HistoryScreen(), HealthScreen(), HelpScreen()];
    return Scaffold(
      body: SafeArea(bottom: false, child: IndexedStack(index: _index, children: pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.monitor_heart_outlined), selectedIcon: Icon(Icons.monitor_heart, color: GG.neon), label: 'Direct'),
          NavigationDestination(icon: Icon(Icons.show_chart), selectedIcon: Icon(Icons.show_chart, color: GG.neon), label: 'Historique'),
          NavigationDestination(icon: Icon(Icons.health_and_safety_outlined), selectedIcon: Icon(Icons.health_and_safety, color: GG.neon), label: 'Santé'),
          NavigationDestination(icon: Icon(Icons.help_outline), selectedIcon: Icon(Icons.help, color: GG.neon), label: 'Aide'),
        ],
      ),
    );
  }
}
