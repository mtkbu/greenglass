import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../main.dart' show app;
import '../theme.dart';
import '../widgets/glass.dart';

/// Feuille de connexion : recherche du bracelet GreenGlass ou mode démo.
Future<void> showConnectSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: GG.bg1,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => const _ConnectSheet(),
  );
}

class _ConnectSheet extends StatefulWidget {
  const _ConnectSheet();

  @override
  State<_ConnectSheet> createState() => _ConnectSheetState();
}

class _ConnectSheetState extends State<_ConnectSheet> {
  String? _error;
  bool _supported = true;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  Future<void> _begin() async {
    final ok = await app.ble.supported();
    if (!mounted) return;
    if (!ok) {
      setState(() => _supported = false);
      return;
    }
    _scan();
  }

  Future<void> _scan() async {
    setState(() => _error = null);
    try {
      await app.ble.startScan();
    } catch (e) {
      if (mounted) setState(() => _error = 'Recherche impossible : $e');
    }
  }

  @override
  void dispose() {
    app.ble.stopScan();
    super.dispose();
  }

  String _nameOf(ScanResult r) {
    final n = r.advertisementData.advName;
    if (n.isNotEmpty) return n;
    final p = r.device.platformName;
    return p.isNotEmpty ? p : 'Appareil inconnu';
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 16, 18, 18 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(color: GG.a(GG.neon, 0.4), borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(height: 14),
            Text('Connexion', style: GG.title(18)),
            const SizedBox(height: 4),
            Text('Allumez le bracelet (alimenté en USB) et gardez-le à moins de 2-3 m du téléphone.',
                style: GG.body(13, color: GG.muted)),
            const SizedBox(height: 14),
            if (!_supported)
              GlassCard(
                accent: GG.warning,
                child: Text('Le Bluetooth Low Energy n’est pas disponible sur cet appareil. Utilisez le mode démo.',
                    style: GG.body(13)),
              )
            else
              StreamBuilder<BluetoothAdapterState>(
                stream: app.ble.adapterState,
                builder: (context, snap) {
                  final st = snap.data;
                  if (st != null && st != BluetoothAdapterState.on) {
                    return GlassCard(
                      accent: GG.warning,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Le Bluetooth est désactivé.', style: GG.body(14, weight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          GlassButton(
                            label: 'Activer le Bluetooth',
                            icon: Icons.bluetooth,
                            compact: true,
                            onPressed: () async {
                              await app.ble.turnOnAdapter();
                              _scan();
                            },
                          ),
                        ],
                      ),
                    );
                  }
                  return _results();
                },
              ),
            const SizedBox(height: 14),
            const Divider(color: Color(0x3322FF88)),
            const SizedBox(height: 8),
            GlassButton(
              label: 'Mode démo (sans bracelet)',
              icon: Icons.play_circle_outline,
              accent: GG.lime,
              onPressed: () async {
                Navigator.of(context).pop();
                await app.startDemo();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _results() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StreamBuilder<bool>(
          stream: app.ble.isScanning,
          initialData: false,
          builder: (context, snap) {
            final scanning = snap.data ?? false;
            return Row(
              children: [
                Expanded(
                  child: Text(scanning ? 'Recherche en cours…' : 'Appareils trouvés',
                      style: GG.body(13, color: GG.muted)),
                ),
                if (scanning)
                  const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: GG.neon))
                else
                  TextButton.icon(
                    onPressed: _scan,
                    icon: const Icon(Icons.refresh, size: 18, color: GG.neon),
                    label: Text('Rechercher', style: GG.body(13, color: GG.neon)),
                  ),
              ],
            );
          },
        ),
        if (_error != null) Text(_error!, style: GG.body(12.5, color: GG.critical)),
        const SizedBox(height: 6),
        StreamBuilder<List<ScanResult>>(
          stream: app.ble.scanResults,
          initialData: const [],
          builder: (context, snap) {
            final list = (snap.data ?? const <ScanResult>[]).toList()
              ..sort((a, b) => b.rssi.compareTo(a.rssi));
            if (list.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('Aucun bracelet GreenGlass détecté pour l’instant.', style: GG.body(13)),
              );
            }
            return Column(
              children: [
                for (final r in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      onTap: () async {
                        final name = _nameOf(r);
                        Navigator.of(context).pop();
                        await app.connectDevice(r.device, name);
                      },
                      child: Row(
                        children: [
                          const Icon(Icons.bluetooth_connected, color: GG.neon),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_nameOf(r), style: GG.body(15, weight: FontWeight.w600)),
                                Text('Signal ${r.rssi} dBm', style: GG.body(12, color: GG.muted)),
                              ],
                            ),
                          ),
                          Text('Connecter', style: GG.body(13, color: GG.neon, weight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
