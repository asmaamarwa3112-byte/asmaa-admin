import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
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
  static const Color kAccent = Color(0xFFD81B60);

  bool _isSupervisorMode = false;
  final _phoneCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();

  bool _unlocked = false;
  bool _loading = true;
  String _role = 'owner';
  String _staffId = 'OWNER';
  String _staffName = 'المدير العام';
  Map<String, dynamic> _permissions = {'all': true};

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
        _role = prefs.getString('staff_role') ?? 'owner';
        _staffId = prefs.getString('staff_id') ?? 'OWNER';
        _staffName = prefs.getString('staff_name') ?? 'المدير العام';
        _loading = false;
      });
    }
  }

  /// نفس أذونات وإشعارات الكابتن للمشرفين والدعم الفني
  Future<bool> _ensureSupervisorPermissions() async {
    await [
      Permission.location,
      Permission.camera,
      Permission.microphone,
      Permission.notification,
      Permission.phone,
      Permission.ignoreBatteryOptimizations,
    ].request();
    final always = await Permission.locationAlways.request();
    final gpsOn = await Geolocator.isLocationServiceEnabled();
    if (!gpsOn) {
      await Geolocator.openLocationSettings();
      return false;
    }
    if (!always.isGranted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'إلزامي: اختر (السماح طوال الوقت) للموقع لتفعيل حساب المشرف',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
      await openAppSettings();
      return false;
    }
    return true;
  }

    Future<void> _login() async {
    final code = _pinCtrl.text.trim();
    if (!_isSupervisorMode) {
      bool valid = false;
      try {
        final doc = await FirebaseFirestore.instance
            .collection('settings')
            .doc('admin_security')
            .get();
        final customPin = (doc.data()?['owner_pin'] ?? '').toString().trim();
        if (customPin.isNotEmpty) {
          valid = (code == customPin);
        } else {
          valid = (code == '31121992' || code == '01275232580' || code == '01108575627');
        }
      } catch (_) {
        valid = (code == '31121992' || code == '01275232580' || code == '01108575627');
      }

      if (valid) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('admin_unlocked_v1', true);
        await prefs.setString('staff_role', 'owner');
        await prefs.setString('staff_id', 'OWNER');
        await prefs.setString('staff_name', 'المدير العام');
        if (mounted) {
          setState(() {
            _unlocked = true;
            _role = 'owner';
            _staffId = 'OWNER';
            _staffName = 'المدير العام';
            _permissions = {'all': true};
          });
        }
      } else {
        _showErr('كلمة مرور المدير العام غير صحيحة');
      } 
    } else {
      final phone = _phoneCtrl.text.trim();
      if (phone.length < 11 || code.isEmpty) {
        _showErr('يرجى إدخال رقم هاتف المشرف وكلمة المرور');
        return;
      }
      final okPerm = await _ensureSupervisorPermissions();
      if (!okPerm) return;

      final doc = await FirebaseFirestore.instance
          .collection('supervisors')
          .doc(phone)
          .get();
      if (!doc.exists) {
        _showErr('هذا الرقم غير مسجل كمشرف لدى الإدارة');
        return;
      }
      final d = doc.data()!;
      if (d['isActive'] == false) {
        _showErr('تم إيقاف حساب المشرف من المدير العام');
        return;
      }
      if ((d['password'] ?? '').toString() != code) {
        _showErr('كلمة مرور المشرف غير صحيحة');
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('admin_unlocked_v1', true);
      await prefs.setString('staff_role', 'supervisor');
      await prefs.setString('staff_id', phone);
      await prefs.setString('staff_name', (d['name'] ?? 'مشرف').toString());

      if (mounted) {
        setState(() {
          _unlocked = true;
          _role = 'supervisor';
          _staffId = phone;
          _staffName = (d['name'] ?? 'مشرف').toString();
          _permissions = Map<String, dynamic>.from(d['permissions'] ?? {});
        });
      }
    }
  }

  void _showErr(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: kPrimary)),
      );
    }
    if (_unlocked) {
      return AdminHomeScreen(
        role: _role,
        staffId: _staffId,
        staffName: _staffName,
        initialPermissions: _permissions,
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFFDF8FA),
        appBar: AppBar(
          backgroundColor: kPrimary,
          foregroundColor: Colors.white,
          centerTitle: true,
          title: const Text('إدارة ودعم أسماء المصطفى'),
        ),
        body: Center(
          child: SingleChildScrollView(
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
                Text(
                  _isSupervisorMode
                      ? 'دخول المشرفين والدعم الفني'
                      : 'دخول الإدارة العليا',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: kPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                if (_isSupervisorMode) ...[
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    maxLength: 11,
                    decoration: InputDecoration(
                      labelText: 'رقم هاتف المشرف',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: _pinCtrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور',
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
                    child: Text(
                      _isSupervisorMode
                          ? 'دخول لوحة المشرفين'
                          : 'فتح لوحة الإدارة',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 46),
                    side: const BorderSide(color: kAccent),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  icon: Icon(
                    _isSupervisorMode
                        ? Icons.admin_panel_settings
                        : Icons.support_agent,
                    color: kAccent,
                  ),
                  label: Text(
                    _isSupervisorMode
                        ? 'العودة لدخول المدير العام'
                        : 'دخول المشرفين والدعم الفني',
                    style: const TextStyle(
                      color: kAccent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onPressed: () =>
                      setState(() => _isSupervisorMode = !_isSupervisorMode),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
