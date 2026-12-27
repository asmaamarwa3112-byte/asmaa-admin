import 'dart:async';
import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart';
import 'admin_tabs_extra.dart';

class AdminHomeScreen extends StatefulWidget {
  final String role;
  final String staffId;
  final String staffName;
  final Map<String, dynamic> initialPermissions;

  const AdminHomeScreen({
    super.key,
    this.role = 'owner',
    this.staffId = 'OWNER',
    this.staffName = 'المدير العام',
    this.initialPermissions = const {'all': true},
  });

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  static const Color kPrimary = Color(0xFF880E4F);
  static const Color kAccent = Color(0xFFD81B60);
  static const Color kCardPink = Color(0xFFFCE4EC);

  int _tabIndex = 0;
  String _selectedGov = 'الكل (جمهورية مصر العربية)';
  Map<String, dynamic> _livePermissions = {};

  final AudioPlayer _alertPlayer = AudioPlayer();
    StreamSubscription<QuerySnapshot>? _ordersWatchSub;
  StreamSubscription<QuerySnapshot>? _receiptsWatchSub;
  StreamSubscription<DocumentSnapshot>? _supSub;
  Timer? _supHeartbeatTimer;
  int _supWorkSecondsToday = 0;
  String _todayKey = '';

  final Set<String> _knownOrderIds = {};
  bool _initialOrdersDone = false;
  final Set<String> _knownReceiptIds = {};
  bool _initialReceiptsDone = false;
  StreamSubscription<QuerySnapshot>? _chatWatchSub;
  StreamSubscription<QuerySnapshot>? _sosWatchSub;
  final List<StreamSubscription<QuerySnapshot>> _extraChatSubs = [];
  final Set<String> _watchedChatDocs = {};
  final Set<String> _seenChatMsgIds = {};
  final Set<String> _seenSosIds = {};
  StreamSubscription<Position>? _supPosSub;

  
  bool get _isOwner => widget.role == 'owner';
  bool _hasPerm(String key) {
    if (_isOwner) return true;
    if (_livePermissions['all'] == true) return true;
    return _livePermissions[key] == true;
  }

  @override
  void initState() {
    super.initState();
    _livePermissions = Map<String, dynamic>.from(widget.initialPermissions);
    final now = DateTime.now();
    _todayKey = '${now.year}_${now.month}_${now.day}';
    _startRealtimeAlerts();
    if (!_isOwner) _initSupervisorTracking();
  }

