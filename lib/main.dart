import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/admin_home_screen.dart';

final FlutterLocalNotificationsPlugin adminNotifs =
    FlutterLocalNotificationsPlugin();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'AIzaSyA4355QEY_krkJFE4I8LNCGMAx46dUXDo',
      appId: '1:234683605477:android:60e6773da39fbcad5cf0c',
      messagingSenderId: '234683605477',
      projectId: 'asmaaelmostafa-83880',
      storageBucket: 'asmaaelmostafa-83880.firebasestorage.app',
    ),
  );
  try {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    await adminNotifs.initialize(
      const InitializationSettings(android: androidInit),
    );
    const channel = AndroidNotificationChannel(
      'asmaa_admin_alerts_v1',
      'تنبيهات إدارة أسماء المصطفى',
      description: 'إشعارات الطلبات الجديدة والكباتن والدعم',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
    );
    await adminNotifs
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  } catch (_) {}
  runApp(const AsmaaAdminApp());
}

class AsmaaAdminApp extends StatelessWidget {
  const AsmaaAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'إدارة أسماء المصطفى',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: const Color(0xFF880E4F),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF880E4F),
          primary: const Color(0xFF880E4F),
          secondary: const Color(0xFFD81B60),
        ),
        useMaterial3: true,
      ),
      home: const AdminAuthGate(),
    );
  }
}

class AdminAuthGate extends StatefulWidget {
  const AdminAuthGate({super.key});

  @override
  State<AdminAuthGate> createState() => _AdminAuthGateState();
}

class _AdminAuthGateState extends State<AdminAuthGate> {
  static const Color kPrimary = Color(0xFF880E4F);
  final _pinCtrl = TextEditingController();
  bool _unlocked = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _unlocked = prefs.getBool('admin_unlocked_v1') == true;
        _loading = false;
      });
    }
  }

  Future<void> _login() async {
    final code = _pinCtrl.text.trim();
    if (code == '31121992' || code == '01275232580' || code == '01108575627') {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('admin_unlocked_v1', true);
      if (mounted) setState(() => _unlocked = true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('كلمة مرور الإدارة غير صحيحة'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: kPrimary)),
      );
    }
    if (_unlocked) return const AdminHomeScreen();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFFDF8FA),
        appBar: AppBar(
          backgroundColor: kPrimary,
          foregroundColor: Colors.white,
          centerTitle: true,
          title: const Text('لوحة تحكم إدارة أسماء المصطفى'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Image.asset(
                    'assets/logo.png',
                    width: 100,
                    height: 100,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const CircleAvatar(
                      radius: 45,
                      backgroundColor: kPrimary,
                      child: Icon(Icons.admin_panel_settings,
                          size: 48, color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'دخول الإدارة العليا',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: kPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _pinCtrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'كلمة مرور المدير',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPrimary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                    onPressed: _login,
                    child: const Text(
                      'فتح لوحة الإدارة',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
