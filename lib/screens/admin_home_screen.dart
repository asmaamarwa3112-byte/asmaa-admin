import 'dart:async';
import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart';
import 'admin_chat_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  static const Color kPrimary = Color(0xFF880E4F);
  static const Color kAccent = Color(0xFFD81B60);
  static const Color kCardPink = Color(0xFFFCE4EC);

  int _tabIndex = 0;
  final AudioPlayer _alertPlayer = AudioPlayer();
  StreamSubscription<QuerySnapshot>? _ordersWatchSub;
  final Set<String> _knownOrderIds = {};
  bool _initialOrdersDone = false;

  @override
  void initState() {
    super.initState();
    _startRealtimeAlerts();
  }

  void _startRealtimeAlerts() {
    _ordersWatchSub = FirebaseFirestore.instance
        .collection('orders')
        .snapshots()
        .listen((snap) {
      if (!_initialOrdersDone) {
        for (final d in snap.docs) {
          _knownOrderIds.add(d.id);
        }
        _initialOrdersDone = true;
        return;
      }
      for (final change in snap.docChanges) {
        final data = change.doc.data() ?? {};
        if (change.type == DocumentChangeType.added &&
            !_knownOrderIds.contains(change.doc.id)) {
          _knownOrderIds.add(change.doc.id);
          _notifyAdmin(
            'طلب جديد ينتظر مندوباً!',
            '${data['categoryName'] ?? 'طلب'} - السعر: ${data['totalPrice'] ?? data['deliveryFee'] ?? 0} ج',
          );
        } else if (change.type == DocumentChangeType.modified &&
            data['status'] == 'cancelled') {
          _notifyAdmin(
            'تم إلغاء طلب!',
            'ألغى ${data['clientName'] ?? 'العميل'} الطلب رقم #${change.doc.id.substring(0, 5)}',
          );
        }
      }
    });
  }

  Future<void> _notifyAdmin(String title, String body) async {
    try {
      await SystemSound.play(SystemSoundType.alert);
      await _alertPlayer.play(AssetSource('alert.mp3'));
    } catch (_) {}
    try {
      const details = AndroidNotificationDetails(
        'asmaa_admin_alerts_v1',
        'تنبيهات إدارة أسماء المصطفى',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
      );
      await adminNotifs.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title,
        body,
        const NotificationDetails(android: details),
      );
    } catch (_) {}
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  String _specialtyLabel(String code) {
    switch (code) {
      case 'ride':
        return 'وصلني مشوار';
      case 'banota':
        return 'مشوار بنوتة';
      case 'shipping':
        return 'اشحن أي حاجة';
      default:
        return 'توصيل طلبات';
    }
  }

  @override
  void dispose() {
    _ordersWatchSub?.cancel();
    _alertPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildOperationsTab(),
      _buildDriversManagementTab(),
      _buildStoresB2BTab(),
      _buildPricingAndMasterConfigTab(),
      _buildSupportAndClientsTab(),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFFDF8FA),
        appBar: AppBar(
          backgroundColor: kPrimary,
          foregroundColor: Colors.white,
          title: const Text(
            'إدارة منظومة أسماء المصطفى',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.remove('admin_unlocked_v1');
                if (mounted) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const AdminAuthGate()),
                  );
                }
              },
            ),
          ],
        ),
        body: SafeArea(child: pages[_tabIndex]),
        bottomNavigationBar: SafeArea(
          child: BottomNavigationBar(
            currentIndex: _tabIndex,
            onTap: (i) => setState(() => _tabIndex = i),
            type: BottomNavigationBarType.fixed,
            selectedItemColor: kPrimary,
            unselectedItemColor: Colors.grey.shade600,
            selectedFontSize: 11,
            unselectedFontSize: 10,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.dashboard),
                label: 'العمليات',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.two_wheeler),
                label: 'الكباتن',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.store),
                label: 'متاجر B2B',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.tune),
                label: 'التسعير والتحكم',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.support_agent),
                label: 'الدعم والعملاء',
              ),
            ],
          ),
        ),
      ),
    );
  }
  // ==================== التبويب 1: العمليات الحية والتقارير ====================
  Widget _buildOperationsTab() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('orders')
          .orderBy('createdAt', descending: true)
          .limit(60)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator(color: kPrimary));
        }
        final docs = snap.data!.docs;
        int activeCount = 0;
        int completedCount = 0;
        double totalVolume = 0;
        double adminProfit = 0;

        for (final d in docs) {
          final m = d.data() as Map<String, dynamic>;
          final st = (m['status'] ?? '').toString();
          if (st == 'completed') {
            completedCount++;
            totalVolume +=
                ((m['totalPrice'] ?? m['deliveryFee'] ?? 0) as num).toDouble();
            adminProfit += ((m['adminCommission'] ?? 0) as num).toDouble();
          } else if (st != 'cancelled') {
            activeCount++;
          }
        }

        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [kPrimary, kAccent]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Text(
                    'ملخص التشغيل والخزنة (آخر 60 طلب)',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _statBox('نشطة الآن', '$activeCount'),
                      _statBox('مكتملة', '$completedCount'),
                      _statBox('الإجمالي', '${totalVolume.toInt()} ج'),
                      _statBox('ربح الإدارة', '${adminProfit.toInt()} ج'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'متابعة الطلبات لحظة بلحظة:',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: kPrimary,
              ),
            ),
            const SizedBox(height: 8),
            ...docs.map((doc) {
              final o = doc.data() as Map<String, dynamic>;
              final st = (o['status'] ?? 'pending').toString();
              return Card(
                color: st == 'cancelled' ? Colors.red.shade50 : Colors.white,
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${o['categoryName'] ?? 'طلب'} - ${o['totalPrice'] ?? o['deliveryFee'] ?? 0} ج',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: kPrimary,
                              ),
                            ),
                          ),
                          Chip(
                            label: Text(st, style: const TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                      Text('العميل: ${o['clientName'] ?? ''} (${o['clientPhone'] ?? ''})'),
                      if ((o['storeName'] ?? '').toString().isNotEmpty)
                        Text(
                          'المتجر B2B: ${o['storeName']}',
                          style: const TextStyle(
                            color: Colors.blue,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      Text('الكابتن: ${o['driverName'] ?? 'لم يُقبل بعد'}'),
                      Text('من: ${o['pickupAddress'] ?? ''}'),
                      Text('إلى: ${o['dropoffAddress'] ?? ''}'),
                      if (st != 'completed' && st != 'cancelled') ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue.shade800,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => _assignDriverManuallyDialog(doc.id),
                              child: const Text('تعيين كابتن'),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red,
                              ),
                              onPressed: () async {
                                await doc.reference.update({
                                  'status': 'cancelled',
                                  'cancelledBy': 'admin',
                                });
                                _snack('تم إلغاء الطلب من الإدارة');
                              },
                              child: const Text('إلغاء الطلب'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  Widget _statBox(String label, String val) {
    return Column(
      children: [
        Text(
          val,
          style: const TextStyle(
            color: Colors.amber,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }

  Future<void> _assignDriverManuallyDialog(String orderId) async {
    final driversSnap = await FirebaseFirestore.instance
        .collection('drivers')
        .where('isApproved', isEqualTo: true)
        .get();
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('اختر كابتن لتعيين الطلب له'),
          content: SizedBox(
            width: double.maxFinite,
            height: 300,
            child: ListView(
              children: driversSnap.docs.map((d) {
                final m = d.data();
                return ListTile(
                  title: Text(m['name'] ?? ''),
                  subtitle: Text(
                    '${_specialtyLabel((m['specialty'] ?? 'normal').toString())} - ${m['phone'] ?? ''}',
                  ),
                  onTap: () async {
                    await FirebaseFirestore.instance
                        .collection('orders')
                        .doc(orderId)
                        .update({
                      'status': 'accepted',
                      'driverId': d.id,
                      'driverName': m['name'] ?? '',
                      'driverPhone': m['phone'] ?? '',
                      'driverPlate': m['plateNumber'] ?? '',
                    });
                    if (ctx.mounted) Navigator.pop(ctx);
                    _snack('تم تعيين الطلب للكابتن ${m['name']}');
                  },
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  // ==================== التبويب 2: إدارة الكباتن وإضافة مندوب يدوياً ====================
  Widget _buildDriversManagementTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        SizedBox(
          height: 50,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: kPrimary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.person_add),
            label: const Text(
              'إضافة مندوب / كابتن جديد يدوياً',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            onPressed: _addDriverManuallyDialog,
          ),
        ),
        const SizedBox(height: 12),

        // طلبات تغيير التخصص المعلقة
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('specialty_requests')
              .where('status', isEqualTo: 'pending')
              .snapshots(),
          builder: (context, reqSnap) {
            final reqs = reqSnap.data?.docs ?? [];
            if (reqs.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'طلبات تغيير التخصص من الكباتن:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.deepOrange,
                  ),
                ),
                ...reqs.map((r) {
                  final m = r.data() as Map<String, dynamic>;
                  return Card(
                    color: Colors.amber.shade50,
                    child: ListTile(
                      title: Text('${m['driverName'] ?? ''} (${m['driverId']})'),
                      subtitle: Text(
                        'يرغب في التحويل إلى: ${_specialtyLabel((m['requestedSpecialty'] ?? 'normal').toString())}',
                      ),
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () async {
                          await FirebaseFirestore.instance
                              .collection('drivers')
                              .doc(m['driverId'])
                              .update({
                            'specialty': m['requestedSpecialty'],
                          });
                          await r.reference.update({'status': 'approved'});
                          _snack('تم تغيير تخصص الكابتن فوراً');
                        },
                        child: const Text('موافقة'),
                      ),
                    ),
                  );
                }),
                const Divider(),
              ],
            );
          },
        ),

        // إيصالات سداد المديونية المعلقة
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('debt_payments')
              .where('status', isEqualTo: 'pending')
              .snapshots(),
          builder: (context, paySnap) {
            final pays = paySnap.data?.docs ?? [];
            if (pays.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'إيصالات سداد مديونية بانتظار المراجعة:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue,
                  ),
                ),
                ...pays.map((p) {
                  final m = p.data() as Map<String, dynamic>;
                  final b64 = (m['receiptBase64'] ?? '').toString();
                  return Card(
                    color: Colors.blue.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'الكابتن: ${m['driverName']} | المبلغ: ${m['debtAmount']} ج',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          if (b64.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Image.memory(
                                base64Decode(b64),
                                height: 150,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () async {
                              await FirebaseFirestore.instance
                                  .collection('drivers')
                                  .doc(m['driverId'])
                                  .update({'debtBalance': 0.0});
                              await p.reference.update({'status': 'approved'});
                              _snack('تم اعتماد الإيصال وتصفير مديونية الكابتن');
                            },
                            child: const Text('اعتماد وتصفير المديونية'),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const Divider(),
              ],
            );
          },
        ),

        // قائمة جميع الكباتن
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('drivers').snapshots(),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: kPrimary),
              );
            }
            final drivers = snap.data!.docs;
            return Column(
              children: drivers.map((doc) {
                final d = doc.data() as Map<String, dynamic>;
                final bool approved = d['isApproved'] == true;
                final bool blocked = d['isBlocked'] == true;
                final bool online = d['isOnline'] == true;

                return Card(
                  color: approved ? Colors.white : Colors.amber.shade50,
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.circle,
                              size: 12,
                              color: online ? Colors.green : Colors.grey,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${d['name'] ?? ''} (${doc.id})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: kPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'التخصص: ${_specialtyLabel((d['specialty'] ?? 'normal').toString())} | الزون: ${d['zone'] ?? 'عام'}',
                        ),
                        if ((d['assignedStoreName'] ?? '')
                            .toString()
                            .isNotEmpty)
                          Text(
                            'مخصص لمتجر B2B: ${d['assignedStoreName']}',
                            style: const TextStyle(
                              color: Colors.blue,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        Text(
                          'المديونية: ${((d['debtBalance'] ?? 0) as num).toStringAsFixed(1)} ج | الرحلات: ${d['completedOrders'] ?? 0}',
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: approved
                                    ? Colors.blue.shade800
                                    : Colors.green.shade700,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => _editDriverDialog(doc.id, d),
                              child: Text(approved
                                  ? 'تعديل / ربط B2B'
                                  : 'مراجعة المستندات وتفعيل'),
                            ),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor:
                                    blocked ? Colors.green : Colors.red,
                              ),
                              onPressed: () async {
                                await doc.reference
                                    .update({'isBlocked': !blocked});
                                _snack(blocked
                                    ? 'تم فك الحظر عن الكابتن'
                                    : 'تم إيقاف حساب الكابتن فوراً');
                              },
                              child: Text(blocked ? 'فك الحظر' : 'إيقاف الحساب'),
                            ),
                            OutlinedButton(
                              onPressed: () async {
                                await doc.reference
                                    .update({'debtBalance': 0.0});
                                _snack('تم تصفير المديونية');
                              },
                              child: const Text('تصفير المديونية'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Future<void> _addDriverManuallyDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final nidCtrl = TextEditingController();
    final zoneCtrl = TextEditingController(text: 'عام');
    String gender = 'male';
    String veh = 'bike';
    String spec = 'normal';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إضافة مندوب / كابتن جديد يدوياً'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'الاسم الرباعي'),
                  ),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    maxLength: 11,
                    decoration: const InputDecoration(labelText: 'رقم الهاتف'),
                  ),
                  TextField(
                    controller: passCtrl,
                    decoration: const InputDecoration(labelText: 'كلمة المرور'),
                  ),
                  TextField(
                    controller: nidCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 14,
                    decoration: const InputDecoration(labelText: 'الرقم القومي'),
                  ),
                  TextField(
                    controller: zoneCtrl,
                    decoration: const InputDecoration(labelText: 'الزون / المنطقة'),
                  ),
                  DropdownButtonFormField<String>(
                    value: gender,
                    decoration: const InputDecoration(labelText: 'النوع'),
                    items: const [
                      DropdownMenuItem(value: 'male', child: Text('ذكر')),
                      DropdownMenuItem(value: 'female', child: Text('أنثى')),
                    ],
                    onChanged: (v) => setSt(() => gender = v!),
                  ),
                  DropdownButtonFormField<String>(
                    value: veh,
                    decoration: const InputDecoration(labelText: 'المركبة'),
                    items: const [
                      DropdownMenuItem(value: 'bike', child: Text('موتوسيكل')),
                      DropdownMenuItem(value: 'car', child: Text('سيارة')),
                      DropdownMenuItem(value: 'tricycle', child: Text('تروسيكل')),
                      DropdownMenuItem(value: 'truck', child: Text('ربع نقل')),
                    ],
                    onChanged: (v) => setSt(() => veh = v!),
                  ),
                  DropdownButtonFormField<String>(
                    value: spec,
                    decoration: const InputDecoration(labelText: 'التخصص'),
                    items: const [
                      DropdownMenuItem(value: 'normal', child: Text('توصيل طلبات')),
                      DropdownMenuItem(value: 'ride', child: Text('وصلني مشوار')),
                      DropdownMenuItem(value: 'banota', child: Text('مشوار بنوتة')),
                      DropdownMenuItem(value: 'shipping', child: Text('اشحن أي حاجة')),
                    ],
                    onChanged: (v) => setSt(() => spec = v!),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  final ph = phoneCtrl.text.trim();
                  final pw = passCtrl.text.trim();
                  if (ph.length < 11 || pw.length < 6) return;
                  final hash = sha256
                      .convert(utf8.encode('ASMAA_DRV_SALT_$pw'))
                      .toString();
                  await FirebaseFirestore.instance
                      .collection('drivers')
                      .doc(ph)
                      .set({
                    'driverId': ph,
                    'name': nameCtrl.text.trim(),
                    'phone': ph,
                    'nationalId': nidCtrl.text.trim(),
                    'passwordHash': hash,
                    'gender': gender,
                    'vehicleType': veh,
                    'specialty': spec,
                    'zone': zoneCtrl.text.trim(),
                    'referralCode': 'CAP${ph.substring(ph.length - 4)}',
                    'isApproved': true,
                    'isOnline': false,
                    'isOnBreak': false,
                    'isBlocked': false,
                    'debtBalance': 0.0,
                    'cashInHand': 500.0,
                    'completedOrders': 0,
                    'createdAt': FieldValue.serverTimestamp(),
                  });
                  if (ctx.mounted) Navigator.pop(ctx);
                  _snack('تم إضافة وتفعيل الكابتن بنجاح');
                },
                child: const Text('حفظ وتفعيل'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editDriverDialog(
    String driverId,
    Map<String, dynamic> d,
  ) async {
    final zoneCtrl =
        TextEditingController(text: (d['zone'] ?? 'عام').toString());
    String spec = (d['specialty'] ?? 'normal').toString();
    String assignedStoreId = (d['assignedStoreId'] ?? '').toString();
    String assignedStoreName = (d['assignedStoreName'] ?? '').toString();

    final storesSnap =
        await FirebaseFirestore.instance.collection('stores').get();
    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text('إدارة الكابتن: ${d['name'] ?? ''}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if ((d['idFrontBase64'] ?? '').toString().isNotEmpty) ...[
                    const Text('البطاقة وش:'),
                    Image.memory(
                      base64Decode(d['idFrontBase64']),
                      height: 110,
                    ),
                  ],
                  if ((d['idBackBase64'] ?? '').toString().isNotEmpty) ...[
                    const Text('البطاقة ضهر:'),
                    Image.memory(
                      base64Decode(d['idBackBase64']),
                      height: 110,
                    ),
                  ],
                  if ((d['vehicleLicenseBase64'] ?? '').toString().isNotEmpty) ...[
                    const Text('رخصة المركبة:'),
                    Image.memory(
                      base64Decode(d['vehicleLicenseBase64']),
                      height: 110,
                    ),
                  ],
                  if ((d['drivingLicenseBase64'] ?? '').toString().isNotEmpty) ...[
                    const Text('رخصة القيادة:'),
                    Image.memory(
                      base64Decode(d['drivingLicenseBase64']),
                      height: 110,
                    ),
                  ],
                  TextField(
                    controller: zoneCtrl,
                    decoration: const InputDecoration(labelText: 'الزون / المنطقة'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: spec,
                    decoration: const InputDecoration(labelText: 'التخصص'),
                    items: const [
                      DropdownMenuItem(value: 'normal', child: Text('توصيل طلبات')),
                      DropdownMenuItem(value: 'ride', child: Text('وصلني مشوار')),
                      DropdownMenuItem(value: 'banota', child: Text('مشوار بنوتة')),
                      DropdownMenuItem(value: 'shipping', child: Text('اشحن أي حاجة')),
                    ],
                    onChanged: (v) => setSt(() => spec = v!),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: storesSnap.docs.any((s) => s.id == assignedStoreId)
                        ? assignedStoreId
                        : '',
                    decoration: const InputDecoration(
                      labelText: 'تخصيص لمتجر / صيدلية B2B (اختياري)',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('مندوب عام (غير مخصص لمتجر)'),
                      ),
                      ...storesSnap.docs.map((s) {
                        return DropdownMenuItem(
                          value: s.id,
                          child: Text(s['name'] ?? s.id),
                        );
                      }),
                    ],
                    onChanged: (v) {
                      setSt(() {
                        assignedStoreId = v ?? '';
                        if (assignedStoreId.isEmpty) {
                          assignedStoreName = '';
                        } else {
                          final found = storesSnap.docs
                              .firstWhere((s) => s.id == assignedStoreId);
                          assignedStoreName = (found['name'] ?? '').toString();
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  await FirebaseFirestore.instance
                      .collection('drivers')
                      .doc(driverId)
                      .update({
                    'isApproved': true,
                    'zone': zoneCtrl.text.trim(),
                    'specialty': spec,
                    'assignedStoreId': assignedStoreId,
                    'assignedStoreName': assignedStoreName,
                  });
                  if (ctx.mounted) Navigator.pop(ctx);
                  _snack('تم حفظ التعديلات واعتماد الكابتن فوراً');
                },
                child: const Text('اعتماد وحفظ التغييرات'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== التبويب 3: متاجر B2B وكشف حسابها اليومي بالتاريخ والوقت ====================
  Widget _buildStoresB2BTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        SizedBox(
          height: 50,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: kPrimary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.add_business),
            label: const Text(
              'إضافة متجر / مطعم / صيدلية B2B جديدة',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            onPressed: _addStoreB2BDialog,
          ),
        ),
        const SizedBox(height: 12),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('stores').snapshots(),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: kPrimary),
              );
            }
            final stores = snap.data!.docs;
            return Column(
              children: stores.map((doc) {
                final s = doc.data() as Map<String, dynamic>;
                final bool active = s['isActive'] != false;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${s['name'] ?? ''} (${s['category'] ?? ''})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: kPrimary,
                                ),
                              ),
                            ),
                            Switch(
                              value: active,
                              activeColor: Colors.green,
                              onChanged: (v) =>
                                  doc.reference.update({'isActive': v}),
                            ),
                          ],
                        ),
                        Text(
                          'الهاتف: ${s['phone'] ?? ''} | العنوان: ${s['address'] ?? ''}',
                        ),
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue.shade800,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.receipt_long, size: 18),
                          label: const Text(
                            'كشف حساب المتجر ورحلاته بالتاريخ والوقت',
                          ),
                          onPressed: () =>
                              _showStoreStatementDialog(doc.id, s['name'] ?? ''),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Future<void> _addStoreB2BDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final latCtrl = TextEditingController(text: '30.0444');
    final lngCtrl = TextEditingController(text: '31.2357');
    String cat = 'مطاعم';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إضافة متجر / صيدلية B2B جديدة'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'اسم المتجر / الصيدلية'),
                  ),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    maxLength: 11,
                    decoration: const InputDecoration(labelText: 'رقم هاتف الدخول'),
                  ),
                  TextField(
                    controller: passCtrl,
                    decoration: const InputDecoration(labelText: 'كلمة المرور'),
                  ),
                  TextField(
                    controller: addrCtrl,
                    decoration: const InputDecoration(labelText: 'العنوان بالتفصيل'),
                  ),
                  DropdownButtonFormField<String>(
                    value: cat,
                    decoration: const InputDecoration(labelText: 'القسم'),
                    items: const [
                      DropdownMenuItem(value: 'مطاعم', child: Text('مطاعم')),
                      DropdownMenuItem(value: 'صيدليات', child: Text('صيدليات')),
                      DropdownMenuItem(value: 'سوبرماركت', child: Text('سوبرماركت')),
                      DropdownMenuItem(value: 'أخرى', child: Text('أخرى')),
                    ],
                    onChanged: (v) => setSt(() => cat = v!),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: latCtrl,
                          decoration: const InputDecoration(labelText: 'خط العرض Lat'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: lngCtrl,
                          decoration: const InputDecoration(labelText: 'خط الطول Lng'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  final ph = phoneCtrl.text.trim();
                  if (ph.length < 11 || nameCtrl.text.trim().isEmpty) return;
                  await FirebaseFirestore.instance
                      .collection('stores')
                      .doc(ph)
                      .set({
                    'name': nameCtrl.text.trim(),
                    'phone': ph,
                    'password': passCtrl.text.trim(),
                    'address': addrCtrl.text.trim(),
                    'category': cat,
                    'lat': double.tryParse(latCtrl.text.trim()) ?? 30.0444,
                    'lng': double.tryParse(lngCtrl.text.trim()) ?? 31.2357,
                    'isActive': true,
                    'createdAt': FieldValue.serverTimestamp(),
                  });
                  if (ctx.mounted) Navigator.pop(ctx);
                  _snack('تم إضافة المتجر B2B بنجاح');
                },
                child: const Text('حفظ المتجر'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showStoreStatementDialog(
    String storeId,
    String storeName,
  ) async {
    final ordersSnap = await FirebaseFirestore.instance
        .collection('orders')
        .where('storeId', isEqualTo: storeId)
        .get();
    if (!mounted) return;

    final now = DateTime.now();
    int todayTrips = 0;
    double totalStoreFees = 0;
    double totalDriverShare = 0;
    double totalAdminProfit = 0;

    final List<Map<String, dynamic>> rows = [];

    for (final d in ordersSnap.docs) {
      final m = d.data();
      final ts = m['createdAt'] as Timestamp?;
      final dt = ts?.toDate() ?? now;
      final isToday =
          dt.year == now.year && dt.month == now.month && dt.day == now.day;
      if (isToday) todayTrips++;

      final double fee = ((m['deliveryFee'] ?? 0) as num).toDouble();
      final double drv =
          ((m['driverNetEarning'] ?? fee) as num).toDouble();
      final double adm = ((m['adminCommission'] ?? 0) as num).toDouble();

      if (m['status'] == 'completed') {
        totalStoreFees += fee;
        totalDriverShare += drv;
        totalAdminProfit += adm;
      }

      rows.add({
        'dateStr':
            '${dt.year}/${dt.month}/${dt.day} - ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}',
        'client': m['clientName'] ?? '',
        'driver': m['driverName'] ?? 'غير معين',
        'fee': fee,
        'status': m['status'] ?? '',
      });
    }

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('كشف حساب: $storeName'),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: kCardPink,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'رحلات اليوم: $todayTrips | إجمالي الرحلات: ${rows.length}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'إجمالي التوصيل: ${totalStoreFees.toInt()} ج | نصيب المناديب: ${totalDriverShare.toInt()} ج',
                      ),
                      Text(
                        'صافي عمولة الإدارة: ${totalAdminProfit.toInt()} ج',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: rows.isEmpty
                      ? const Center(child: Text('لا توجد رحلات مسجلة للمتجر'))
                      : ListView.builder(
                          itemCount: rows.length,
                          itemBuilder: (_, i) {
                            final r = rows[i];
                            return ListTile(
                              dense: true,
                              title: Text(
                                '${r['client']} (${r['fee']} ج) - ${r['status']}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                'التاريخ: ${r['dateStr']} | الكابتن: ${r['driver']}',
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== التبويب 4: التسعير والتحكم الكامل (شامل شرائح B2B الـ 3) ====================
  Widget _buildPricingAndMasterConfigTab() {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('app_config')
          .doc('master')
          .snapshots(),
      builder: (context, snap) {
        final cfg = (snap.data?.data() as Map<String, dynamic>?) ?? {};
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            // 1. قسم تسعيرة B2B الخاصة بـ 3 شرائح حسب المسافة (سعر المتجر + نصيب المندوب + عمولة المدير)
            Card(
              color: kCardPink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'تسعيرة المتاجر B2B (3 شرائح حسب المسافة)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: kPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'الشريحة 1 (حتى ${cfg['b2bTier1MaxKm'] ?? 3} كم): المتجر ${cfg['b2bTier1Total'] ?? ''} ج | المندوب ${cfg['b2bTier1Driver'] ?? ''} ج | الإدارة ${cfg['b2bTier1Admin'] ?? ''} ج',
                    ),
                    Text(
                      'الشريحة 2 (حتى ${cfg['b2bTier2MaxKm'] ?? 6} كم): المتجر ${cfg['b2bTier2Total'] ?? ''} ج | المندوب ${cfg['b2bTier2Driver'] ?? ''} ج | الإدارة ${cfg['b2bTier2Admin'] ?? ''} ج',
                    ),
                    Text(
                      'الشريحة 3 (أكثر من ${cfg['b2bTier2MaxKm'] ?? 6} كم): المتجر ${cfg['b2bTier3Total'] ?? ''} ج | المندوب ${cfg['b2bTier3Driver'] ?? ''} ج | الإدارة ${cfg['b2bTier3Admin'] ?? ''} ج',
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kPrimary,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.edit),
                      label: const Text('تعديل شرائح وأسعار B2B الـ 3'),
                      onPressed: () => _editB2BTiersDialog(cfg),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // 2. التسعير العام + البونص + العمولة + المحفظة + الواتساب
            Card(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'إعدادات المنظومة والتسعير العام والبونص',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: kPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      activeColor: Colors.deepOrange,
                      title: const Text('تفعيل حافز وقت الذروة / المطر'),
                      value: cfg['isSurgeActive'] == true,
                      onChanged: (v) => FirebaseFirestore.instance
                          .collection('app_config')
                          .doc('master')
                          .set({'isSurgeActive': v}, SetOptions(merge: true)),
                    ),
                    Text(
                      'تارجت البونص اليومي: ${cfg['dailyBonusTarget'] ?? 15} رحلة = ${cfg['dailyBonusAmount'] ?? 50} ج بونص',
                    ),
                    Text(
                      'عمولة الإدارة العامة: ${cfg['adminCommissionPercent'] ?? 15}% | الحد الأقصى للمديونية: ${cfg['maxDriverDebt'] ?? 100} ج',
                    ),
                    Text(
                      'رقم فودافون كاش: ${cfg['vodafoneCashNumber'] ?? '01108575627'}',
                    ),
                    Text(
                      'واتساب الدعم: ${cfg['supportWhatsapp'] ?? '01275232580'}',
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade800,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.settings),
                      label: const Text('تعديل الأسعار والبونص والمحفظة والنصوص'),
                      onPressed: () => _editMasterSettingsDialog(cfg),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // 3. إضافة قسم جديد في تطبيق العميل
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal.shade700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: const Icon(Icons.category),
              label: const Text(
                'إضافة قسم جديد في تطبيق العميل',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              onPressed: _addCustomCategoryDialog,
            ),
          ],
        );
      },
    );
  }

  Future<void> _editB2BTiersDialog(Map<String, dynamic> cfg) async {
    final t1Km =
        TextEditingController(text: (cfg['b2bTier1MaxKm'] ?? '3').toString());
    final t1Tot =
        TextEditingController(text: (cfg['b2bTier1Total'] ?? '').toString());
    final t1Drv =
        TextEditingController(text: (cfg['b2bTier1Driver'] ?? '').toString());
    final t1Adm =
        TextEditingController(text: (cfg['b2bTier1Admin'] ?? '').toString());

    final t2Km =
        TextEditingController(text: (cfg['b2bTier2MaxKm'] ?? '6').toString());
    final t2Tot =
        TextEditingController(text: (cfg['b2bTier2Total'] ?? '').toString());
    final t2Drv =
        TextEditingController(text: (cfg['b2bTier2Driver'] ?? '').toString());
    final t2Adm =
        TextEditingController(text: (cfg['b2bTier2Admin'] ?? '').toString());

    final t3Tot =
        TextEditingController(text: (cfg['b2bTier3Total'] ?? '').toString());
    final t3Drv =
        TextEditingController(text: (cfg['b2bTier3Driver'] ?? '').toString());
    final t3Adm =
        TextEditingController(text: (cfg['b2bTier3Admin'] ?? '').toString());

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تسعيرة B2B (3 شرائح بالمسافة)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'الشريحة 1 (قريبة):',
                  style: TextStyle(fontWeight: FontWeight.bold, color: kPrimary),
                ),
                TextField(
                  controller: t1Km,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'أقصى مسافة (كم)'),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: t1Tot,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المتجر'),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        controller: t1Drv,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المندوب'),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        controller: t1Adm,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المدير'),
                      ),
                    ),
                  ],
                ),
                const Divider(),
                const Text(
                  'الشريحة 2 (متوسطة):',
                  style: TextStyle(fontWeight: FontWeight.bold, color: kPrimary),
                ),
                TextField(
                  controller: t2Km,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'أقصى مسافة (كم)'),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: t2Tot,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المتجر'),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        controller: t2Drv,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المندوب'),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        controller: t2Adm,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المدير'),
                      ),
                    ),
                  ],
                ),
                const Divider(),
                const Text(
                  'الشريحة 3 (بعيدة - أعلى من الشريحة 2):',
                  style: TextStyle(fontWeight: FontWeight.bold, color: kPrimary),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: t3Tot,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المتجر'),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        controller: t3Drv,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المندوب'),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        controller: t3Adm,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المدير'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimary,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                await FirebaseFirestore.instance
                    .collection('app_config')
                    .doc('master')
                    .set({
                  'b2bTier1MaxKm': double.tryParse(t1Km.text) ?? 3,
                  'b2bTier1Total': double.tryParse(t1Tot.text) ?? 0,
                  'b2bTier1Driver': double.tryParse(t1Drv.text) ?? 0,
                  'b2bTier1Admin': double.tryParse(t1Adm.text) ?? 0,
                  'b2bTier2MaxKm': double.tryParse(t2Km.text) ?? 6,
                  'b2bTier2Total': double.tryParse(t2Tot.text) ?? 0,
                  'b2bTier2Driver': double.tryParse(t2Drv.text) ?? 0,
                  'b2bTier2Admin': double.tryParse(t2Adm.text) ?? 0,
                  'b2bTier3Total': double.tryParse(t3Tot.text) ?? 0,
                  'b2bTier3Driver': double.tryParse(t3Drv.text) ?? 0,
                  'b2bTier3Admin': double.tryParse(t3Adm.text) ?? 0,
                }, SetOptions(merge: true));
                if (ctx.mounted) Navigator.pop(ctx);
                _snack('تم حفظ شرائح تسعير B2B بنجاح');
              },
              child: const Text('حفظ الأسعار'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editMasterSettingsDialog(Map<String, dynamic> cfg) async {
    final baseCtrl =
        TextEditingController(text: (cfg['normalBaseFare'] ?? 20).toString());
    final perKmCtrl =
        TextEditingController(text: (cfg['normalPerKm'] ?? 3).toString());
    final bonusTargetCtrl = TextEditingController(
        text: (cfg['dailyBonusTarget'] ?? 15).toString());
    final bonusAmtCtrl = TextEditingController(
        text: (cfg['dailyBonusAmount'] ?? 50).toString());
    final commCtrl = TextEditingController(
        text: (cfg['adminCommissionPercent'] ?? 15).toString());
    final maxDebtCtrl =
        TextEditingController(text: (cfg['maxDriverDebt'] ?? 100).toString());
    final vCashCtrl = TextEditingController(
        text: (cfg['vodafoneCashNumber'] ?? '01108575627').toString());
    final instaCtrl =
        TextEditingController(text: (cfg['instaPayAccount'] ?? '').toString());
    final waCtrl = TextEditingController(
        text: (cfg['supportWhatsapp'] ?? '01275232580').toString());

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تعديل إعدادات المنظومة'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: baseCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'فتح عداد الطلبات (ج)'),
                ),
                TextField(
                  controller: perKmCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'سعر الكيلو الإضافي (ج)'),
                ),
                TextField(
                  controller: bonusTargetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'عدد رحلات التارجت اليومي'),
                ),
                TextField(
                  controller: bonusAmtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'قيمة البونص اليومي (ج)'),
                ),
                TextField(
                  controller: commCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'نسبة عمولة الإدارة (%)'),
                ),
                TextField(
                  controller: maxDebtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'الحد الأقصى للمديونية (ج)'),
                ),
                TextField(
                  controller: vCashCtrl,
                  decoration: const InputDecoration(labelText: 'رقم فودافون كاش / المحفظة'),
                ),
                TextField(
                  controller: instaCtrl,
                  decoration: const InputDecoration(labelText: 'حساب إنستاباي'),
                ),
                TextField(
                  controller: waCtrl,
                  decoration: const InputDecoration(labelText: 'رقم واتساب الدعم'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimary,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                await FirebaseFirestore.instance
                    .collection('app_config')
                    .doc('master')
                    .set({
                  'normalBaseFare': double.tryParse(baseCtrl.text) ?? 20,
                  'normalPerKm': double.tryParse(perKmCtrl.text) ?? 3,
                  'dailyBonusTarget': int.tryParse(bonusTargetCtrl.text) ?? 15,
                  'dailyBonusAmount': double.tryParse(bonusAmtCtrl.text) ?? 50,
                  'adminCommissionPercent': double.tryParse(commCtrl.text) ?? 15,
                  'maxDriverDebt': double.tryParse(maxDebtCtrl.text) ?? 100,
                  'vodafoneCashNumber': vCashCtrl.text.trim(),
                  'instaPayAccount': instaCtrl.text.trim(),
                  'supportWhatsapp': waCtrl.text.trim(),
                }, SetOptions(merge: true));
                if (ctx.mounted) Navigator.pop(ctx);
                _snack('تم حفظ التعديلات وتطبيقها على كل التطبيقات فوراً');
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addCustomCategoryDialog() async {
    final nameCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إضافة قسم جديد للعملاء'),
          content: TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(labelText: 'اسم القسم (مثلاً: مخابز)'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimary,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final n = nameCtrl.text.trim();
                if (n.isEmpty) return;
                await FirebaseFirestore.instance
                    .collection('custom_categories')
                    .add({
                  'name': n,
                  'isActive': true,
                  'createdAt': FieldValue.serverTimestamp(),
                });
                if (ctx.mounted) Navigator.pop(ctx);
                _snack('تم إضافة القسم الجديد بنجاح');
              },
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== التبويب 5: الدعم الفني والعملاء ====================
  Widget _buildSupportAndClientsTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Text(
          'محادثات الدعم الفني مع الكباتن:',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: kPrimary,
          ),
        ),
        const SizedBox(height: 8),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('drivers').snapshots(),
          builder: (context, snap) {
            final docs = snap.data?.docs ?? [];
            return Column(
              children: docs.map((d) {
                final m = d.data() as Map<String, dynamic>;
                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: kPrimary,
                      child: Icon(Icons.two_wheeler, color: Colors.white),
                    ),
                    title: Text(m['name'] ?? d.id),
                    subtitle: Text(d.id),
                    trailing: const Icon(Icons.chat, color: kPrimary),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AdminChatScreen(
                            chatDocPath: 'driver_support/${d.id}/messages',
                            title: 'دعم الكابتن: ${m['name'] ?? d.id}',
                          ),
                        ),
                      );
                    },
                  ),
                );
              }).toList(),
            );
          },
        ),
        const Divider(height: 24),
        const Text(
          'العملاء المسجلون ومحادثات الدعم:',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: kPrimary,
          ),
        ),
        const SizedBox(height: 8),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('clients').snapshots(),
          builder: (context, snap) {
            final docs = snap.data?.docs ?? [];
            return Column(
              children: docs.map((d) {
                final m = d.data() as Map<String, dynamic>;
                final bool blocked = m['isBlocked'] == true;
                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: kAccent,
                      child: Icon(Icons.person, color: Colors.white),
                    ),
                    title: Text('${m['name'] ?? 'عميل'} (${d.id})'),
                    subtitle: Text('النقاط: ${m['points'] ?? 0}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chat, color: kPrimary),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => AdminChatScreen(
                                  chatDocPath: 'client_support/${d.id}/messages',
                                  title: 'دعم العميل: ${m['name'] ?? d.id}',
                                ),
                              ),
                            );
                          },
                        ),
                        IconButton(
                          icon: Icon(
                            blocked ? Icons.check_circle : Icons.block,
                            color: blocked ? Colors.green : Colors.red,
                          ),
                          onPressed: () =>
                              d.reference.update({'isBlocked': !blocked}),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
  bool _matchesSelectedGov(String? zoneOrGov) {
    if (_selectedGov == 'الكل (جمهورية مصر العربية)') return true;
    final val = (zoneOrGov ?? '').trim();
    return val.contains(_selectedGov);
  }

  // ==================== التبويب 1: العمليات الحية والتقارير ====================
  Widget _buildOperationsTab() {
    if (!_hasPerm('operations')) {
      return const Center(
        child: Text(
          'عذراً، ليس لديك صلاحية متابعة العمليات الحية',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
        ),
      );
    }

    return RefreshIndicator(
      color: kPrimary,
      onRefresh: () async => setState(() {}),
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .orderBy('createdAt', descending: true)
            .limit(80)
            .snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(
                child: CircularProgressIndicator(color: kPrimary));
          }
          final docs = snap.data!.docs.where((d) {
            final m = d.data() as Map<String, dynamic>;
            if (_selectedGov == 'الكل (جمهورية مصر العربية)') return true;
            return _matchesSelectedGov(
                '${m['zone'] ?? ''} ${m['pickupAddress'] ?? ''} ${m['dropoffAddress'] ?? ''}');
          }).toList();

          int activeCount = 0;
          int completedCount = 0;
          double totalVolume = 0;
          double adminProfit = 0;

          for (final d in docs) {
            final m = d.data() as Map<String, dynamic>;
            final st = (m['status'] ?? '').toString();
            if (st == 'completed') {
              completedCount++;
              totalVolume +=
                  ((m['totalPrice'] ?? m['deliveryFee'] ?? 0) as num)
                      .toDouble();
              adminProfit += ((m['adminCommission'] ?? 0) as num).toDouble();
            } else if (st != 'cancelled') {
              activeCount++;
            }
          }

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(14),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [kPrimary, kAccent]),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Text(
                      'ملخص التشغيل والخزنة ($_selectedGov)',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _statBox('نشطة الآن', '$activeCount'),
                        _statBox('مكتملة', '$completedCount'),
                        _statBox('الإجمالي', '${totalVolume.toInt()} ج'),
                        _statBox('ربح الإدارة', '${adminProfit.toInt()} ج'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'متابعة الطلبات لحظة بلحظة:',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: kPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ...docs.map((doc) {
                final o = doc.data() as Map<String, dynamic>;
                final st = (o['status'] ?? 'pending').toString();
                return Card(
                  color: st == 'cancelled' ? Colors.red.shade50 : Colors.white,
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${o['categoryName'] ?? 'طلب'} - ${o['totalPrice'] ?? o['deliveryFee'] ?? 0} ج',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: kPrimary,
                                ),
                              ),
                            ),
                            Chip(
                              label: Text(st,
                                  style: const TextStyle(fontSize: 11)),
                            ),
                          ],
                        ),
                        Text(
                            'العميل: ${o['clientName'] ?? ''} (${o['clientPhone'] ?? ''})'),
                        if ((o['storeName'] ?? '').toString().isNotEmpty)
                          Text(
                            'المتجر B2B: ${o['storeName']}',
                            style: const TextStyle(
                              color: Colors.blue,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        Text('الكابتن: ${o['driverName'] ?? 'لم يُقبل بعد'}'),
                        Text('من: ${o['pickupAddress'] ?? ''}'),
                        Text('إلى: ${o['dropoffAddress'] ?? ''}'),
                        if (st != 'completed' && st != 'cancelled') ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue.shade800,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () =>
                                    _assignDriverManuallyDialog(doc.id),
                                child: const Text('تعيين / نقل كابتن'),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.red,
                                ),
                                onPressed: () async {
                                  await doc.reference.update({
                                    'status': 'cancelled',
                                    'cancelledBy': 'admin',
                                  });
                                  await _logSupervisorAction('ordersHandled');
                                  _snack('تم إلغاء الطلب من الإدارة');
                                },
                                child: const Text('إلغاء الطلب'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }

  Widget _statBox(String label, String val) {
    return Column(
      children: [
        Text(
          val,
          style: const TextStyle(
            color: Colors.amber,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }

  Future<void> _assignDriverManuallyDialog(String orderId) async {
    final driversSnap = await FirebaseFirestore.instance
        .collection('drivers')
        .where('isApproved', isEqualTo: true)
        .get();
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('اختر كابتن لتعيين / نقل الطلب له'),
          content: SizedBox(
            width: double.maxFinite,
            height: 300,
            child: ListView(
              children: driversSnap.docs.map((d) {
                final m = d.data();
                return ListTile(
                  title: Text(m['name'] ?? ''),
                  subtitle: Text(
                    '${_specialtyLabel((m['specialty'] ?? 'normal').toString())} - ${m['zone'] ?? 'عام'} - ${m['phone'] ?? ''}',
                  ),
                  onTap: () async {
                    await FirebaseFirestore.instance
                        .collection('orders')
                        .doc(orderId)
                        .update({
                      'status': 'accepted',
                      'driverId': d.id,
                      'driverName': m['name'] ?? '',
                      'driverPhone': m['phone'] ?? '',
                      'driverPlate': m['plateNumber'] ?? '',
                    });
                    await _logSupervisorAction('ordersHandled');
                    if (ctx.mounted) Navigator.pop(ctx);
                    _snack('تم تعيين الطلب للكابتن ${m['name']}');
                  },
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  // ==================== التبويب 2: إدارة الكباتن وحد المديونية الفردي واعتماد الإيصالات ====================
  Widget _buildDriversManagementTab() {
    if (!_hasPerm('drivers')) {
      return const Center(
        child: Text(
          'عذراً، ليس لديك صلاحية إدارة الكباتن',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
        ),
      );
    }

    return RefreshIndicator(
      color: kPrimary,
      onRefresh: () async => setState(() {}),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        children: [
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.person_add),
              label: const Text(
                'إضافة مندوب / كابتن جديد يدوياً',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              onPressed: _addDriverManuallyDialog,
            ),
          ),
          const SizedBox(height: 12),

          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('debt_payments')
                .where('status', isEqualTo: 'pending')
                .snapshots(),
            builder: (context, paySnap) {
              final pays = paySnap.data?.docs ?? [];
              if (pays.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.blue.shade700),
                    ),
                    child: Text(
                      'إيصالات سداد مديونية مرفوعة (${pays.length}) - يرجى الاعتماد:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...pays.map((p) {
                    final m = p.data() as Map<String, dynamic>;
                    final b64 = (m['receiptBase64'] ?? '').toString();
                    return Card(
                      color: Colors.blue.shade50,
                      elevation: 3,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'الكابتن: ${m['driverName']} (${m['driverId']}) | المبلغ: ${m['debtAmount']} ج',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            if (b64.isNotEmpty)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.memory(
                                    base64Decode(b64),
                                    height: 180,
                                    width: double.infinity,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green.shade700,
                                      foregroundColor: Colors.white,
                                    ),
                                    icon: const Icon(Icons.check_circle),
                                    label: const Text(
                                      'اعتماد وتصفير المديونية',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                    onPressed: () async {
                                      await FirebaseFirestore.instance
                                          .collection('drivers')
                                          .doc(m['driverId'])
                                          .update({'debtBalance': 0.0});
                                      await p.reference
                                          .update({'status': 'approved'});
                                      await _logSupervisorAction(
                                          'driversApproved');
                                      _snack(
                                          'تم اعتماد الإيصال وتصفير مديونية الكابتن بنجاح');
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red,
                                  ),
                                  onPressed: () async {
                                    await p.reference
                                        .update({'status': 'rejected'});
                                    _snack('تم رفض الإيصال');
                                  },
                                  child: const Text('رفض'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const Divider(height: 20),
                ],
              );
            },
          ),

          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('specialty_requests')
                .where('status', isEqualTo: 'pending')
                .snapshots(),
            builder: (context, reqSnap) {
              final reqs = reqSnap.data?.docs ?? [];
              if (reqs.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'طلبات تغيير التخصص من الكباتن:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.deepOrange,
                    ),
                  ),
                  ...reqs.map((r) {
                    final m = r.data() as Map<String, dynamic>;
                    return Card(
                      color: Colors.amber.shade50,
                      child: ListTile(
                        title:
                            Text('${m['driverName'] ?? ''} (${m['driverId']})'),
                        subtitle: Text(
                          'يرغب في التحويل إلى: ${_specialtyLabel((m['requestedSpecialty'] ?? 'normal').toString())}',
                        ),
                        trailing: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () async {
                            await FirebaseFirestore.instance
                                .collection('drivers')
                                .doc(m['driverId'])
                                .update({
                              'specialty': m['requestedSpecialty'],
                            });
                            await r.reference.update({'status': 'approved'});
                            _snack('تم تغيير تخصص الكابتن فوراً');
                          },
                          child: const Text('موافقة'),
                        ),
                      ),
                    );
                  }),
                  const Divider(),
                ],
              );
            },
          ),

          StreamBuilder<QuerySnapshot>(
            stream:
                FirebaseFirestore.instance.collection('drivers').snapshots(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: kPrimary),
                );
              }
              final drivers = snap.data!.docs.where((doc) {
                final d = doc.data() as Map<String, dynamic>;
                return _matchesSelectedGov(
                    '${d['governorate'] ?? ''} ${d['zone'] ?? ''}');
              }).toList();

              return Column(
                children: drivers.map((doc) {
                  final d = doc.data() as Map<String, dynamic>;
                  final bool approved = d['isApproved'] == true;
                  final bool blocked = d['isBlocked'] == true;
                  final bool online = d['isOnline'] == true;
                  final num customLimit =
                      (d['customMaxDebt'] ?? 0) as num;

                  return Card(
                    color: approved ? Colors.white : Colors.amber.shade50,
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.circle,
                                size: 12,
                                color: online ? Colors.green : Colors.grey,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${d['name'] ?? ''} (${doc.id})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: kPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            'التخصص: ${_specialtyLabel((d['specialty'] ?? 'normal').toString())} | المحافظة: ${d['governorate'] ?? 'غير محدد'} | الزون: ${d['zone'] ?? 'عام'}',
                          ),
                          if ((d['assignedStoreName'] ?? '')
                              .toString()
                              .isNotEmpty)
                            Text(
                              'مخصص لمتجر B2B: ${d['assignedStoreName']}',
                              style: const TextStyle(
                                color: Colors.blue,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          Text(
                            'المديونية: ${((d['debtBalance'] ?? 0) as num).toStringAsFixed(1)} ج | الحد الخاص: ${customLimit > 0 ? '${customLimit.toInt()} ج' : 'الحد العام'} | الرحلات: ${d['completedOrders'] ?? 0}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: approved
                                      ? Colors.blue.shade800
                                      : Colors.green.shade700,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => _editDriverDialog(doc.id, d),
                                child: Text(approved
                                    ? 'تعديل الزون / المديونية / B2B'
                                    : 'مراجعة المستندات وتفعيل'),
                              ),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor:
                                      blocked ? Colors.green : Colors.red,
                                ),
                                onPressed: () async {
                                  await doc.reference
                                      .update({'isBlocked': !blocked});
                                  _snack(blocked
                                      ? 'تم فك الحظر عن الكابتن'
                                      : 'تم إيقاف حساب الكابتن فوراً');
                                },
                                child:
                                    Text(blocked ? 'فك الحظر' : 'إيقاف الحساب'),
                              ),
                              OutlinedButton(
                                onPressed: () async {
                                  await doc.reference
                                      .update({'debtBalance': 0.0});
                                  _snack('تم تصفير المديونية');
                                },
                                child: const Text('تصفير المديونية'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _addDriverManuallyDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final nidCtrl = TextEditingController();
    final zoneCtrl = TextEditingController(text: 'عام');
    final maxDebtCtrl = TextEditingController(text: '0');
    String gov = 'القاهرة';
    String gender = 'male';
    String veh = 'bike';
    String spec = 'normal';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إضافة مندوب / كابتن جديد يدوياً'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'الاسم الرباعي'),
                  ),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    maxLength: 11,
                    decoration: const InputDecoration(labelText: 'رقم الهاتف'),
                  ),
                  TextField(
                    controller: passCtrl,
                    decoration: const InputDecoration(labelText: 'كلمة المرور'),
                  ),
                  TextField(
                    controller: nidCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 14,
                    decoration: const InputDecoration(labelText: 'الرقم القومي'),
                  ),
                  DropdownButtonFormField<String>(
                    value: gov,
                    decoration: const InputDecoration(labelText: 'المحافظة'),
                    items: kEgyptGovernorates
                        .skip(1)
                        .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                        .toList(),
                    onChanged: (v) => setSt(() => gov = v!),
                  ),
                  TextField(
                    controller: zoneCtrl,
                    decoration: const InputDecoration(labelText: 'الزون / المنطقة'),
                  ),
                  TextField(
                    controller: maxDebtCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'حد المديونية الخاص بالكابتن (0 = الحد العام)',
                    ),
                  ),
                  DropdownButtonFormField<String>(
                    value: gender,
                    decoration: const InputDecoration(labelText: 'النوع'),
                    items: const [
                      DropdownMenuItem(value: 'male', child: Text('ذكر')),
                      DropdownMenuItem(value: 'female', child: Text('أنثى')),
                    ],
                    onChanged: (v) => setSt(() => gender = v!),
                  ),
                  DropdownButtonFormField<String>(
                    value: veh,
                    decoration: const InputDecoration(labelText: 'المركبة'),
                    items: const [
                      DropdownMenuItem(value: 'bike', child: Text('موتوسيكل')),
                      DropdownMenuItem(value: 'car', child: Text('سيارة')),
                      DropdownMenuItem(value: 'tricycle', child: Text('تروسيكل')),
                      DropdownMenuItem(value: 'truck', child: Text('ربع نقل')),
                    ],
                    onChanged: (v) => setSt(() => veh = v!),
                  ),
                  DropdownButtonFormField<String>(
                    value: spec,
                    decoration: const InputDecoration(labelText: 'التخصص'),
                    items: const [
                      DropdownMenuItem(value: 'normal', child: Text('توصيل طلبات')),
                      DropdownMenuItem(value: 'ride', child: Text('وصلني مشوار')),
                      DropdownMenuItem(value: 'banota', child: Text('مشوار بنوتة')),
                      DropdownMenuItem(value: 'shipping', child: Text('اشحن أي حاجة')),
                    ],
                    onChanged: (v) => setSt(() => spec = v!),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  final ph = phoneCtrl.text.trim();
                  final pw = passCtrl.text.trim();
                  if (ph.length < 11 || pw.length < 6) return;
                  final hash = sha256
                      .convert(utf8.encode('ASMAA_DRV_SALT_$pw'))
                      .toString();
                  await FirebaseFirestore.instance
                      .collection('drivers')
                      .doc(ph)
                      .set({
                    'driverId': ph,
                    'name': nameCtrl.text.trim(),
                    'phone': ph,
                    'nationalId': nidCtrl.text.trim(),
                    'passwordHash': hash,
                    'governorate': gov,
                    'gender': gender,
                    'vehicleType': veh,
                    'specialty': spec,
                    'zone': zoneCtrl.text.trim(),
                    'customMaxDebt': double.tryParse(maxDebtCtrl.text) ?? 0,
                    'referralCode': 'CAP${ph.substring(ph.length - 4)}',
                    'isApproved': true,
                    'isOnline': false,
                    'isOnBreak': false,
                    'isBlocked': false,
                    'debtBalance': 0.0,
                    'cashInHand': 500.0,
                    'completedOrders': 0,
                    'createdAt': FieldValue.serverTimestamp(),
                  });
                  if (ctx.mounted) Navigator.pop(ctx);
                  _snack('تم إضافة وتفعيل الكابتن بنجاح');
                },
                child: const Text('حفظ وتفعيل'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editDriverDialog(
    String driverId,
    Map<String, dynamic> d,
  ) async {
    final zoneCtrl =
        TextEditingController(text: (d['zone'] ?? 'عام').toString());
    final customDebtCtrl = TextEditingController(
        text: (d['customMaxDebt'] ?? 0).toString());
    String gov = kEgyptGovernorates.contains(d['governorate'])
        ? d['governorate']
        : 'القاهرة';
    String spec = (d['specialty'] ?? 'normal').toString();
    String assignedStoreId = (d['assignedStoreId'] ?? '').toString();
    String assignedStoreName = (d['assignedStoreName'] ?? '').toString();

    final storesSnap =
        await FirebaseFirestore.instance.collection('stores').get();
    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text('إدارة الكابتن: ${d['name'] ?? ''}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if ((d['idFrontBase64'] ?? '').toString().isNotEmpty) ...[
                    const Text('البطاقة وش:'),
                    Image.memory(
                      base64Decode(d['idFrontBase64']),
                      height: 110,
                    ),
                  ],
                  if ((d['idBackBase64'] ?? '').toString().isNotEmpty) ...[
                    const Text('البطاقة ضهر:'),
                    Image.memory(
                      base64Decode(d['idBackBase64']),
                      height: 110,
                    ),
                  ],
                  if ((d['vehicleLicenseBase64'] ?? '').toString().isNotEmpty) ...[
                    const Text('رخصة المركبة:'),
                    Image.memory(
                      base64Decode(d['vehicleLicenseBase64']),
                      height: 110,
                    ),
                  ],
                  if ((d['drivingLicenseBase64'] ?? '').toString().isNotEmpty) ...[
                    const Text('رخصة القيادة:'),
                    Image.memory(
                      base64Decode(d['drivingLicenseBase64']),
                      height: 110,
                    ),
                  ],
                  DropdownButtonFormField<String>(
                    value: gov,
                    decoration: const InputDecoration(labelText: 'المحافظة'),
                    items: kEgyptGovernorates
                        .skip(1)
                        .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                        .toList(),
                    onChanged: (v) => setSt(() => gov = v!),
                  ),
                  TextField(
                    controller: zoneCtrl,
                    decoration: const InputDecoration(labelText: 'الزون / المنطقة'),
                  ),
                  TextField(
                    controller: customDebtCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText:
                          'حد المديونية الخاص لهذا الكابتن (مثلاً 100 أو 10000000)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: spec,
                    decoration: const InputDecoration(labelText: 'التخصص'),
                    items: const [
                      DropdownMenuItem(value: 'normal', child: Text('توصيل طلبات')),
                      DropdownMenuItem(value: 'ride', child: Text('وصلني مشوار')),
                      DropdownMenuItem(value: 'banota', child: Text('مشوار بنوتة')),
                      DropdownMenuItem(value: 'shipping', child: Text('اشحن أي حاجة')),
                    ],
                    onChanged: (v) => setSt(() => spec = v!),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: storesSnap.docs.any((s) => s.id == assignedStoreId)
                        ? assignedStoreId
                        : '',
                    decoration: const InputDecoration(
                      labelText: 'تخصيص لمتجر / صيدلية B2B (اختياري)',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('مندوب عام (غير مخصص لمتجر)'),
                      ),
                      ...storesSnap.docs.map((s) {
                        return DropdownMenuItem(
                          value: s.id,
                          child: Text(s['name'] ?? s.id),
                        );
                      }),
                    ],
                    onChanged: (v) {
                      setSt(() {
                        assignedStoreId = v ?? '';
                        if (assignedStoreId.isEmpty) {
                          assignedStoreName = '';
                        } else {
                          final found = storesSnap.docs
                              .firstWhere((s) => s.id == assignedStoreId);
                          assignedStoreName = (found['name'] ?? '').toString();
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  await FirebaseFirestore.instance
                      .collection('drivers')
                      .doc(driverId)
                      .update({
                    'isApproved': true,
                    'governorate': gov,
                    'zone': zoneCtrl.text.trim(),
                    'customMaxDebt': double.tryParse(customDebtCtrl.text) ?? 0,
                    'specialty': spec,
                    'assignedStoreId': assignedStoreId,
                    'assignedStoreName': assignedStoreName,
                  });
                  await _logSupervisorAction('driversApproved');
                  if (ctx.mounted) Navigator.pop(ctx);
                  _snack('تم حفظ التعديلات واعتماد الكابتن فوراً');
                },
                child: const Text('اعتماد وحفظ التغييرات'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== التبويب 3: متاجر B2B (تسعيرة خاصة لكل متجر + كشف حسابه) ====================
  Widget _buildStoresB2BTab() {
    if (!_hasPerm('stores')) {
      return const Center(
        child: Text(
          'عذراً، ليس لديك صلاحية إدارة متاجر B2B',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
        ),
      );
    }

    return RefreshIndicator(
      color: kPrimary,
      onRefresh: () async => setState(() {}),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        children: [
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.add_business),
              label: const Text(
                'إضافة متجر / مطعم / صيدلية B2B جديدة',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              onPressed: _addStoreB2BDialog,
            ),
          ),
          const SizedBox(height: 12),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('stores').snapshots(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: kPrimary),
                );
              }
              final stores = snap.data!.docs.where((doc) {
                final s = doc.data() as Map<String, dynamic>;
                return _matchesSelectedGov(
                    '${s['governorate'] ?? ''} ${s['address'] ?? ''}');
              }).toList();

              return Column(
                children: stores.map((doc) {
                  final s = doc.data() as Map<String, dynamic>;
                  final bool active = s['isActive'] != false;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${s['name'] ?? ''} (${s['category'] ?? ''})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: kPrimary,
                                  ),
                                ),
                              ),
                              Switch(
                                value: active,
                                activeColor: Colors.green,
                                onChanged: (v) =>
                                    doc.reference.update({'isActive': v}),
                              ),
                            ],
                          ),
                          Text(
                            'المحافظة: ${s['governorate'] ?? 'غير محدد'} | الهاتف: ${s['phone'] ?? ''}',
                          ),
                          Text('العنوان: ${s['address'] ?? ''}'),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: kPrimary,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.price_change, size: 18),
                                label: const Text('تسعيرة خاصة لهذا المتجر'),
                                onPressed: () =>
                                    _editStoreCustomPricingDialog(doc.id, s),
                              ),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue.shade800,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.receipt_long, size: 18),
                                label: const Text('كشف الحساب والرحلات'),
                                onPressed: () => _showStoreStatementDialog(
                                    doc.id, s['name'] ?? ''),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _addStoreB2BDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final latCtrl = TextEditingController(text: '30.0444');
    final lngCtrl = TextEditingController(text: '31.2357');
    String gov = 'القاهرة';
    String cat = 'مطاعم';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إضافة متجر / صيدلية B2B جديدة'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration:
                        const InputDecoration(labelText: 'اسم المتجر / الصيدلية'),
                  ),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    maxLength: 11,
                    decoration:
                        const InputDecoration(labelText: 'رقم هاتف الدخول'),
                  ),
                  TextField(
                    controller: passCtrl,
                    decoration: const InputDecoration(labelText: 'كلمة المرور'),
                  ),
                  DropdownButtonFormField<String>(
                    value: gov,
                    decoration: const InputDecoration(labelText: 'المحافظة'),
                    items: kEgyptGovernorates
                        .skip(1)
                        .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                        .toList(),
                    onChanged: (v) => setSt(() => gov = v!),
                  ),
                  TextField(
                    controller: addrCtrl,
                    decoration:
                        const InputDecoration(labelText: 'العنوان بالتفصيل'),
                  ),
                  DropdownButtonFormField<String>(
                    value: cat,
                    decoration: const InputDecoration(labelText: 'القسم'),
                    items: const [
                      DropdownMenuItem(value: 'مطاعم', child: Text('مطاعم')),
                      DropdownMenuItem(value: 'صيدليات', child: Text('صيدليات')),
                      DropdownMenuItem(
                          value: 'سوبرماركت', child: Text('سوبرماركت')),
                      DropdownMenuItem(value: 'أخرى', child: Text('أخرى')),
                    ],
                    onChanged: (v) => setSt(() => cat = v!),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: latCtrl,
                          decoration:
                              const InputDecoration(labelText: 'خط العرض Lat'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: lngCtrl,
                          decoration:
                              const InputDecoration(labelText: 'خط الطول Lng'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  final ph = phoneCtrl.text.trim();
                  if (ph.length < 11 || nameCtrl.text.trim().isEmpty) return;
                  await FirebaseFirestore.instance
                      .collection('stores')
                      .doc(ph)
                      .set({
                    'name': nameCtrl.text.trim(),
                    'phone': ph,
                    'password': passCtrl.text.trim(),
                    'governorate': gov,
                    'address': addrCtrl.text.trim(),
                    'category': cat,
                    'lat': double.tryParse(latCtrl.text.trim()) ?? 30.0444,
                    'lng': double.tryParse(lngCtrl.text.trim()) ?? 31.2357,
                    'isActive': true,
                    'createdAt': FieldValue.serverTimestamp(),
                  });
                  if (ctx.mounted) Navigator.pop(ctx);
                  _snack('تم إضافة المتجر B2B بنجاح');
                },
                child: const Text('حفظ المتجر'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// تسعيرة خاصة لكل متجر B2B على حدة (3 شرائح بالمسافة)
  Future<void> _editStoreCustomPricingDialog(
    String storeId,
    Map<String, dynamic> s,
  ) async {
    final t1Km =
        TextEditingController(text: (s['b2bTier1MaxKm'] ?? '3').toString());
    final t1Tot =
        TextEditingController(text: (s['b2bTier1Total'] ?? '').toString());
    final t1Drv =
        TextEditingController(text: (s['b2bTier1Driver'] ?? '').toString());
    final t1Adm =
        TextEditingController(text: (s['b2bTier1Admin'] ?? '').toString());

    final t2Km =
        TextEditingController(text: (s['b2bTier2MaxKm'] ?? '6').toString());
    final t2Tot =
        TextEditingController(text: (s['b2bTier2Total'] ?? '').toString());
    final t2Drv =
        TextEditingController(text: (s['b2bTier2Driver'] ?? '').toString());
    final t2Adm =
        TextEditingController(text: (s['b2bTier2Admin'] ?? '').toString());

    final t3Tot =
        TextEditingController(text: (s['b2bTier3Total'] ?? '').toString());
    final t3Drv =
        TextEditingController(text: (s['b2bTier3Driver'] ?? '').toString());
    final t3Adm =
        TextEditingController(text: (s['b2bTier3Admin'] ?? '').toString());

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('تسعيرة خاصة: ${s['name'] ?? ''}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'الشريحة 1 (قريبة):',
                  style: TextStyle(fontWeight: FontWeight.bold, color: kPrimary),
                ),
                TextField(
                  controller: t1Km,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'أقصى مسافة (كم)'),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: t1Tot,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المتجر'),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        controller: t1Drv,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المندوب'),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        controller: t1Adm,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المدير'),
                      ),
                    ),
                  ],
                ),
                const Divider(),
                const Text(
                  'الشريحة 2 (متوسطة):',
                  style: TextStyle(fontWeight: FontWeight.bold, color: kPrimary),
                ),
                TextField(
                  controller: t2Km,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'أقصى مسافة (كم)'),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: t2Tot,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المتجر'),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        controller: t2Drv,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المندوب'),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        controller: t2Adm,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المدير'),
                      ),
                    ),
                  ],
                ),
                const Divider(),
                const Text(
                  'الشريحة 3 (بعيدة - أعلى من الشريحة 2):',
                  style: TextStyle(fontWeight: FontWeight.bold, color: kPrimary),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: t3Tot,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المتجر'),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        controller: t3Drv,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المندوب'),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        controller: t3Adm,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المدير'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimary,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                await FirebaseFirestore.instance
                    .collection('stores')
                    .doc(storeId)
                    .set({
                  'b2bTier1MaxKm': double.tryParse(t1Km.text) ?? 3,
                  'b2bTier1Total': double.tryParse(t1Tot.text) ?? 0,
                  'b2bTier1Driver': double.tryParse(t1Drv.text) ?? 0,
                  'b2bTier1Admin': double.tryParse(t1Adm.text) ?? 0,
                  'b2bTier2MaxKm': double.tryParse(t2Km.text) ?? 6,
                  'b2bTier2Total': double.tryParse(t2Tot.text) ?? 0,
                  'b2bTier2Driver': double.tryParse(t2Drv.text) ?? 0,
                  'b2bTier2Admin': double.tryParse(t2Adm.text) ?? 0,
                  'b2bTier3Total': double.tryParse(t3Tot.text) ?? 0,
                  'b2bTier3Driver': double.tryParse(t3Drv.text) ?? 0,
                  'b2bTier3Admin': double.tryParse(t3Adm.text) ?? 0,
                }, SetOptions(merge: true));
                if (ctx.mounted) Navigator.pop(ctx);
                _snack('تم حفظ التسعيرة الخاصة للمتجر بنجاح');
              },
              child: const Text('حفظ الأسعار'),
            ),
          ],
        ),
      ),
    );
  }
  Future<void> _showStoreStatementDialog(
    String storeId,
    String storeName,
  ) async {
    final ordersSnap = await FirebaseFirestore.instance
        .collection('orders')
        .where('storeId', isEqualTo: storeId)
        .get();
    if (!mounted) return;

    final now = DateTime.now();
    int todayTrips = 0;
    double totalStoreFees = 0;
    double totalDriverShare = 0;
    double totalAdminProfit = 0;

    final List<Map<String, dynamic>> rows = [];

    for (final d in ordersSnap.docs) {
      final m = d.data();
      final ts = m['createdAt'] as Timestamp?;
      final dt = ts?.toDate() ?? now;
      final isToday =
          dt.year == now.year && dt.month == now.month && dt.day == now.day;
      if (isToday) todayTrips++;

      final double fee = ((m['deliveryFee'] ?? 0) as num).toDouble();
      final double drv = ((m['driverNetEarning'] ?? fee) as num).toDouble();
      final double adm = ((m['adminCommission'] ?? 0) as num).toDouble();

      if (m['status'] == 'completed') {
        totalStoreFees += fee;
        totalDriverShare += drv;
        totalAdminProfit += adm;
      }

      rows.add({
        'dateStr':
            '${dt.year}/${dt.month}/${dt.day} - ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}',
        'client': m['clientName'] ?? '',
        'driver': m['driverName'] ?? 'غير معين',
        'fee': fee,
        'status': m['status'] ?? '',
      });
    }

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('كشف حساب: $storeName'),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: kCardPink,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'رحلات اليوم: $todayTrips | إجمالي الرحلات: ${rows.length}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'إجمالي التوصيل: ${totalStoreFees.toInt()} ج | نصيب المناديب: ${totalDriverShare.toInt()} ج',
                      ),
                      Text(
                        'صافي عمولة الإدارة: ${totalAdminProfit.toInt()} ج',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: rows.isEmpty
                      ? const Center(child: Text('لا توجد رحلات مسجلة للمتجر'))
                      : ListView.builder(
                          itemCount: rows.length,
                          itemBuilder: (_, i) {
                            final r = rows[i];
                            return ListTile(
                              dense: true,
                              title: Text(
                                '${r['client']} (${r['fee']} ج) - ${r['status']}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                'التاريخ: ${r['dateStr']} | الكابتن: ${r['driver']}',
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== التبويب 4: التسعير والتحكم الكامل ====================
  Widget _buildPricingAndMasterConfigTab() {
    if (!_hasPerm('pricing')) {
      return const Center(
        child: Text(
          'عذراً، ليس لديك صلاحية تعديل التسعير وإعدادات المنظومة',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
        ),
      );
    }

    return RefreshIndicator(
      color: kPrimary,
      onRefresh: () async => setState(() {}),
      child: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('app_config')
            .doc('master')
            .snapshots(),
        builder: (context, snap) {
          final cfg = (snap.data?.data() as Map<String, dynamic>?) ?? {};
          final disabledMap =
              Map<String, dynamic>.from(cfg['disabledServices'] ?? {});

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(14),
            children: [
              Card(
                color: kCardPink,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'تسعيرة كل قسم على حدة (تظهر فوراً للعميل)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: kPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '• توصيل طلبات: فتح ${cfg['normalBaseFare'] ?? 20} ج | الكيلو ${cfg['normalPerKm'] ?? 3} ج',
                      ),
                      Text(
                        '• وصلني مشوار: فتح ${cfg['rideBaseFare'] ?? 25} ج | الكيلو ${cfg['ridePerKm'] ?? 4} ج',
                      ),
                      Text(
                        '• مشوار بنوتة: فتح ${cfg['banotaBaseFare'] ?? 30} ج | الكيلو ${cfg['banotaPerKm'] ?? 5} ج',
                      ),
                      Text(
                        '• اشحن أي حاجة: فتح ${cfg['shippingBaseFare'] ?? 40} ج | الكيلو ${cfg['shippingPerKm'] ?? 6} ج',
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kPrimary,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.price_check),
                        label: const Text('تعديل أسعار الأقسام الـ 4'),
                        onPressed: () => _editServicesPricingDialog(cfg),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'تشغيل أو إيقاف الأقسام عند العملاء:',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: kPrimary,
                        ),
                      ),
                      SwitchListTile(
                        title: const Text('قسم توصيل طلبات'),
                        value: disabledMap['normal'] != true,
                        onChanged: (v) => _toggleServiceState('normal', !v),
                      ),
                      SwitchListTile(
                        title: const Text('قسم وصلني مشوار'),
                        value: disabledMap['ride'] != true,
                        onChanged: (v) => _toggleServiceState('ride', !v),
                      ),
                      SwitchListTile(
                        title: const Text('قسم مشوار بنوتة'),
                        value: disabledMap['banota'] != true,
                        onChanged: (v) => _toggleServiceState('banota', !v),
                      ),
                      SwitchListTile(
                        title: const Text('قسم اشحن أي حاجة'),
                        value: disabledMap['shipping'] != true,
                        onChanged: (v) => _toggleServiceState('shipping', !v),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'إعدادات البونص، الواتساب، النصوص والمديونية',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: kPrimary,
                        ),
                      const SizedBox(height: 6),
                      SwitchListTile(
                        activeColor: Colors.deepOrange,
                        title: const Text('تفعيل حافز وقت الذروة / المطر'),
                        value: cfg['isSurgeActive'] == true,
                        onChanged: (v) => FirebaseFirestore.instance
                            .collection('app_config')
                            .doc('master')
                            .set({'isSurgeActive': v}, SetOptions(merge: true)),
                      ),
                      Text(
                        'واتساب 1: ${cfg['supportWhatsapp'] ?? '01275232580'} | واتساب 2: ${cfg['supportWhatsapp2'] ?? 'غير مضاف'}',
                      ),
                      Text(
                        'محفظة الإدارة: ${cfg['vodafoneCashNumber'] ?? '01108575627'} | الحد العام للمديونية: ${cfg['maxDriverDebt'] ?? 100} ج',
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade800,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.edit_note),
                        label: const Text(
                            'تعديل أرقام الواتساب، حول المنصة، الإرشادات والبونص'),
                        onPressed: () => _editMasterTextsAndNumbersDialog(cfg),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.category),
                label: const Text(
                  'إضافة قسم جديد في تطبيق العميل',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: _addCustomCategoryDialog,
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kCardPink,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    const Text(
                      'QR Code مشاركة منظومة أسماء المصطفى',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: kPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(8),
                      child: QrImageView(
                        data: 'ASMAA_ELMOUSTAFA_APP_OFFICIAL',
                        version: QrVersions.auto,
                        size: 130,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _toggleServiceState(String key, bool disabled) async {
    await FirebaseFirestore.instance.collection('app_config').doc('master').set({
      'disabledServices': {key: disabled}
    }, SetOptions(merge: true));
    _snack(disabled ? 'تم إيقاف القسم عن العملاء' : 'تم تشغيل القسم للعملاء');
  }

  Future<void> _editServicesPricingDialog(Map<String, dynamic> cfg) async {
    final nBase =
        TextEditingController(text: (cfg['normalBaseFare'] ?? 20).toString());
    final nKm =
        TextEditingController(text: (cfg['normalPerKm'] ?? 3).toString());
    final rBase =
        TextEditingController(text: (cfg['rideBaseFare'] ?? 25).toString());
    final rKm =
        TextEditingController(text: (cfg['ridePerKm'] ?? 4).toString());
    final bBase =
        TextEditingController(text: (cfg['banotaBaseFare'] ?? 30).toString());
    final bKm =
        TextEditingController(text: (cfg['banotaPerKm'] ?? 5).toString());
    final sBase =
        TextEditingController(text: (cfg['shippingBaseFare'] ?? 40).toString());
    final sKm =
        TextEditingController(text: (cfg['shippingPerKm'] ?? 6).toString());

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تسعيرة الأقسام الـ 4 المستقلة'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('1. توصيل طلبات:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: nBase,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'فتح العداد'))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: TextField(
                            controller: nKm,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'سعر الكيلو'))),
                  ],
                ),
                const Divider(),
                const Text('2. وصلني مشوار:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: rBase,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'فتح العداد'))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: TextField(
                            controller: rKm,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'سعر الكيلو'))),
                  ],
                ),
                const Divider(),
                const Text('3. مشوار بنوتة:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: bBase,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'فتح العداد'))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: TextField(
                            controller: bKm,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'سعر الكيلو'))),
                  ],
                ),
                const Divider(),
                const Text('4. اشحن أي حاجة:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: sBase,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'فتح العداد'))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: TextField(
                            controller: sKm,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'سعر الكيلو'))),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimary, foregroundColor: Colors.white),
              onPressed: () async {
                await FirebaseFirestore.instance
                    .collection('app_config')
                    .doc('master')
                    .set({
                  'normalBaseFare': double.tryParse(nBase.text) ?? 20,
                  'normalPerKm': double.tryParse(nKm.text) ?? 3,
                  'rideBaseFare': double.tryParse(rBase.text) ?? 25,
                  'ridePerKm': double.tryParse(rKm.text) ?? 4,
                  'banotaBaseFare': double.tryParse(bBase.text) ?? 30,
                  'banotaPerKm': double.tryParse(bKm.text) ?? 5,
                  'shippingBaseFare': double.tryParse(sBase.text) ?? 40,
                  'shippingPerKm': double.tryParse(sKm.text) ?? 6,
                }, SetOptions(merge: true));
                if (ctx.mounted) Navigator.pop(ctx);
                _snack('تم حفظ تسعيرة الأقسام الـ 4 وتطبيقها فوراً');
              },
              child: const Text('حفظ الأسعار'),
            ),
          ],
        ),
      ),
    );
  }
  Future<void> _editMasterTextsAndNumbersDialog(
      Map<String, dynamic> cfg) async {
    final wa1Ctrl = TextEditingController(
        text: (cfg['supportWhatsapp'] ?? '01275232580').toString());
    final wa2Ctrl = TextEditingController(
        text: (cfg['supportWhatsapp2'] ?? '').toString());
    final vCashCtrl = TextEditingController(
        text: (cfg['vodafoneCashNumber'] ?? '01108575627').toString());
    final instaCtrl =
        TextEditingController(text: (cfg['instaPayAccount'] ?? '').toString());
    final maxDebtCtrl =
        TextEditingController(text: (cfg['maxDriverDebt'] ?? 100).toString());
    final commCtrl = TextEditingController(
        text: (cfg['adminCommissionPercent'] ?? 15).toString());
    final bonusTargetCtrl = TextEditingController(
        text: (cfg['dailyBonusTarget'] ?? 15).toString());
    final bonusAmtCtrl = TextEditingController(
        text: (cfg['dailyBonusAmount'] ?? 50).toString());
    final aboutCtrl =
        TextEditingController(text: (cfg['aboutText'] ?? '').toString());
    final clientInstCtrl = TextEditingController(
        text: (cfg['clientInstructionsText'] ?? '').toString());
    final driverInstCtrl = TextEditingController(
        text: (cfg['driverInstructionsText'] ?? '').toString());

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تعديل البيانات والنصوص على كل التطبيقات'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: wa1Ctrl,
                    decoration:
                        const InputDecoration(labelText: 'رقم واتساب الأساسي')),
                TextField(
                    controller: wa2Ctrl,
                    decoration: const InputDecoration(
                        labelText: 'إضافة رقم واتساب ثاني (اختياري)')),
                TextField(
                    controller: vCashCtrl,
                    decoration: const InputDecoration(
                        labelText: 'رقم فودافون كاش / المحفظة')),
                TextField(
                    controller: instaCtrl,
                    decoration:
                        const InputDecoration(labelText: 'حساب إنستاباي')),
                TextField(
                    controller: maxDebtCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'الحد العام للمديونية (ج)')),
                TextField(
                    controller: commCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'نسبة عمولة الإدارة (%)')),
                TextField(
                    controller: bonusTargetCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'تارجت البونص اليومي (رحلات)')),
                TextField(
                    controller: bonusAmtCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'قيمة البونص اليومي (ج)')),
                TextField(
                    controller: aboutCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                        labelText: 'نص قسم (حول أسماء المصطفى) للعميل والكابتن')),
                TextField(
                    controller: clientInstCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                        labelText: 'نص قسم (إرشادات الاستخدام) للعميل')),
                TextField(
                    controller: driverInstCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                        labelText: 'نص قسم (إرشادات العمل) للكابتن')),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimary, foregroundColor: Colors.white),
              onPressed: () async {
                await FirebaseFirestore.instance
                    .collection('app_config')
                    .doc('master')
                    .set({
                  'supportWhatsapp': wa1Ctrl.text.trim(),
                  'supportWhatsapp2': wa2Ctrl.text.trim(),
                  'vodafoneCashNumber': vCashCtrl.text.trim(),
                  'instaPayAccount': instaCtrl.text.trim(),
                  'maxDriverDebt': double.tryParse(maxDebtCtrl.text) ?? 100,
                  'adminCommissionPercent':
                      double.tryParse(commCtrl.text) ?? 15,
                  'dailyBonusTarget': int.tryParse(bonusTargetCtrl.text) ?? 15,
                  'dailyBonusAmount': double.tryParse(bonusAmtCtrl.text) ?? 50,
                  if (aboutCtrl.text.trim().isNotEmpty)
                    'aboutText': aboutCtrl.text.trim(),
                  if (clientInstCtrl.text.trim().isNotEmpty)
                    'clientInstructionsText': clientInstCtrl.text.trim(),
                  if (driverInstCtrl.text.trim().isNotEmpty)
                    'driverInstructionsText': driverInstCtrl.text.trim(),
                }, SetOptions(merge: true));
                if (ctx.mounted) Navigator.pop(ctx);
                _snack('تم تحديث كل البيانات والنصوص على جميع التطبيقات');
              },
              child: const Text('حفظ وتطبيق فوراً'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addCustomCategoryDialog() async {
    final nameCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إضافة قسم جديد للعملاء'),
          content: TextField(
            controller: nameCtrl,
            decoration:
                const InputDecoration(labelText: 'اسم القسم (مثلاً: مخابز)'),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimary, foregroundColor: Colors.white),
              onPressed: () async {
                final n = nameCtrl.text.trim();
                if (n.isEmpty) return;
                await FirebaseFirestore.instance
                    .collection('custom_categories')
                    .add({
                  'name': n,
                  'isActive': true,
                  'createdAt': FieldValue.serverTimestamp(),
                });
                if (ctx.mounted) Navigator.pop(ctx);
                _snack('تم إضافة القسم الجديد بنجاح');
              },
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== التبويب 5: المشرفون وتقريرهم اليومي + الدعم الفني والعملاء ====================
  Widget _buildSupportSupervisorsAndClientsTab() {
    return RefreshIndicator(
      color: kPrimary,
      onRefresh: () async => setState(() {}),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        children: [
          if (_isOwner) ...[
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text(
                  'إضافة مشرف / موظف دعم فني وتحديد صلاحياته',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                onPressed: () => _addOrEditSupervisorDialog(),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'المشرفون وتقريرهم اليومي للمدير العام:',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: kPrimary,
              ),
            ),
            const SizedBox(height: 8),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('supervisors')
                  .snapshots(),
              builder: (context, supSnap) {
                final sups = supSnap.data?.docs ?? [];
                if (sups.isEmpty) {
                  return const Text('لم يتم إضافة مشرفين بعد');
                }
                return Column(
                  children: sups.map((doc) {
                    final m = doc.data() as Map<String, dynamic>;
                    final bool active = m['isActive'] != false;
                    final bool online = m['isOnline'] == true;
                    final dailyMap =
                        Map<String, dynamic>.from(m['dailyReports'] ?? {});
                    final todayRep =
                        Map<String, dynamic>.from(dailyMap[_todayKey] ?? {});
                    final int sec =
                        ((todayRep['workSeconds'] ?? 0) as num).toInt();
                    final int mins = sec ~/ 60;
                    final int ordersHandled =
                        ((todayRep['ordersHandled'] ?? 0) as num).toInt();
                    final int driversApproved =
                        ((todayRep['driversApproved'] ?? 0) as num).toInt();

                    return Card(
                      color: kCardPink,
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.circle,
                                    size: 12,
                                    color: online ? Colors.green : Colors.grey),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${m['name'] ?? ''} (${doc.id})',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: kPrimary,
                                    ),
                                  ),
                                ),
                                Switch(
                                  value: active,
                                  activeColor: Colors.green,
                                  onChanged: (v) =>
                                      doc.reference.update({'isActive': v}),
                                ),
                              ],
                            ),
                            Text('المحافظة: ${m['governorate'] ?? 'عام'}'),
                            Text(
                              'تقرير اليوم: عمل $mins دقيقة | طلبات: $ordersHandled | كباتن/إيصالات: $driversApproved',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 6),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.security, size: 18),
                              label: const Text('تعديل صلاحيات المشرف'),
                              onPressed: () => _addOrEditSupervisorDialog(
                                existingId: doc.id,
                                existingData: m,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const Divider(height: 24),
          ],

          if (_hasPerm('support')) ...[
            const Text(
              'محادثات الدعم الفني مع الكباتن:',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: kPrimary,
              ),
            ),
            const SizedBox(height: 8),
            StreamBuilder<QuerySnapshot>(
              stream:
                  FirebaseFirestore.instance.collection('drivers').snapshots(),
              builder: (context, snap) {
                final docs = snap.data?.docs ?? [];
                return Column(
                  children: docs.map((d) {
                    final m = d.data() as Map<String, dynamic>;
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: kPrimary,
                          child: Icon(Icons.two_wheeler, color: Colors.white),
                        ),
                        title: Text(m['name'] ?? d.id),
                        subtitle: Text(d.id),
                        trailing: const Icon(Icons.chat, color: kPrimary),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AdminChatScreen(
                                chatDocPath: 'driver_support/${d.id}/messages',
                                title: 'دعم الكابتن: ${m['name'] ?? d.id}',
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const Divider(height: 24),
            const Text(
              'العملاء المسجلون ومحادثات الدعم:',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: kPrimary,
              ),
            ),
            const SizedBox(height: 8),
            StreamBuilder<QuerySnapshot>(
              stream:
                  FirebaseFirestore.instance.collection('clients').snapshots(),
              builder: (context, snap) {
                final docs = snap.data?.docs ?? [];
                return Column(
                  children: docs.map((d) {
                    final m = d.data() as Map<String, dynamic>;
                    final bool blocked = m['isBlocked'] == true;
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: kAccent,
                          child: Icon(Icons.person, color: Colors.white),
                        ),
                        title: Text('${m['name'] ?? 'عميل'} (${d.id})'),
                        subtitle: Text('النقاط: ${m['points'] ?? 0}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.chat, color: kPrimary),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AdminChatScreen(
                                      chatDocPath:
                                          'client_support/${d.id}/messages',
                                      title: 'دعم العميل: ${m['name'] ?? d.id}',
                                    ),
                                  ),
                                );
                              },
                            ),
                            if (_isOwner)
                              IconButton(
                                icon: Icon(
                                  blocked ? Icons.check_circle : Icons.block,
                                  color: blocked ? Colors.green : Colors.red,
                                ),
                                onPressed: () =>
                                    d.reference.update({'isBlocked': !blocked}),
                              ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _addOrEditSupervisorDialog({
    String? existingId,
    Map<String, dynamic>? existingData,
  }) async {
    final nameCtrl =
        TextEditingController(text: (existingData?['name'] ?? '').toString());
    final phoneCtrl = TextEditingController(text: existingId ?? '');
    final passCtrl = TextEditingController(
        text: (existingData?['password'] ?? '').toString());
    String gov = kEgyptGovernorates.contains(existingData?['governorate'])
        ? existingData!['governorate']
        : 'القاهرة';

    final perms =
        Map<String, dynamic>.from(existingData?['permissions'] ?? {});
    bool pAll = perms['all'] == true;
    bool pOps = perms['operations'] == true;
    bool pDrivers = perms['drivers'] == true;
    bool pStores = perms['stores'] == true;
    bool pPricing = perms['pricing'] == true;
    bool pSupport = perms['support'] ?? true;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text(existingId == null
                ? 'إضافة مشرف جديد وتحديد صلاحياته'
                : 'تعديل صلاحيات المشرف'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'اسم المشرف'),
                  ),
                  TextField(
                    controller: phoneCtrl,
                    enabled: existingId == null,
                    keyboardType: TextInputType.phone,
                    maxLength: 11,
                    decoration: const InputDecoration(labelText: 'رقم الهاتف'),
                  ),
                  TextField(
                    controller: passCtrl,
                    decoration: const InputDecoration(labelText: 'كلمة المرور'),
                  ),
                  DropdownButtonFormField<String>(
                    value: gov,
                    decoration: const InputDecoration(labelText: 'المحافظة'),
                    items: kEgyptGovernorates
                        .skip(1)
                        .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                        .toList(),
                    onChanged: (v) => setSt(() => gov = v!),
                  ),
                  const Divider(),
                  const Text(
                    'حدد صلاحيات هذا المشرف:',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: kPrimary),
                  ),
                  CheckboxListTile(
                    title: const Text('كل صلاحيات المدير العام'),
                    value: pAll,
                    onChanged: (v) => setSt(() => pAll = v ?? false),
                  ),
                  CheckboxListTile(
                    title: const Text('متابعة العمليات وتوجيه الطلبات'),
                    value: pOps,
                    onChanged: (v) => setSt(() => pOps = v ?? false),
                  ),
                  CheckboxListTile(
                    title: const Text('إدارة الكباتن واعتماد المستندات والإيصالات'),
                    value: pDrivers,
                    onChanged: (v) => setSt(() => pDrivers = v ?? false),
                  ),
                  CheckboxListTile(
                    title: const Text('إدارة متاجر B2B وكشوف الحساب'),
                    value: pStores,
                    onChanged: (v) => setSt(() => pStores = v ?? false),
                  ),
                  CheckboxListTile(
                    title: const Text('تعديل الأسعار والبونص والإعدادات'),
                    value: pPricing,
                    onChanged: (v) => setSt(() => pPricing = v ?? false),
                  ),
                  CheckboxListTile(
                    title: const Text('الرد على الدعم الفني للكباتن والعملاء'),
                    value: pSupport,
                    onChanged: (v) => setSt(() => pSupport = v ?? false),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('إلغاء')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: kPrimary, foregroundColor: Colors.white),
                onPressed: () async {
                  final ph = phoneCtrl.text.trim();
                  if (ph.length < 11 || nameCtrl.text.trim().isEmpty) return;
                  await FirebaseFirestore.instance
                      .collection('supervisors')
                      .doc(ph)
                      .set({
                    'name': nameCtrl.text.trim(),
                    'phone': ph,
                    'password': passCtrl.text.trim(),
                    'governorate': gov,
                    'isActive': true,
                    'permissions': {
                      'all': pAll,
                      'operations': pOps,
                      'drivers': pDrivers,
                      'stores': pStores,
                      'pricing': pPricing,
                      'support': pSupport,
                    },
                    'updatedAt': FieldValue.serverTimestamp(),
                  }, SetOptions(merge: true));
                  if (ctx.mounted) Navigator.pop(ctx);
                  _snack('تم حفظ بيانات وصلاحيات المشرف بنجاح');
                },
                child: const Text('حفظ الصلاحيات'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