  Future<void> _initSupervisorTracking() async {
    final prefs = await SharedPreferences.getInstance();
    _supWorkSecondsToday = prefs.getInt('sup_sec_$_todayKey') ?? 0;

    _supSub = FirebaseFirestore.instance
        .collection('supervisors')
        .doc(widget.staffId)
        .snapshots()
        .listen((doc) {
              if (!doc.exists ||
            (doc.data()?['isBlocked'] == true) ||
            (doc.data()?['isActive'] == false)) {
          prefs.remove('admin_unlocked_v1');
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const AdminAuthGate()),
          );
          return;
        }
        final d = doc.data()!;
      setState(() {
        _livePermissions = Map<String, dynamic>.from(d['permissions'] ?? {});
      });
});
    await Geolocator.requestPermission();
    Future<void> pushSupPos(Position pos) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('sup_sec_$_todayKey', _supWorkSecondsToday);
      await FirebaseFirestore.instance
          .collection('supervisors')
          .doc(widget.staffId)
          .set({
        'isOnline': true,
        'lastSeen': FieldValue.serverTimestamp(),
        'lat': pos.latitude,
        'lng': pos.longitude,
        'dailyReports': {
          _todayKey: {'workSeconds': _supWorkSecondsToday}
        }
      }, SetOptions(merge: true));
    }

    _supPosSub?.cancel();
    _supPosSub = Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
        intervalDuration: const Duration(seconds: 45),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'إدارة أسماء المصطفى',
          notificationText: 'نظام الإشراف والدعم نشط الآن',
          enableWakeLock: true,
          enableWifiLock: true,
        ),
      ),
    ).listen((pos) async {
      _supWorkSecondsToday += 45;
      await pushSupPos(pos);
    });
  }

    Future<void> _logSupAction(String field, {String actionLabel = 'إجراء إداري'}) async {
    if (_isOwner) return;
    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final ref = FirebaseFirestore.instance.collection('supervisors').doc(widget.staffId);
    await ref.set({
      'dailyReports': {
        _todayKey: {field: FieldValue.increment(1)}
      }
    }, SetOptions(merge: true));
    await ref.collection('activity_logs').add({
      'action': actionLabel,
      'field': field,
      'timeStr': timeStr,
      'dateKey': _todayKey,
      'createdAt': FieldValue.serverTimestamp(),
    });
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
            '${data['categoryName'] ?? 'طلب'} - ${data['totalPrice'] ?? data['deliveryFee'] ?? 0} ج',
          );
        } else if (change.type == DocumentChangeType.modified &&
            data['status'] == 'cancelled') {
          _notifyAdmin(
            'تم إلغاء طلب!',
            'ألغى ${data['clientName'] ?? 'العميل'} الطلب #${change.doc.id.substring(0, 5)}',
        );
       } 
      }  
   });
    
    _receiptsWatchSub = FirebaseFirestore.instance
        .collection('payment_receipts')
        .snapshots()
        .listen((snap) {
      if (!_initialReceiptsDone) {
        for (final d in snap.docs) {
          _knownReceiptIds.add(d.id);
        }
        _initialReceiptsDone = true;
        return;
      }
      for (final change in snap.docChanges) {
        final data = change.doc.data() ?? {};
        if (change.type == DocumentChangeType.added &&
            !_knownReceiptIds.contains(change.doc.id)) {
          _knownReceiptIds.add(change.doc.id);
          _notifyAdmin(
            'إيصال سداد جديد من مندوب!',
            'الكابتن ${data['driverName'] ?? ''} رفع إيصال سداد بقيمة ${data['amount'] ?? 0} ج',
          );
        }
      }
    });
   void watchChatGroup(String colName, String roleLabel) {
      final sub = FirebaseFirestore.instance
          .collection(colName)
          .snapshots()
          .listen((parentSnap) {
        for (final parentDoc in parentSnap.docs) {
          if (_watchedChatDocs.contains('$colName/${parentDoc.id}')) continue;
          _watchedChatDocs.add('$colName/${parentDoc.id}');
          bool firstLoad = true;
          final msgSub = parentDoc.reference
              .collection('messages')
              .snapshots()
              .listen((msgSnap) {
            if (firstLoad) {
              for (final m in msgSnap.docs) {
                _seenChatMsgIds.add(m.id);
              }
              firstLoad = false;
              return;
            }
            for (final m in msgSnap.docs) {
              if (!_seenChatMsgIds.contains(m.id)) {
                _seenChatMsgIds.add(m.id);
                final data = m.data();
                final sender =
                    (data['sender'] ?? data['senderRole'] ?? '').toString();
                if (sender != 'admin' && sender != 'supervisor') {
                  final name =
                      (data['senderName'] ?? roleLabel).toString();
                  final txt = (data['text'] ?? '').toString();
                  _notifyAdmin(
                    'رسالة جديدة من $name',
                    txt.isEmpty ? 'أرسل صورة أو رسالة صوتية' : txt,
                  );
                }
              }
            }
          });
          _extraChatSubs.add(msgSub);
        }
      });
      _extraChatSubs.add(sub);
    }

    watchChatGroup('driver_support', 'كابتن');
    watchChatGroup('support_chats', 'عميل');
    watchChatGroup('store_support', 'متجر');

    bool initialSosDone = false;
    _sosWatchSub = FirebaseFirestore.instance
        .collection('sos_alerts')
        .snapshots()
        .listen((snap) {
      if (!initialSosDone) {
        for (final d in snap.docs) {
          _seenSosIds.add(d.id);
        }
        initialSosDone = true;
        return;
      }
      for (final d in snap.docs) {
        if (!_seenSosIds.contains(d.id)) {
          _seenSosIds.add(d.id);
          final data = d.data();
          if (data['resolved'] != true) {
            final who =
                (data['userName'] ?? data['driverName'] ?? data['phone'] ?? 'مستخدم')
                    .toString();
            final addr = (data['address'] ?? 'يرجى مراجعة الخريطة فوراً').toString();
            _notifyAdmin(
              '🚨 إنذار استغاثة عاجل SOS من $who',
              'الموقع: $addr',
            );
          }
        }
      }
    });
    bool initialLiveAlertsDone = false;
    FirebaseFirestore.instance
        .collection('admin_live_alerts')
        .snapshots()
        .listen((snap) {
      if (!initialLiveAlertsDone) {
        initialLiveAlertsDone = true;
        return;
      }
      for (final ch in snap.docChanges) {
        if (ch.type == DocumentChangeType.added) {
          final m = ch.doc.data() ?? {};
          _notifyAdmin(
            (m['title'] ?? 'تنبيه إداري جديد').toString(),
            (m['body'] ?? '').toString(),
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

  @override
  void dispose() {
    _ordersWatchSub?.cancel();
    _supPosSub?.cancel();
    _chatWatchSub?.cancel();
    _sosWatchSub?.cancel();
    for (final s in _extraChatSubs) {
      s.cancel();
    }
    _supHeartbeatTimer?.cancel();
    _alertPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildOperationsTab(),
      _buildDriversTab(),
      _hasPerm('stores')
          ? AdminExtraTabs.buildStoresTab(
              context: context,
              selectedGov: _selectedGov,
              onRefresh: () => setState(() {}),
            )
          : const Center(child: Text('ليس لديك صلاحية متاجر B2B')),
      _hasPerm('pricing')
          ? AdminExtraTabs.buildPricingTab(
              context: context,
              onRefresh: () => setState(() {}),
            )
          : const Center(child: Text('ليس لديك صلاحية التسعير')),
      AdminExtraTabs.buildSupportAndSupervisorsTab(
        context: context,
        isOwner: _isOwner,
        canSupport: _hasPerm('support'),
        todayKey: _todayKey,
        onRefresh: () => setState(() {}),
      ),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFFDF8FA),
        appBar: AppBar(
          backgroundColor: kPrimary,
          foregroundColor: Colors.white,
          title: Text(
            _isOwner
                ? 'إدارة أسماء المصطفى (الجمهورية)'
                : 'مشرف: ${widget.staffName}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          actions: [
          if (_isOwner)
            IconButton(
              tooltip: 'تغيير كلمة مرور المدير العام',
              icon: const Icon(Icons.vpn_key),
              onPressed: () async {
                final newPinCtrl = TextEditingController();
                final confirmPinCtrl = TextEditingController();
                await showDialog(
                  context: context,
                  builder: (ctx) => Directionality(
                    textDirection: TextDirection.rtl,
                    child: AlertDialog(
                      title: Text('تغيير كلمة مرور المدير العام',
                          style: TextStyle(color: kPrimary, fontWeight: FontWeight.bold, fontSize: 16)),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'بمجرد الحفظ، سيتم إلغاء كلمات المرور القديمة فوراً ولن يعمل إلا الرمز الجديد.',
                            style: TextStyle(fontSize: 12, color: Colors.black54),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: newPinCtrl,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'كلمة المرور الجديدة (6 أحرف/أرقام على الأقل)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: confirmPinCtrl,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'تأكيد كلمة المرور الجديدة',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('إلغاء'),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
                          onPressed: () async {
                            final p1 = newPinCtrl.text.trim();
                            final p2 = confirmPinCtrl.text.trim();
                            if (p1.length < 6) {
                              AdminExtraTabs.snack(context, 'كلمة المرور يجب أن تكون 6 أرقام/أحرف على الأقل', isError: true);
                              return;
                            }
                            if (p1 != p2) {
                              AdminExtraTabs.snack(context, 'كلمتا المرور غير متطابقتين', isError: true);
                              return;
                            }
                            await FirebaseFirestore.instance
                                .collection('settings')
                                .doc('admin_security')
                                .set({'owner_pin': p1, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              AdminExtraTabs.snack(context, 'تم تغيير كلمة مرور المدير العام بنجاح');
                            }
                          },
                          child: const Text('حفظ'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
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
        body: AsmaaAdminWatermark(
        child: SafeArea(
          child: Column(
            children: [
              if (!_isOwner)
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: kPrimary.withOpacity(0.35)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.card_giftcard, color: kPrimary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'كود الدعوة الخاص بك: Asmaa_Elmostafa_3112${widget.staffId.length >= 4 ? widget.staffId.substring(widget.staffId.length - 4) : widget.staffId}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: kPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy, size: 18, color: kPrimary),
                        tooltip: 'نسخ الكود',
                        onPressed: () {
                          final code =
                              'Asmaa_Elmostafa_3112${widget.staffId.length >= 4 ? widget.staffId.substring(widget.staffId.length - 4) : widget.staffId}';
                          Clipboard.setData(ClipboardData(text: code));
                          AdminExtraTabs.snack(context, 'تم نسخ كود الدعوة: $code');
                        },
                      ),
                    ],
                  ),
                ),
                Container(
                color: Colors.grey.shade100,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedGov,
                    isExpanded: true,
                    items: AdminExtraTabs.kGovs
                        .map((g) => DropdownMenuItem(
                              value: g,
                              child: Text(g,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: kPrimary)),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedGov = v);
                    },
                  ),
                ),
              ),
              Expanded(child: pages[_tabIndex]),
            ],
          ),
        ),
      ),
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
                  icon: Icon(Icons.dashboard), label: 'العمليات'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.two_wheeler), label: 'الكباتن'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.store), label: 'متاجر B2B'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.tune), label: 'التسعير'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.support_agent), label: 'المشرفون والدعم'),
            ],
          ),
        ),
      ),
     );
   }
  // ==================== التبويب 1: العمليات (حذف المدير لأي طلب حتى لو مكتمل + سبب الإلغاء للمشرفين) ====================
  Widget _buildOperationsTab() {
    if (!_hasPerm('operations')) {
      return const Center(child: Text('ليس لديك صلاحية العمليات'));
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
            return AdminExtraTabs.matchGov(_selectedGov,
                '${m['zone'] ?? ''} ${m['pickupAddress'] ?? ''} ${m['dropoffAddress'] ?? ''}');
          }).toList();

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(14),
            children: docs.map((doc) {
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
                                  fontWeight: FontWeight.bold, color: kPrimary),
                            ),
                          ),
                          Chip(label: Text(st)),
                        ],
                      ),
                      Text(
                          'العميل: ${o['clientName'] ?? ''} (${o['clientPhone'] ?? ''})'),
                      Text('الكابتن: ${o['driverName'] ?? 'لم يُقبل بعد'}'),
                      if ((o['cancelReason'] ?? '').toString().isNotEmpty)
                        Text(
                          'سبب الإلغاء: ${o['cancelReason']} (بواسطة: ${o['cancelledByName'] ?? o['cancelledBy'] ?? ''})',
                          style: const TextStyle(
                              color: Colors.red, fontWeight: FontWeight.bold),
                        ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (st != 'completed' && st != 'cancelled') ...[
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue.shade800,
                                  foregroundColor: Colors.white),
                              onPressed: () => _assignDriverDialog(doc.id),
                              child: const Text('تعيين / نقل كابتن'),
                            ),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.red),
                              onPressed: () => _cancelOrderWithReason(doc),
                              child: const Text('إلغاء الطلب'),
                            ),
                          ],
                          if (_isOwner)
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red.shade900,
                                  foregroundColor: Colors.white),
                              icon: const Icon(Icons.delete_forever, size: 16),
                              label: const Text('حذف نهائي'),
                              onPressed: () async {
                                await doc.reference.delete();
                                if (mounted) {
                                  AdminExtraTabs.snack(
                                      context, 'تم حذف الطلب نهائياً');
                                }
                              },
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
    );
  }

  Future<void> _cancelOrderWithReason(DocumentSnapshot doc) async {
    final reasonCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد إلغاء الطلب'),
          content: TextField(
            controller: reasonCtrl,
            decoration: const InputDecoration(
              labelText: 'اكتب سبب الإلغاء (إجباري للمشرفين)',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('تراجع')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red, foregroundColor: Colors.white),
              onPressed: () async {
                final r = reasonCtrl.text.trim();
                if (!_isOwner && r.isEmpty) {
                  AdminExtraTabs.snack(
                      context, 'إجباري كتابة سبب الإلغاء قبل التنفيذ',
                      isError: true);
                  return;
                }
                await doc.reference.update({
                  'status': 'cancelled',
                  'cancelledBy': _isOwner ? 'admin' : 'supervisor',
                  'cancelledByName': widget.staffName,
                  'cancelReason': r.isEmpty ? 'إلغاء من المدير العام' : r,
                });
                await _logSupAction('ordersHandled');
                if (ctx.mounted) Navigator.pop(ctx);
                AdminExtraTabs.snack(context, 'تم إلغاء الطلب وتسجيل السبب');
              },
              child: const Text('تأكيد الإلغاء'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _assignDriverDialog(String orderId) async {
    final snap = await FirebaseFirestore.instance
        .collection('drivers')
        .where('isApproved', isEqualTo: true)
        .get();
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('اختر كابتن'),
          content: SizedBox(
            width: double.maxFinite,
            height: 280,
            child: ListView(
              children: snap.docs.map((d) {
                final m = d.data();
                return ListTile(
                  title: Text(m['name'] ?? ''),
                  subtitle: Text('${m['zone'] ?? 'عام'} - ${m['phone'] ?? ''}'),
                  onTap: () async {
                    await FirebaseFirestore.instance
                        .collection('orders')
                        .doc(orderId)
                        .update({
                      'status': 'accepted',
                      'driverId': d.id,
                      'driverName': m['name'] ?? '',
                      'driverPhone': m['phone'] ?? '',
                    });
                    await _logSupAction('ordersHandled');
                    if (ctx.mounted) Navigator.pop(ctx);
                    AdminExtraTabs.snack(context, 'تم تعيين الكابتن');
                  },
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
  // ==================== التبويب 2: الكباتن (تتبع موقع كل كابتن على الخريطة + حد المديونية الفردي + اعتماد الإيصالات) ====================
  Widget _buildDriversTab() {
    if (!_hasPerm('drivers')) {
      return const Center(child: Text('ليس لديك صلاحية إدارة الكباتن'));
    }
    return RefreshIndicator(
      color: kPrimary,
      onRefresh: () async => setState(() {}),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        children: [
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
                backgroundColor: kPrimary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14)),
            icon: const Icon(Icons.person_add),
            label: const Text('إضافة مندوب / كابتن جديد يدوياً'),
            onPressed: _addDriverDialog,
          ),
          const SizedBox(height: 10),
         if (_isOwner)
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('debt_payments')
                .where('status', isEqualTo: 'pending')
                .snapshots(),
            builder: (context, paySnap) {
              final pays = paySnap.data?.docs ?? [];
              if (pays.isEmpty) return const SizedBox.shrink();
              return Column(
                children: pays.map((p) {
                  final m = p.data() as Map<String, dynamic>;
                  final b64 = (m['receiptBase64'] ?? '').toString();
                  return Card(
                    color: Colors.blue.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        children: [
                          Text(
                              'إيصال سداد: ${m['driverName']} (${m['debtAmount']} ج)',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          if (b64.isNotEmpty)
                            Image.memory(base64Decode(b64), height: 150),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white),
                            onPressed: () async {
                              await FirebaseFirestore.instance
                                  .collection('drivers')
                                  .doc(m['driverId'])
                                  .update({'debtBalance': 0.0});
                              await p.reference.update({'status': 'approved'});
                              await _logSupAction('driversApproved');
                              if (mounted) {
                                AdminExtraTabs.snack(context,
                                    'تم اعتماد الإيصال وتصفير المديونية');
                              }
                            },
                            child: const Text('اعتماد وتصفير المديونية'),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          StreamBuilder<QuerySnapshot>(
            stream:
                FirebaseFirestore.instance.collection('drivers').snapshots(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(
                    child: CircularProgressIndicator(color: kPrimary));
              }
              final list = snap.data!.docs.where((doc) {
                final d = doc.data() as Map<String, dynamic>;
                return AdminExtraTabs.matchGov(_selectedGov,
                    '${d['governorate'] ?? ''} ${d['zone'] ?? ''}');
              }).toList();

              return Column(
                children: list.map((doc) {
                  final d = doc.data() as Map<String, dynamic>;
                  final bool approved = d['isApproved'] == true;
                  final bool blocked = d['isBlocked'] == true;
                  final num lim = (d['customMaxDebt'] ?? 0) as num;
                  return Card(
                    color: approved ? Colors.white : Colors.amber.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${d['name'] ?? ''} (${doc.id})',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: kPrimary)),
                          Text(
                              'الزون: ${d['zone'] ?? 'عام'} | المديونية: ${d['debtBalance'] ?? 0} ج | الحد الخاص: ${lim > 0 ? '$lim ج' : 'عام'}'),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.teal.shade700,
                                    foregroundColor: Colors.white),
                                icon: const Icon(Icons.location_on, size: 16),
                                label: const Text('تتبع موقعه'),
                                onPressed: () => AdminExtraTabs.openMapLocation(
  context,
  d['lat'],
  d['lng'],
  label: 'بث مباشر: ${d['name'] ?? 'الكابتن'}',
  collection: 'drivers',
  docId: doc.id,
),
        ),
                                                            ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.deepPurple,
                                    foregroundColor: Colors.white),
                                icon: const Icon(Icons.history_edu, size: 16),
                                label: const Text('سجل نشاطه'),
                                onPressed: () => AdminExtraTabs.showDriverActivityDialog(
                                  context,
                                  doc.id,
                                  (d['name'] ?? 'الكابتن').toString(),
                                ),
                              ),
                              
                                        OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF880E4F),
                  side: const BorderSide(color: Color(0xFF880E4F)),
                ),
                icon: const Icon(Icons.badge, size: 18),
                label: const Text('عرض المستندات والصور (5 صور)'),
                onPressed: () => _showDriverDocsDialog(d, doc.id),
              ),

                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.blue.shade800,
                                    foregroundColor: Colors.white),
                                onPressed: () => _editDriverDialog(doc.id, d),
                                child: Text(approved
                                    ? 'تعديل الزون / المديونية / B2B'
                                    : 'اعتماد وتفعيل'),
                              ),
        if (_isOwner) ...[
  OutlinedButton(
    style: OutlinedButton.styleFrom(
      foregroundColor: blocked ? Colors.green : Colors.orange.shade800,
    ),
    onPressed: () => doc.reference.update({'isBlocked': !blocked}),
    child: Text(blocked ? 'فك الحظر' : 'حظر المندوب'),
  ),
  OutlinedButton(
    onPressed: () => doc.reference.update({'debtBalance': 0.0}),
    child: const Text('تصفير المديونية'),
  ),
  ElevatedButton.icon(
    style: ElevatedButton.styleFrom(
      backgroundColor: Colors.red.shade700,
      foregroundColor: Colors.white,
    ),
    icon: const Icon(Icons.delete_forever, size: 16),
    label: const Text('حذف نهائي'),
    onPressed: () async {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('تأكيد حذف المندوب'),
            content: Text('هل أنت متأكد من حذف الكابتن "${d['name'] ?? ''}" نهائياً؟ لا يمكن التراجع عن هذا الإجراء.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('نعم، حذف'),
              ),
            ],
          ),
        ),
      );
      if (confirm == true) {
        await doc.reference.delete();
        if (mounted) {
          AdminExtraTabs.snack(context, 'تم حذف المندوب نهائياً');
        }
      }
    },
  ),
],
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
  Future<void> _addDriverDialog() async {
    final nameC = TextEditingController();
    final phoneC = TextEditingController();
    final passC = TextEditingController();
    final nidC = TextEditingController();
    final zoneC = TextEditingController(text: 'البساتين');
    final debtC = TextEditingController(text: '0');
    String gov = 'القاهرة';
    String spec = 'normal';


    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إضافة كابتن يدوياً'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                      controller: nameC,
                      decoration: const InputDecoration(labelText: 'الاسم')),
                  TextField(
                      controller: phoneC,
                      keyboardType: TextInputType.phone,
                      maxLength: 11,
                      decoration: const InputDecoration(labelText: 'الهاتف')),
                  TextField(
                      controller: passC,
                      decoration:
                          const InputDecoration(labelText: 'كلمة المرور')),
                  TextField(
                      controller: nidC,
                      maxLength: 14,
                      decoration:
                          const InputDecoration(labelText: 'الرقم القومي')),
                      DropdownButtonFormField<String>(
                      value: AdminExtraTabs.kGovCenters.containsKey(gov) ? gov : 'القاهرة',
                      decoration: const InputDecoration(labelText: 'المحافظة'),
                      items: AdminExtraTabs.kGovCenters.keys
                          .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setSt(() {
                            gov = v;
                            zoneC.text = (AdminExtraTabs.kGovCenters[v] ?? ['المركز الرئيسي']).first;
                          });
                        }
                      },
                    ),
                    DropdownButtonFormField<String>(
                      value: (AdminExtraTabs.kGovCenters[gov] ?? []).contains(zoneC.text)
                          ? zoneC.text
                          : (AdminExtraTabs.kGovCenters[gov] ?? ['المركز الرئيسي']).first,
                      decoration: const InputDecoration(labelText: 'المركز / الزون'),
                      items: (AdminExtraTabs.kGovCenters[gov] ?? ['المركز الرئيسي'])
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setSt(() => zoneC.text = v);
                      },
                     ),
                    TextField(
                      controller: debtC,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'حد المديونية الخاص (0 = عام)',
                      ),
                    ),
                    DropdownButtonFormField<String>(
                    items: const [
                      DropdownMenuItem(value: 'normal', child: Text('طلبات')),
                      DropdownMenuItem(value: 'ride', child: Text('مشوار')),
                      DropdownMenuItem(value: 'banota', child: Text('بنوتة')),
                      DropdownMenuItem(value: 'shipping', child: Text('شحن')),
                    ],
                    onChanged: (v) => setSt(() => spec = v!),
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
                  final ph = phoneC.text.trim();
                  if (ph.length < 11 || passC.text.trim().length < 6) return;
                  final hash = sha256
                      .convert(utf8.encode('ASMAA_DRV_SALT_${passC.text.trim()}'))
                      .toString();
                  await FirebaseFirestore.instance
                      .collection('drivers')
                      .doc(ph)
                      .set({
                    'driverId': ph,
                    'name': nameC.text.trim(),
                    'phone': ph,
                    'nationalId': nidC.text.trim(),
                    'passwordHash': hash,
                    'governorate': gov,
                    'zone': zoneC.text.trim(),
                    'specialty': spec == 'b2b_only' ? 'normal' : spec,
                    'isB2BOnly': spec == 'b2b_only',
                    'vehicleType': 'bike',
                    'gender': 'male',
                    'customMaxDebt': double.tryParse(debtC.text) ?? 0,
                    'isApproved': true,
                    'isBlocked': false,
                    'debtBalance': 0.0,
                    'completedOrders': 0,
                  });
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    AdminExtraTabs.snack(context, 'تم إضافة الكابتن بنجاح');
                  }
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editDriverDialog(
      String driverId, Map<String, dynamic> d) async {
    final nameC = TextEditingController(text: (d['name'] ?? '').toString());
    final phoneC =
        TextEditingController(text: (d['phone'] ?? driverId).toString());
    final plateC =
        TextEditingController(text: (d['plateNumber'] ?? '').toString());
    String vehicleType = (d['vehicleType'] ?? 'bike').toString();
    String gov = (d['governorate'] ?? 'القاهرة').toString();
    final zoneC =
        TextEditingController(text: (d['zone'] ?? 'البساتين').toString());
    final debtC =
        TextEditingController(text: (d['customMaxDebt'] ?? 0).toString());
    String spec = (d['specialty'] ?? 'normal').toString();
    String storeId = (d['assignedStoreId'] ?? '').toString();
    String storeName = (d['assignedStoreName'] ?? '').toString();
    final storesSnap =
        await FirebaseFirestore.instance.collection('stores').get();
    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text('تعديل بيانات الكابتن: ${d['name'] ?? ''}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameC,
                    decoration: const InputDecoration(labelText: 'اسم الكابتن'),
                  ),
                  TextField(
                    controller: phoneC,
                    keyboardType: TextInputType.phone,
                    maxLength: 11,
                    decoration: const InputDecoration(labelText: 'رقم الموبايل'),
                  ),
                  DropdownButtonFormField<String>(
                    value: ['bike', 'car', 'tricycle', 'truck']
                            .contains(vehicleType)
                        ? vehicleType
                        : 'bike',
                    decoration: const InputDecoration(labelText: 'نوع المركبة'),
                    items: const [
                      DropdownMenuItem(value: 'bike', child: Text('موتوسيكل')),
                      DropdownMenuItem(
                          value: 'car', child: Text('سيارة مكيفة')),
                      DropdownMenuItem(
                          value: 'tricycle', child: Text('تروسيكل نقل')),
                      DropdownMenuItem(
                          value: 'truck', child: Text('عربية نقل')),
                    ],
                    onChanged: (v) => setSt(() => vehicleType = v!),
                  ),
                  TextField(
                    controller: plateC,
                    decoration: const InputDecoration(labelText: 'رقم اللوحة'),
                  ),
                  DropdownButtonFormField<String>(
                    value: AdminExtraTabs.kGovCenters.containsKey(gov)
                        ? gov
                        : 'القاهرة',
                    decoration: const InputDecoration(labelText: 'المحافظة'),
                    items: AdminExtraTabs.kGovCenters.keys
                        .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setSt(() {
                          gov = v;
                          zoneC.text =
                              (AdminExtraTabs.kGovCenters[v] ?? ['المركز الرئيسي'])
                                  .first;
                        });
                      }
                    },
                  ),
                  DropdownButtonFormField<String>(
                    value: (AdminExtraTabs.kGovCenters[gov] ?? [])
                            .contains(zoneC.text)
                        ? zoneC.text
                        : (AdminExtraTabs.kGovCenters[gov] ?? ['المركز الرئيسي'])
                            .first,
                    decoration: const InputDecoration(labelText: 'المركز / الزون'),
                    items: (AdminExtraTabs.kGovCenters[gov] ?? ['المركز الرئيسي'])
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setSt(() => zoneC.text = v);
                    },
                  ),
                  TextField(
                    controller: debtC,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'حد المديونية الخاص (0 = عام)'),
                  ),
                  DropdownButtonFormField<String>(
                    value: ['normal', 'ride', 'banota', 'shipping', 'b2b_only']
                            .contains(spec)
                        ? spec
                        : 'normal',
                    decoration: const InputDecoration(labelText: 'التخصص'),
                    items: const [
                      DropdownMenuItem(value: 'normal', child: Text('طلبات')),
                      DropdownMenuItem(value: 'ride', child: Text('مشوار')),
                      DropdownMenuItem(value: 'banota', child: Text('بنوتة')),
                      DropdownMenuItem(value: 'shipping', child: Text('شحن')),
                      DropdownMenuItem(
                          value: 'b2b_only',
                          child: Text('مندوب متاجر B2B فقط')),
                    ],
                    onChanged: (v) => setSt(() => spec = v!),
                  ),
                  DropdownButtonFormField<String>(
                    value: storesSnap.docs.any((s) => s.id == storeId)
                        ? storeId
                        : '',
                    decoration: const InputDecoration(labelText: 'متجر B2B'),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('عام')),
                      ...storesSnap.docs.map((s) => DropdownMenuItem(
                          value: s.id, child: Text(s['name'] ?? s.id))),
                    ],
                    onChanged: (v) {
                      setSt(() {
                        storeId = v ?? '';
                        storeName = storeId.isEmpty
                            ? ''
                            : (storesSnap.docs.firstWhere(
                                        (s) => s.id == storeId)['name'] ??
                                    '')
                                .toString();
                      });
                    },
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
                    backgroundColor: Colors.green, foregroundColor: Colors.white),
                onPressed: () async {
                  await FirebaseFirestore.instance
                      .collection('drivers')
                      .doc(driverId)
                      .update({
                    'name': nameC.text.trim(),
                    'phone': phoneC.text.trim(),
                    'vehicleType': vehicleType,
                    'plateNumber': plateC.text.trim(),
                    'isApproved': true,
                    'zone': zoneC.text.trim(),
                    'governorate': gov,
                    'customMaxDebt': double.tryParse(debtC.text) ?? 0,
                    'specialty': spec == 'b2b_only' ? 'normal' : spec,
                    'isB2BOnly': spec == 'b2b_only',
                    'assignedStoreId': storeId,
                    'assignedStoreName': storeName,
                  });
                  await FirebaseFirestore.instance
                      .collection('driver_notifications')
                      .add({
                    'driverId': driverId,
                    'title': d['isApproved'] == true
                        ? 'تم تحديث بيانات حسابك'
                        : 'تم اعتماد حسابك بنجاح! 🎉',
                    'body':
                        'تم تفعيل حسابك ويمكنك الآن استقبال الطلبات.',
                    'isRead': false,
                    'createdAt': FieldValue.serverTimestamp(),
                  });
                  await _logSupAction('driversApproved');
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    AdminExtraTabs.snack(context, 'تم حفظ بيانات الكابتن واعتماده');
                  }
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDriverDocsDialog(Map<String, dynamic> d, String phone) {
    final docsList = [
      {'title': '1. البطاقة الشخصية (وش)', 'b64': d['idFrontBase64'] ?? d['idCardFront']},
      {'title': '2. البطاقة الشخصية (ظهر)', 'b64': d['idBackBase64'] ?? d['idCardBack']},
      {'title': '3. رخصة القيادة', 'b64': d['drivingLicenseBase64'] ?? d['driverLicense']},
      {'title': '4. رخصة المركبة', 'b64': d['vehicleLicenseBase64'] ?? d['carLicense']},
      {'title': '5. صورة سيلفي حي للكابتن', 'b64': d['driverPhotoBase64'] ?? d['selfieBase64'] ?? d['selfie']},
    ];
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('مستندات الكابتن: ${d['name'] ?? phone}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          content: SizedBox(
            width: double.maxFinite,
            height: 430,
            child: ListView.builder(
              itemCount: docsList.length,
              itemBuilder: (_, i) {
                final item = docsList[i];
                final b64 = (item['b64'] ?? '').toString();
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item['title'].toString(),
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, color: Color(0xFF880E4F))),
                        const SizedBox(height: 6),
                        if (b64.isEmpty)
                          const Text('لم يتم رفع هذه الصورة بعد ⚠️',
                              style: TextStyle(color: Colors.red))
                        else
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              base64Decode(b64),
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إغلاق')),
          ],
        ),
      ),
    );
  }
}

