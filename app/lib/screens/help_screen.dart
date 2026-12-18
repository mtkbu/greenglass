import 'package:flutter/material.dart';
import '../config.dart';
import '../theme.dart';
import '../widgets/glass.dart';

class _Faq {
  final String q;
  final String a;
  const _Faq(this.q, this.a);
}

const List<_Faq> _faq = [
  _Faq('Qu’est-ce que GreenGlass ?',
      'Un prototype pédagogique : un montage portable (ESP32-C3 + capteurs MAX30102 et LM35) envoie par Bluetooth la fréquence cardiaque, la SpO₂ et la température cutanée à cette appli, qui affiche les courbes, l’historique et les alertes.'),
  _Faq('Comment connecter le bracelet ?',
      'Alimentez le montage en USB (powerbank ou PC), activez le Bluetooth du téléphone, puis onglet « Direct » > « Se connecter » et choisissez « GreenGlass ». Restez à moins de 2-3 mètres.'),
  _Faq('Pourquoi la fréquence cardiaque affiche « -- » ?',
      'Le doigt n’est pas posé, il bouge ou il appuie trop fort/trop peu sur le capteur MAX30102. Posez le bout du doigt sans serrer et restez immobile 5 à 10 secondes. La SpO₂ met environ 4 secondes à apparaître.'),
  _Faq('La SpO₂ est-elle fiable ?',
      'Non, pas au sens médical : le calcul n’est pas calibré avec un oxymètre de référence. Elle sert à démontrer la chaîne de mesure.'),
  _Faq('D’où vient la tension artérielle ?',
      'Aucun capteur ne la mesure. Sans saisie, l’appli affiche une valeur INDICATIVE calculée grossièrement à partir de la fréquence cardiaque (non médicale). Pour une vraie valeur, saisissez la mesure d’un tensiomètre dans l’onglet « Santé ».'),
  _Faq('Que signifie l’analyse IA ?',
      'Un petit réseau de neurones (autoencodeur) a appris à quoi ressemblent des mesures normales. Quand les dernières 24 secondes s’en écartent, le score dépasse 1,00 : « évolution inhabituelle » (>1) ou « anomalie » (>2). Il a été entraîné sur des données SIMULÉES : c’est une démonstration, pas un diagnostic.'),
  _Faq('Que faire en cas d’alerte ?',
      'Vérifiez d’abord le montage (doigt bien posé, capteur correct). Si vous vous sentez mal, ne vous fiez pas à cette appli : contactez un professionnel de santé ou les urgences.'),
  _Faq('Mes données sont-elles envoyées sur Internet ?',
      'Non, sauf si vous activez le compte cloud (Supabase) dans l’onglet « Santé ». Sinon tout reste sur le téléphone, y compris le modèle d’IA.'),
  _Faq('Comment présenter sans bracelet ?',
      'Onglet « Direct » > « Mode démo ». Les boutons « Tachycardie », « Hypoxie » et « Fièvre » simulent un événement pendant 30 secondes pour montrer les alertes et la détection d’anomalies.'),
];

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        Text('AIDE', style: GG.title(22, color: GG.neon)),
        Text('Questions fréquentes et limites', style: GG.body(12.5, color: GG.muted)),
        const SizedBox(height: 14),
        GlassCard(
          accent: GG.warning,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.health_and_safety_outlined, color: GG.warning),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Prototype pédagogique. Ce n’est PAS un dispositif médical : il ne diagnostique rien, ne remplace pas un avis médical et ne doit pas servir à prendre une décision de santé.',
                  style: GG.body(13.5),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final f in _faq)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  iconColor: GG.neon,
                  collapsedIconColor: GG.neon,
                  tilePadding: const EdgeInsets.symmetric(horizontal: 10),
                  childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  title: Text(f.q, style: GG.body(14.5, weight: FontWeight.w600)),
                  children: [Text(f.a, style: GG.body(13.5, color: GG.muted))],
                ),
              ),
            ),
          ),
        const SizedBox(height: 10),
        Center(child: Text('GreenGlass ${AppConfig.appVersion} · BNRcompany · Thème 4', style: GG.body(11.5, color: GG.muted))),
      ],
    );
  }
}
