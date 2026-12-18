/// Configuration de l'appli. Les UUID BLE doivent rester IDENTIQUES à ceux du firmware
/// (firmware/GreenGlass/GreenGlass.ino et firmware/CONTRAT_BLE.md).
class AppConfig {
  // --- Bluetooth ---
  static const String deviceName = 'GreenGlass';
  static const String serviceUuid = '7a1c0001-6b5e-4b8e-9d3a-9c1f6a2b0001';
  static const String dataCharUuid = '7a1c0002-6b5e-4b8e-9d3a-9c1f6a2b0001'; // NOTIFY : mesures JSON
  static const String cmdCharUuid = '7a1c0003-6b5e-4b8e-9d3a-9c1f6a2b0001'; // WRITE  : commandes JSON

  // --- Cloud (Supabase) : OPTIONNEL ---
  // Deux façons de renseigner ces valeurs :
  //  1) à la compilation (--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...) ;
  //  2) dans l'appli, onglet « Santé » > « Compte cloud » (sans recompiler).
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');

  static const String appVersion = '1.0.0';
}