class AsmaaAdminWatermark extends StatefulWidget {
  final Widget child;
  const AsmaaAdminWatermark({super.key, required this.child});

  @override
  State<AsmaaAdminWatermark> createState() => _AsmaaAdminWatermarkState();
}

class _AsmaaAdminWatermarkState extends State<AsmaaAdminWatermark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scaleAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.16)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 12,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.16, end: 1.02)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 10,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.02, end: 1.12)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 12,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.12, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 16,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 50,
      ),
    ]).animate(_ctrl);

    _slideAnim = Tween<Offset>(
      begin: const Offset(-0.015, -0.01),
      end: const Offset(0.015, 0.01),
    ).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRect(
              child: SlideTransition(
                position: _slideAnim,
                child: ScaleTransition(
                  scale: _scaleAnim,
                  child: OverflowBox(
                    maxWidth: 900,
                    maxHeight: 1400,
                    child: Transform.rotate(
                      angle: -0.45,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          7,
                          (_) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 28),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: List.generate(
                                3,
                                (_) => Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'أسماء💞مصطفى',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                        color: const Color(0xFF881337)
                                            .withOpacity(0.35),
                                      ),
                                    ),
                                    Text(
                                      'ASMAA💞MOSTAFA',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 2,
                                        color: const Color(0xFF881337)
                                            .withOpacity(0.35),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}
