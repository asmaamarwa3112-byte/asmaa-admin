import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'admin_chat_screen.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'admin_catalog_manager.dart';
import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'qr_menu_scanner.dart';

class AdminExtraTabs {
  static const Color kPrimary = Color(0xFF880E4F);
  static const Color kAccent = Color(0xFFD81B60);
  static const Color kCardPink = Color(0xFFFCE4EC);

  static const List<String> kGovs = [
    'الكل (جمهورية مصر العربية)',
    'القاهرة',
    'الجيزة',
    'الإسكندرية',
    'القليوبية',
    'الدقهلية',
    'الشرقية',
    'الغربية',
    'المنوفية',
    'البحيرة',
    'كفر الشيخ',
    'دمياط',
    'بورسعيد',
    'الإسماعيلية',
    'السويس',
    'الفيوم',
    'بني سويف',
    'المنيا',
    'أسيوط',
    'سوهاج',
    'قنا',
    'الأقصر',
    'أسوان',
    'البحر الأحمر',
    'الوادي الجديد',
    'مطروح',
    'شمال سيناء',
    'جنوب سيناء',
  ];
  static const Map<String, List<String>> kGovCenters = {
    'القاهرة': ['البساتين', 'المعادي', 'المقطم', 'دار السلام', 'مصر القديمة', 'السيدة زينب', 'مدينة نصر', 'مصر الجديدة', 'عين شمس', 'المطرية', 'المرج', 'السلام', 'شبرا', 'الزيتون', 'حدائق القبة', 'الوايلي', 'وسط البلد', 'حلوان', 'التبين', '15 مايو', 'المعصرة', 'التجمع الأول', 'التجمع الثالث', 'التجمع الخامس', 'الرحاب', 'مدينتي', 'الشروق', 'بدر', 'العاصمة الإدارية'],
    'الجيزة': ['الهرم', 'فيصل', 'العمرانية', 'الطالبية', 'بولاق الدكرور', 'الدقي', 'المهندسين', 'العجوزة', 'إمبابة', 'الوراق', 'أوسيم', 'كرداسة', '6 أكتوبر', 'الشيخ زايد', 'حدائق أكتوبر', 'حدائق الأهرام', 'أبو النمرس', 'الحوامدية', 'البدرشين', 'العياط', 'الصف', 'أطفيح', 'منشأة القناطر', 'الواحات البحرية'],
    'الإسكندرية': ['المنتزه أول', 'المنتزه ثان', 'شرق', 'وسط', 'غرب', 'الجمرك', 'العجمي', 'العامرية أول', 'العامرية ثان', 'برج العرب'],
    'القليوبية': ['بنها', 'طوخ', 'قها', 'قليوب', 'شبرا الخيمة', 'الخانكة', 'الخصوص', 'العبور', 'شبين القناطر', 'كفر شكر', 'القناطر الخيرية'],
    'الشرقية': ['الزقازيق', 'منيا القمح', 'بلبيس', 'مشتول السوق', 'أبو حماد', 'القرين', 'فاقوس', 'أبو كبير', 'ههيا', 'الإبراهيمية', 'ديرب نجم', 'كفر صقر', 'أولاد صقر', 'الحسينية', 'صان الحجر', 'العاشر من رمضان', 'الصالحية الجديدة'],
    'الدقهلية': ['المنصورة', 'طلخا', 'نبروه', 'بلقاس', 'الستاموني', 'شربين', 'دكرنس', 'بني عبيد', 'منية النصر', 'ميت سلسيل', 'الجمالية', 'المطرية', 'المنزلة', 'ميت غمر', 'أجا', 'السنبلاوين', 'تمي الأمديد'],
    'الغربية': ['طنطا', 'المحلة الكبرى', 'كفر الزيات', 'زفتى', 'السنطة', 'قطور', 'بسيون', 'سمنود'],
    'المنوفية': ['شبين الكوم', 'منوف', 'سرس الليان', 'أشمون', 'الباجور', 'قويسنا', 'بركة السبع', 'تلا', 'الشهداء', 'السادات'],
    'البحيرة': ['دمنهور', 'كفر الدوار', 'رشيد', 'إدكو', 'أبو المطامير', 'أبو حمص', 'الدلنجات', 'المحمودية', 'الرحمانية', 'إيتاي البارود', 'حوش عيسى', 'شبراخيت', 'كوم حمادة', 'بدر', 'وادي النطرون', 'النوبارية الجديدة'],
    'كفر الشيخ': ['كفر الشيخ', 'دسوق', 'فوه', 'مطوبس', 'سيدي سالم', 'الرياض', 'بيلا', 'الحامول', 'بلطيم', 'قلين'],
    'دمياط': ['دمياط', 'دمياط الجديدة', 'فارسكور', 'الزرقا', 'كفر سعد', 'كفر البطيخ', 'رأس البر'],
    'بورسعيد': ['الشرق', 'العرب', 'المناخ', 'الضواحي', 'الزهور', 'الجنوب', 'بورفؤاد'],
    'الإسماعيلية': ['الإسماعيلية', 'فايد', 'القنطرة شرق', 'القنطرة غرب', 'التل الكبير', 'أبو صوير', 'القصاصين'],
    'السويس': ['السويس', 'الأربعين', 'عتاقة', 'الجناين', 'فيصل'],
    'الفيوم': ['الفيوم', 'طامية', 'سنورس', 'إطسا', 'إبشواي', 'يوسف الصديق', 'الفيوم الجديدة'],
    'بني سويف': ['بني سويف', 'الواسطى', 'ناصر', 'إهناسيا', 'ببا', 'سمسطا', 'الفشن', 'بني سويف الجديدة'],
    'المنيا': ['المنيا', 'العدوة', 'مغاغة', 'بني مزار', 'مطاي', 'سمالوط', 'أبو قرقاص', 'ملوي', 'دير مواس', 'المنيا الجديدة'],
    'أسيوط': ['أسيوط', 'ديروط', 'القوصية', 'منفلوط', 'أبو تيج', 'الغنايم', 'ساحل سليم', 'البداري', 'أبنوب', 'الفتح', 'صدفا', 'أسيوط الجديدة'],
    'سوهاج': ['سوهاج', 'أخميم', 'البلينا', 'المراغة', 'المنشأة', 'دار السلام', 'جرجا', 'جهينة', 'ساقلتة', 'طما', 'طهطا', 'العسيرات', 'سوهاج الجديدة'],
    'قنا': ['قنا', 'أبو تشت', 'فرشوط', 'نجع حمادي', 'الوقف', 'دشنا', 'المدامود', 'قفط', 'قوص', 'نقادة'],
    'الأقصر': ['الأقصر', 'الزينية', 'البياضية', 'القرنة', 'أرمنت', 'الطود', 'إسنا', 'طيبة الجديدة'],
    'أسوان': ['أسوان', 'دراو', 'كوم أمبو', 'نصر النوبة', 'إدفو', 'أبو سمبل', 'أسوان الجديدة'],
    'البحر الأحمر': ['الغردقة', 'رأس غارب', 'سفاجا', 'القصير', 'مرسى علم', 'الشلاتين', 'حلايب'],
    'الوادي الجديد': ['الخارجة', 'الداخلة', 'الفرافرة', 'باريس', 'بلاط'],
    'مطروح': ['مرسى مطروح', 'الحمام', 'العلمين', 'الضبعة', 'النجيلة', 'سيدي براني', 'السلوم', 'سيوة'],
    'شمال سيناء': ['العريش', 'الشيخ زويد', 'رفح', 'بئر العبد', 'الحسنة', 'نخل'],
    'جنوب سيناء': ['الطور', 'شرم الشيخ', 'دهب', 'نويبع', 'طابا', 'سانت كاترين', 'أبو رديس', 'أبو زنيمة', 'رأس سدر'],
  };
  
  static bool matchGov(String selectedGov, String? text) {
    if (selectedGov == 'الكل (جمهورية مصر العربية)') return true;
    return (text ?? '').contains(selectedGov);
  }

  static void snack(BuildContext context, String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

 static Future<void> openMapLocation(
    BuildContext context,
    dynamic lat,
    dynamic lng, {
    String label = 'الموقع الحالي',
    String? collection,
    String? docId,
  }) async {
    double? dLat = double.tryParse((lat ?? '').toString());
    double? dLng = double.tryParse((lng ?? '').toString());
    if (dLat == null || dLng == null || (dLat == 0 && dLng == 0)) {
      snack(context, 'هذا الحساب لم يفتح التطبيق ويفعل الموقع GPS لم يتم تسجيل موقع', isError: true);
      return;
    }

    final mapController = MapController();

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.radar, color: Colors.green),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(color: kPrimary, fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 320,
            height: 320,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: (collection != null && docId != null)
                  ? StreamBuilder<DocumentSnapshot>(
                      stream: FirebaseFirestore.instance.collection(collection).doc(docId).snapshots(),
                      builder: (context, snap) {
                        double curLat = dLat;
                        double curLng = dLng;
                        if (snap.hasData && snap.data!.exists) {
                          final data = snap.data!.data() as Map<String, dynamic>?;
                          final nLat = double.tryParse((data?['lat'] ?? '').toString());
                          final nLng = double.tryParse((data?['lng'] ?? '').toString());
                          if (nLat != null && nLng != null && (nLat != 0 || nLng != 0)) {
                            curLat = nLat;
                            curLng = nLng;
                          }
                        }
                        return _buildFlutterMap(mapController, curLat, curLng);
                      },
                    )
                  : _buildFlutterMap(mapController, dLat, dLng),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                final geoUri = Uri.parse('geo:$dLat,$dLng?q=$dLat,$dLng($label)');
                await launchUrl(geoUri, mode: LaunchMode.externalApplication);
              },
              child: const Text('فتح في تطبيق الخرائط'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _buildFlutterMap(MapController controller, double lat, double lng) {
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: LatLng(lat, lng),
        initialZoom: 15.5,
      ),
      children: [
        TileLayer(
         urlTemplate: 'https://'
              'server.arcgisonline'
              '.com/ArcGIS/rest/services/'
              'World_Street_Map/MapServer/'
              'tile/{z}/{y}/{x}',
          userAgentPackageName: 'com.asmaa.admin',
        ),
        MarkerLayer(
          markers: [
            Marker(
              point: LatLng(lat, lng),
              width: 50,
              height: 50,
              child: const Icon(Icons.location_pin, color: Colors.red, size: 44),
            ),
          ],
        ),
      ],
    );
  }
  // ==================== تبويب متاجر B2B وتسعيرة كل متجر ====================
  static Widget buildStoresTab({
    required BuildContext context,
    required String selectedGov,
    required VoidCallback onRefresh,
  }) {
    return RefreshIndicator(
      color: kPrimary,
      onRefresh: () async => onRefresh(),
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
              onPressed: () => _addStoreDialog(context),
            ),
          ),
          const SizedBox(height: 12),
          AdminCatalogManager.buildMaintenanceAndRadarBanner(context),
const SizedBox(height: 8),
Row(
  children: [
    Expanded(
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.indigo.shade700,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        icon: const Icon(Icons.cloud_download, size: 18),
        label: const Text('استيراد من جوجل / CSV', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        onPressed: () => AdminCatalogManager.showBulkImportDialog(context),
      ),
    ),
    const SizedBox(width: 8),
    Expanded(
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.brown.shade700,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        icon: const Icon(Icons.category, size: 18),
        label: const Text('الأقسام والأيقونات', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        onPressed: () => AdminCatalogManager.showCategoriesManagerDialog(context),
      ),
    ),
  ],
),
          
const SizedBox(height: 8),
SizedBox(
  height: 46,
  child: ElevatedButton.icon(
    style: ElevatedButton.styleFrom(
      backgroundColor: Colors.deepOrange.shade700,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    icon: const Icon(Icons.campaign, size: 20),
    label: const Text('إرسال عرض / إشعار ترويجي للعملاء', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
    onPressed: () => AdminCatalogManager.showPromoBroadcastDialog(context),
  ),
),
          
const SizedBox(height: 12),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('stores').snapshots(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(
                    child: CircularProgressIndicator(color: kPrimary));
              }
              final stores = snap.data!.docs.where((doc) {
                final s = doc.data() as Map<String, dynamic>;
                return matchGov(selectedGov,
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
                              'المحافظة: ${s['governorate'] ?? 'غير محدد'} | الهاتف: ${s['phone'] ?? ''}'),
                          Text('العنوان: ${s['address'] ?? ''}'),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ElevatedButton.icon(
  style: ElevatedButton.styleFrom(
    backgroundColor: Colors.orange.shade800,
    foregroundColor: Colors.white,
  ),
  icon: const Icon(Icons.edit, size: 18),
  label: const Text('تعديل بيانات المتجر'),
  onPressed: () => AdminCatalogManager.showStoreEditorDialog(
    context,
    docId: doc.id,
    existingData: s,
  ),
),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: kPrimary,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.price_change, size: 18),
                                label: const Text('تسعيرة خاصة للمتجر'),
                                onPressed: () =>
                                    _editStorePricingDialog(context, doc.id, s),
                              ),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue.shade800,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.receipt_long, size: 18),
                                label: const Text('كشف الحساب والرحلات'),
                                onPressed: () => _showStoreStatement(
                                    context, doc.id, s['name'] ?? ''),
                              ),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.teal.shade700,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.restaurant_menu, size: 18),
                                  label: const Text('الأصناف / المنيو'),
                                  onPressed: () => manageStoreMenuDialog(
                                      context, doc.id, (s['name'] ?? '').toString()),
                                ),
                            
                                   ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.red.shade700,
                                      foregroundColor: Colors.white,
                                    ),
                                    icon: const Icon(Icons.delete_forever, size: 18),
                                    label: const Text('حذف المتجر'),
                                    onPressed: () async {
                                      final ok = await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => Directionality(
                                          textDirection: TextDirection.rtl,
                                          child: AlertDialog(
                                            title: const Text('تأكيد حذف المتجر'),
                                            content: Text('هل أنت متأكد من حذف متجر "${s['name'] ?? ''}" نهائياً؟'),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(ctx, false),
                                                child: const Text('إلغاء'),
                                              ),
                                              ElevatedButton(
                                                style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                                                onPressed: () => Navigator.pop(ctx, true),
                                                child: const Text('حذف'),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                      if (ok == true) {
                                        await doc.reference.delete();
                                        if (context.mounted) {
                                          snack(context, 'تم حذف المتجر بنجاح');
                                        }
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
        ],
      ),
    );
  }

    static Future<void> _addStoreDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final latCtrl = TextEditingController(text: '30.0444');
    final lngCtrl = TextEditingController(text: '31.2357');
    String gov = 'القاهرة';
    String centerName = 'المعادي';
    String cat = 'مطاعم';
    String iconKey = 'restaurant';
    bool isB2BContract = true;
    final List<String> selectedDriverIds = [];

    final driversSnap = await FirebaseFirestore.instance
        .collection('drivers')
        .where('isApproved', isEqualTo: true)
        .get();
    if (!context.mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          final centersList = kGovCenters[gov] ?? ['المركز الرئيسي'];
          if (!centersList.contains(centerName)) {
            centerName = centersList.first;
          }
          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              title: Text(
                isB2BContract ? 'إضافة متجر / صيدلية B2B' : 'إضافة متجر / مطعم عام (خارج B2B)',
                style: TextStyle(color: kPrimary, fontWeight: FontWeight.bold, fontSize: 16),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('متجر متعاقد B2B (له لوحة ومناديب)',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        isB2BContract
                            ? 'يحتاج رقم دخول وباسورد ومناديب مخصصين'
                            : 'متجر عام للعملاء فقط — طلباته تذهب للمناديب العامين',
                        style: const TextStyle(fontSize: 11),
                      ),
                      value: isB2BContract,
                      onChanged: (v) => setSt(() => isB2BContract = v),
                    ),
                    const Divider(),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'اسم المتجر / المطعم / الصيدلية'),
                    ),
                    if (isB2BContract) ...[
                      TextField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        maxLength: 11,
                        decoration: const InputDecoration(labelText: 'رقم هاتف الدخول للمتجر'),
                      ),
                      TextField(
                        controller: passCtrl,
                        decoration: const InputDecoration(labelText: 'كلمة المرور'),
                      ),
                    ],
                    DropdownButtonFormField<String>(
                      value: gov,
                      decoration: const InputDecoration(labelText: 'المحافظة'),
                      items: kGovCenters.keys
                          .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setSt(() {
                            gov = v;
                            centerName = (kGovCenters[v] ?? ['المركز الرئيسي']).first;
                          });
                        }
                      },
                    ),
                    DropdownButtonFormField<String>(
                      value: centerName,
                      decoration: const InputDecoration(labelText: 'المركز / الحي'),
                      items: centersList
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setSt(() => centerName = v);
                      },
                    ),
                    TextField(
                      controller: addrCtrl,
                      decoration: const InputDecoration(labelText: 'العنوان التفصيلي'),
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
                      onChanged: (v) => setSt(() {
                        cat = v!;
                        if (cat == 'مطاعم') iconKey = 'restaurant';
                        if (cat == 'صيدليات') iconKey = 'pharmacy';
                        if (cat == 'سوبرماركت') iconKey = 'market';
                      }),
                    ),
                    const SizedBox(height: 10),
                    const Text('اختر أيقونة المتجر:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        {'k': 'restaurant', 'icon': Icons.restaurant, 'label': 'مطعم'},
                        {'k': 'pharmacy', 'icon': Icons.local_pharmacy, 'label': 'صيدلية'},
                        {'k': 'market', 'icon': Icons.shopping_cart, 'label': 'ماركت'},
                        {'k': 'bakery', 'icon': Icons.bakery_dining, 'label': 'مخبز/حلويات'},
                        {'k': 'store', 'icon': Icons.storefront, 'label': 'متجر عام'},
                      ].map((item) {
                        final selected = iconKey == item['k'];
                        return ChoiceChip(
                          avatar: Icon(item['icon'] as IconData,
                              size: 18, color: selected ? Colors.white : kPrimary),
                          label: Text(item['label'] as String,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: selected ? Colors.white : Colors.black87)),
                          selected: selected,
                          selectedColor: kPrimary,
                          onSelected: (_) => setSt(() => iconKey = item['k'] as String),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal.shade700,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.location_on),
                      label: const Text('تحديد موقع المتجر على الخريطة'),
                        onPressed: () async {
                        double initLat = double.tryParse(latCtrl.text) ?? 30.0444;
                        double initLng = double.tryParse(lngCtrl.text) ?? 31.2357;
                        try {
                          LocationPermission perm = await Geolocator.checkPermission();
                          if (perm == LocationPermission.denied) {
                            perm = await Geolocator.requestPermission();
                          }
                          if (perm == LocationPermission.whileInUse ||
                              perm == LocationPermission.always) {
                            final pos = await Geolocator.getCurrentPosition(
                              desiredAccuracy: LocationAccuracy.high,
                              timeLimit: const Duration(seconds: 6),
                            );
                            initLat = pos.latitude;
                            initLng = pos.longitude;
                            latCtrl.text = initLat.toStringAsFixed(6);
                            lngCtrl.text = initLng.toStringAsFixed(6);
                          }
                        } catch (_) {}
                        if (!ctx.mounted) return;
                        LatLng picked = LatLng(initLat, initLng);
                        await showDialog(
                          context: ctx,
                          builder: (mCtx) => Directionality(
                            textDirection: TextDirection.rtl,
                            child: AlertDialog(
                              title: const Text('حرّك الدبوس لموقع المتجر'),
                              content: SizedBox(
                                width: double.maxFinite,
                       height: 320,
                        child: Stack(
                          children: [

                                    FlutterMap(
                                      options: MapOptions(
                                        initialCenter: picked,
                                        initialZoom: 16,
                                        onPositionChanged: (pos, hasG) {
                                          if (hasG && pos.center != null) {
                                            picked = pos.center!;
                                          }
                                        },
                                      ),
                                      children: [
                            TileLayer(
                            urlTemplate: 'https://'
              'server.arcgisonline'
              '.com/ArcGIS/rest/services/'
              'World_Street_Map/MapServer/'
              'tile/{z}/{y}/{x}',

          userAgentPackageName: 'com.asmaa.admin',
        ),
                                      ],
                                    ),
                                    const Padding(
                                      padding: EdgeInsets.only(bottom: 32),
                                      child: Icon(Icons.location_pin,
                                          size: 44, color: Colors.red),
                                    ),
                                  ],
                                ),
                              ),
                              actions: [
                                ElevatedButton(
                                  onPressed: () {
                                    setSt(() {
                                      latCtrl.text =
                                          picked.latitude.toStringAsFixed(6);
                                      lngCtrl.text =
                                          picked.longitude.toStringAsFixed(6);
                                    });
                                    Navigator.pop(mCtx);
                                  },
                                  child: const Text('تأكيد الموقع'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.blue.shade800,
                          side: BorderSide(color: Colors.blue.shade800),
                        ),
                        icon: const Icon(Icons.map),
                        label: const Text('اختيار من خرائط جوجل (لصق رابط الموقع)'),
                        onPressed: () async {
                          final linkCtrl = TextEditingController();
                          await showDialog(
                            context: ctx,
                            builder: (gCtx) => Directionality(
                              textDirection: TextDirection.rtl,
                              child: AlertDialog(
                                title: const Text('تحديد الموقع من خرائط جوجل', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade700, foregroundColor: Colors.white),
                                      icon: const Icon(Icons.open_in_new, size: 18),
                                      label: const Text('1. افتح تطبيق خرائط جوجل'),
                                      onPressed: () async {
                                        final uri = Uri.parse('https://google.com{latCtrl.text},${lngCtrl.text}');
                                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                                      },
                                    ),
                                    const SizedBox(height: 10),
                                    const Text('2. اختر المحل ثم اضغط مشاركة -> نسخ الرابط والصقه هنا:', style: TextStyle(fontSize: 12)),
                                    const SizedBox(height: 6),
                                    TextField(
                                      controller: linkCtrl,
                                      decoration: const InputDecoration(
                                        hintText: 'الصق رابط جوجل مابس أو الإحداثيات هنا...',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                    ),
                                  ],
                                ),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(gCtx), child: const Text('إلغاء')),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
                                    onPressed: () async {
                                      String raw = linkCtrl.text.trim();
                                      if (raw.isEmpty) return;
                                      if (raw.contains('goo.gl') || raw.contains('maps.app')) {
                                        try {
                                          final req = http.Request('GET', Uri.parse(raw))..followRedirects = false;
                                          final res = await req.send();
                                          final loc = res.headers['location'];
                                          if (loc != null) raw = loc;
                                        } catch (_) {}
                                      }
                                      final match = RegExp(r'(-?\d{1,2}\.\d+)[,\s]+(-?\d{1,3}\.\d+)').firstMatch(raw);
                                      if (match != null) {
                                        setSt(() {
                                          latCtrl.text = double.parse(match.group(1)!).toStringAsFixed(6);
                                          lngCtrl.text = double.parse(match.group(2)!).toStringAsFixed(6);
                                        });
                                        if (gCtx.mounted) Navigator.pop(gCtx);
                                        if (context.mounted) snack(context, 'تم التقاط إحداثيات خرائط جوجل بنجاح ✅');
                                      } else {
                                        if (context.mounted) snack(context, 'تأكد من لصق رابط خرائط جوجل بشكل صحيح', isError: true);
                                      }
                                    },
                                    child: const Text('تأكيد الإحداثيات'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'الإحداثيات: ${latCtrl.text} , ${lngCtrl.text}',
                      style: const TextStyle(fontSize: 11, color: Colors.black54),
                    ),
                    const Divider(height: 18),
                    const Text(
                      'تخصيص مناديب هذا المتجر (B2B فقط):',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 140),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ListView(
                        shrinkWrap: true,
                        children: driversSnap.docs.map((d) {
                          final m = d.data();
                          final checked = selectedDriverIds.contains(d.id);
                          return CheckboxListTile(
                            dense: true,
                            value: checked,
                            title: Text('${m['name'] ?? ''} (${m['phone'] ?? ''})'),
                            onChanged: (v) {
                              setSt(() {
                                if (v == true) {
                                  selectedDriverIds.add(d.id);
                                } else {
                                  selectedDriverIds.remove(d.id);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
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
                        if (nameCtrl.text.trim().isEmpty) return;
                        if (isB2BContract && phoneCtrl.text.trim().length < 11) {
                          snack(context, 'يرجى إدخال رقم هاتف مكون من 11 رقم للمتجر المتعاقد', isError: true);
                          return;
                        }
                        final String storeDocId = isB2BContract
                            ? phoneCtrl.text.trim()
                            : 'GEN_${DateTime.now().millisecondsSinceEpoch}';

                        await FirebaseFirestore.instance
                            .collection('stores')
                            .doc(storeDocId)
                            .set({
                          'name': nameCtrl.text.trim(),
                          'phone': isB2BContract ? phoneCtrl.text.trim() : '',
                          'password': isB2BContract ? passCtrl.text.trim() : '',
                          'isB2B': isB2BContract,
                          'iconKey': iconKey,
                          'governorate': gov,
                          'center': centerName,
                          'address': addrCtrl.text.trim(),
                          'category': cat,
                          'lat': double.tryParse(latCtrl.text.trim()) ?? 30.0444,
                          'lng': double.tryParse(lngCtrl.text.trim()) ?? 31.2357,
                          'assignedDrivers': isB2BContract ? selectedDriverIds : [],
                          'isActive': true,
                          'createdAt': FieldValue.serverTimestamp(),
                        });
                        if (isB2BContract) {
                          for (final drvid in selectedDriverIds) {
                            await FirebaseFirestore.instance
                                .collection('drivers')
                                .doc(drvid)
                                .set({
                              'isDedicatedB2B': true,
                              'assignedStoreId': storeDocId,
                              'assignedStoreName': nameCtrl.text.trim(),
                            }, SetOptions(merge: true));
                          }
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          snack(context, 'تم إضافة المتجر وتحديد موقعه وأيقونته بنجاح');
                        }
                      },
                  child: const Text('حفظ'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
  static Future<void> _showPromoCodesDialog(BuildContext context) async {
    final codeC = TextEditingController();
    final valC = TextEditingController();
    final maxUsesC = TextEditingController(text: '100');
    String discountType = 'fixed'; // fixed = جنيه, percent = %

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text('إدارة كوبونات الخصم (البرومو كود)',
                style: TextStyle(
                    color: kPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 15)),
            content: SizedBox(
              width: double.maxFinite,
              height: 420,
              child: Column(
                children: [
                  TextField(
                    controller: codeC,
                    decoration: const InputDecoration(
                        labelText: 'كود الخصم (مثال: ASMAA20)',
                        border: OutlineInputBorder(),
                        isDense: true),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: valC,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                              labelText: 'قيمة الخصم (اكتب الرقم)',
                              border: OutlineInputBorder(),
                              isDense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      DropdownButton<String>(
                        value: discountType,
                        items: const [
                          DropdownMenuItem(value: 'fixed', child: Text('جنيه (ج)')),
                          DropdownMenuItem(value: 'percent', child: Text('نسبة (%)')),
                        ],
                        onChanged: (v) => setSt(() => discountType = v!),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: maxUsesC,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                              labelText: 'أقصى عدد مرات استخدام',
                              border: OutlineInputBorder(),
                              isDense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: kPrimary,
                            foregroundColor: Colors.white),
                        onPressed: () async {
                          final c = codeC.text.trim().toUpperCase();
                          final v = double.tryParse(valC.text.trim()) ?? 0;
                          if (c.isEmpty || v <= 0) return;
                          await FirebaseFirestore.instance
                              .collection('promo_codes')
                              .doc(c)
                              .set({
                            'code': c,
                            'value': v,
                            'type': discountType,
                            'maxUses': int.tryParse(maxUsesC.text.trim()) ?? 100,
                            'usedCount': 0,
                            'isActive': true,
                            'createdAt': FieldValue.serverTimestamp(),
                          });
                          codeC.clear();
                          valC.clear();
                        },
                        child: const Text('إضافة الكوبون'),
                      ),
                    ],
                  ),
                  const Divider(),
                  Expanded(
                    child: StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('promo_codes')
                          .snapshots(),
                      builder: (context, snap) {
                        final docs = snap.data?.docs ?? [];
                        return ListView.builder(
                          itemCount: docs.length,
                          itemBuilder: (_, i) {
                            final d = docs[i];
                            final m = d.data() as Map<String, dynamic>;
                            final isAct = m['isActive'] != false;
                            final unit = m['type'] == 'percent' ? '%' : 'ج';
                            return ListTile(
                              dense: true,
                              title: Text('${m['code']} — خصم ${m['value']} $unit',
                                  style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('الاستخدام: ${m['usedCount'] ?? 0} / ${m['maxUses'] ?? 100}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Switch(
                                    value: isAct,
                                    activeColor: kPrimary,
                                    onChanged: (val) =>
                                        d.reference.update({'isActive': val}),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red, size: 18),
                                    onPressed: () => d.reference.delete(),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('إغلاق')),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> _showTodaySummaryDialog(BuildContext context) async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final ordersSnap = await FirebaseFirestore.instance
        .collection('orders')
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .get();
    final driversSnap = await FirebaseFirestore.instance.collection('drivers').get();

    int totalToday = ordersSnap.docs.length;
    int completedToday = 0;
    double adminProfitToday = 0;
    for (final d in ordersSnap.docs) {
      final m = d.data();
      if (m['status'] == 'completed') {
        completedToday++;
        adminProfitToday += ((m['adminCommission'] ?? 0) as num).toDouble();
      }
    }
    double totalDriversDebt = 0;
    for (final d in driversSnap.docs) {
      totalDriversDebt += ((d.data()['debtBalance'] ?? 0) as num).toDouble();
    }

    if (!context.mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('ملخص شغل النهاردة (${now.day}/${now.month}/${now.year})',
              style: TextStyle(color: kPrimary, fontWeight: FontWeight.bold, fontSize: 15)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('• إجمالي أوردرات اليوم: $totalToday أوردر'),
              const SizedBox(height: 6),
              Text('• الأوردرات المكتملة اليوم: $completedToday أوردر',
                  style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text('• صافي أرباح الإدارة اليوم: ${adminProfitToday.toStringAsFixed(1)} ج',
                  style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text('• إجمالي المديونية المستحقة عند الكباتن: ${totalDriversDebt.toStringAsFixed(1)} ج',
                  style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ],
          ),
          actions: [
            ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('تم')),
          ],
        ),
      ),
    );
  }
  
  static Future<void> _editStorePricingDialog(
      BuildContext context, String storeId, Map<String, dynamic> s) async {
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
    final pkg5Price =
        TextEditingController(text: (s['offerPkg5Price'] ?? '100').toString());
    final pkg10Price =
        TextEditingController(text: (s['offerPkg10Price'] ?? '180').toString());
    final storeCommPct =
        TextEditingController(text: (s['commissionValue'] ?? '5').toString());
    final extraCredits = TextEditingController(text: '0');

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
                const Text('الشريحة 1 (قريبة):',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                TextField(
                    controller: t1Km,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'أقصى مسافة (كم)')),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: t1Tot,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'المتجر'))),
                    const SizedBox(width: 4),
                    Expanded(
                        child: TextField(
                            controller: t1Drv,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'المندوب'))),
                    const SizedBox(width: 4),
                    Expanded(
                        child: TextField(
                            controller: t1Adm,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'المدير'))),
                  ],
                ),
                const Divider(),
                const Text('الشريحة 2 (متوسطة):',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                TextField(
                    controller: t2Km,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'أقصى مسافة (كم)')),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: t2Tot,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'المتجر'))),
                    const SizedBox(width: 4),
                    Expanded(
                        child: TextField(
                            controller: t2Drv,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'المندوب'))),
                    const SizedBox(width: 4),
                    Expanded(
                        child: TextField(
                            controller: t2Adm,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'المدير'))),
                  ],
                ),
                const Divider(),
                const Text('الشريحة 3 (بعيدة):',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: t3Tot,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'المتجر'))),
                    const SizedBox(width: 4),
                    Expanded(
                        child: TextField(
                            controller: t3Drv,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'المندوب'))),
                    const SizedBox(width: 4),
                                        Expanded(
                        child: TextField(
                            controller: t3Adm,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'المدير'))),
                  ],
                ),
                const Divider(),
                const Text('تسعيرة باقات العروض لهذا المتجر:',
                    style: TextStyle(fontWeight: FontWeight.bold, color: kPrimary)),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: pkg5Price,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                                labelText: 'سعر باقة 5 عروض (ج)'))),
                    const SizedBox(width: 6),
                    Expanded(
                        child: TextField(
                            controller: pkg10Price,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                                labelText: 'سعر باقة 10 عروض (ج)'))),
                  ],
                ),
                TextField(
                    controller: storeCommPct,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'نسبة عمولة الإدارة من فاتورة المتجر (%) — الافتراضي 5%')),
                TextField(
                    controller: extraCredits,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'إضافة رصيد عروض يدوي للمتجر الآن (0 = لا يوجد)')),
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
                final int addCr = int.tryParse(extraCredits.text.trim()) ?? 0;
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
                  'commissionType': 'percent',
                  'commissionValue': double.tryParse(storeCommPct.text) ?? 5,
                  'offerPkg5Price': double.tryParse(pkg5Price.text) ?? 100,
                  'offerPkg10Price': double.tryParse(pkg10Price.text) ?? 180,
                  if (addCr > 0) 'offerCredits': FieldValue.increment(addCr),
                }, SetOptions(merge: true));
                if (ctx.mounted) Navigator.pop(ctx);
                snack(context, 'تم حفظ تسعيرة المتجر وباقات العروض بنجاح');
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }
  static Future<void> _showStoreStatement(
      BuildContext context, String storeId, String storeName) async {
    final ordersSnap = await FirebaseFirestore.instance
        .collection('orders')
        .where('storeId', isEqualTo: storeId)
        .get();
    if (!context.mounted) return;

    final now = DateTime.now();
    int todayTrips = 0;
    double totalFees = 0;
    double totalAdm = 0;
    final List<Map<String, dynamic>> rows = [];

    for (final d in ordersSnap.docs) {
      final m = d.data();
      final dt = (m['createdAt'] as Timestamp?)?.toDate() ?? now;
      if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
        todayTrips++;
      }
      final double fee = ((m['deliveryFee'] ?? 0) as num).toDouble();
      final double adm = ((m['adminCommission'] ?? 0) as num).toDouble();
      if (m['status'] == 'completed') {
        totalFees += fee;
        totalAdm += adm;
      }
      rows.add({
        'date':
            '${dt.year}/${dt.month}/${dt.day} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}',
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
            height: 360,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('رحلات اليوم: $todayTrips | الإجمالي: ${rows.length} رحلة',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(
                    'إجمالي التوصيل: ${totalFees.toInt()} ج | عمولة الإدارة: ${totalAdm.toInt()} ج',
                    style: const TextStyle(color: Colors.green)),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (_, i) {
                      final r = rows[i];
                      return ListTile(
                        dense: true,
                        title: Text(
                            '${r['client']} (${r['fee']} ج) - ${r['status']}'),
                        subtitle:
                            Text('${r['date']} | الكابتن: ${r['driver']}'),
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
                child: const Text('إغلاق')),
          ],
        ),
      ),
    );
  }
  // ==================== تبويب التسعير والتحكم الكامل ====================
  static Widget buildPricingTab({
    required BuildContext context,
    required VoidCallback onRefresh,
  }) {
    return RefreshIndicator(
      color: kPrimary,
      onRefresh: () async => onRefresh(),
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
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'جداول التسعير المستقلة (خانات مفتوحة لكل قسم):',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: kPrimary),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: kPrimary, foregroundColor: Colors.white),
                  icon: const Icon(Icons.fastfood),
                  label: const Text('1. تسعيرة الطلبات (مطاعم/ماركت/صيدليات)'),
                  onPressed: () => _editNormalPricing(context, cfg),
                ),
                const SizedBox(height: 6),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: kPrimary, foregroundColor: Colors.white),
                  icon: const Icon(Icons.directions_car),
                  label: const Text('2. تسعيرة قسم وصلني مشوار'),
                  onPressed: () => _editRideOrBanotaPricing(
                      context, cfg, 'ride', 'تسعيرة قسم وصلني مشوار'),
                ),
                const SizedBox(height: 6),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: kAccent, foregroundColor: Colors.white),
                  icon: const Icon(Icons.woman),
                  label: const Text('3. تسعيرة قسم مشوار بنوتة'),
                  onPressed: () => _editRideOrBanotaPricing(
                      context, cfg, 'banota', 'تسعيرة قسم مشوار بنوتة'),
                ),
                const SizedBox(height: 6),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo.shade700,
                      foregroundColor: Colors.white),
                  icon: const Icon(Icons.local_shipping),
                  label: const Text('4. تسعيرة قسم الشحن (اشحن لي)'),
                  onPressed: () => _editShippingPricing(context, cfg),
                ),
              ],
            ),
          ),
        ),
              
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('تشغيل قسم توصيل طلبات'),
                      value: disabledMap['normal'] != true,
                      onChanged: (v) => _toggleService(context, 'normal', !v),
                    ),
                    SwitchListTile(
                      title: const Text('تشغيل قسم وصلني مشوار'),
                      value: disabledMap['ride'] != true,
                      onChanged: (v) => _toggleService(context, 'ride', !v),
                    ),
                    SwitchListTile(
                      title: const Text('تشغيل قسم مشوار بنوتة'),
                      value: disabledMap['banota'] != true,
                      onChanged: (v) => _toggleService(context, 'banota', !v),
                    ),
                    SwitchListTile(
                      title: const Text('تشغيل قسم اشحن أي حاجة'),
                      value: disabledMap['shipping'] != true,
                      onChanged: (v) => _toggleService(context, 'shipping', !v),
                    ),
                      StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('custom_categories')
                          .snapshots(),
                      builder: (context, catSnap) {
                        final cats = catSnap.data?.docs ?? [];
                        if (cats.isEmpty) return const SizedBox.shrink();
                        return Column(
                          children: cats.map((cd) {
                            final cm = cd.data() as Map<String, dynamic>;
                            final nm = (cm['name'] ?? '').toString();
                            final act = cm['isActive'] != false;
                            return SwitchListTile(
                              title: Text('قسم: $nm'),
                              value: act,
                              activeColor: kPrimary,
                              onChanged: (v) async {
                                await cd.reference.update({'isActive': v});
                                await FirebaseFirestore.instance
                                    .collection('app_config')
                                    .doc('master')
                                    .set({
                                  'disabledServices': {nm: !v}
                                }, SetOptions(merge: true));
                                onRefresh();
                              },
                            );
                          }).toList(),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.deepPurple,
                                foregroundColor: Colors.white),
                            icon: const Icon(Icons.local_offer, size: 18),
                            label: const Text('كوبونات الخصم',
                                style: TextStyle(fontSize: 12)),
                            onPressed: () => _showPromoCodesDialog(context),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.teal.shade800,
                                foregroundColor: Colors.white),
                            icon: const Icon(Icons.account_balance_wallet,
                                size: 18),
                            label: const Text('ملخص شغل النهاردة',
                                style: TextStyle(fontSize: 12)),
                            onPressed: () => _showTodaySummaryDialog(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade800,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14)),
                icon: const Icon(Icons.edit_note),
                label: const Text(
                    'تعديل عمولة المندوب، الواتساب، المحفظة، حول المنصة والإرشادات'),
                onPressed: () => _editTextsAndNumbers(context, cfg),
              ),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.deepOrange.shade700,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          icon: const Icon(Icons.system_update),
          label: const Text('إعدادات التحديث الإجباري (العميل والكابتن)'),
          onPressed: () async {
            final clientVerCtrl = TextEditingController(
                text: (cfg['minClientVersion'] ?? 1).toString());
            final driverVerCtrl = TextEditingController(
                text: (cfg['minDriverVersion'] ?? 1).toString());
            final adminVerCtrl = TextEditingController(
                text: (cfg['minAdminVersion'] ?? 1).toString());
            final clientUrlCtrl = TextEditingController(
                text: (cfg['clientUpdateUrl'] ?? '').toString());
            final driverUrlCtrl = TextEditingController(
              text: (cfg['driverUpdateUrl'] ?? '').toString());
            final adminUrlCtrl = TextEditingController(
              text: (cfg['adminUpdateUrl'] ?? '').toString());
            
            await showDialog(
              context: context,
              builder: (ctx) => Directionality(
                textDirection: TextDirection.rtl,
                child: AlertDialog(
                  title: Text('إعدادات التحديث الإجباري',
                      style: TextStyle(color: kPrimary, fontWeight: FontWeight.bold)),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'ارفع الرقم هنا بـ 1 كلما رفعت تحديثاً جديداً لإجبار المستخدمين على التحديث دون حذف التطبيق:',
                          style: TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: clientVerCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'أقل إصدار مسموح لتطبيق العميل (مثال: 2)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: clientUrlCtrl,
                          decoration: const InputDecoration(
                            labelText: 'رابط تحديث تطبيق العميل (Drive / GitHub / Play)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: driverVerCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'أقل إصدار مسموح لتطبيق الكابتن (مثال: 2)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: driverUrlCtrl,
                          decoration: const InputDecoration(
                            labelText: 'رابط تحديث تطبيق الكابتن (Drive / GitHub / Play)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const SizedBox(height: 12),
                        TextField(
                          controller: adminVerCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'أقل إصدار مسموح لتطبيق الإدارة والمشرفين (مثال: 2)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: adminUrlCtrl,
                          decoration: const InputDecoration(
                            labelText: 'رابط تحديث تطبيق الإدارة (Drive / GitHub)',
                            border: OutlineInputBorder(),
                          ),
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
                          backgroundColor: kPrimary, foregroundColor: Colors.white),
                      onPressed: () async {
                        await FirebaseFirestore.instance
                            .collection('app_config')
                            .doc('master')
                            .set({
                          'minClientVersion': int.tryParse(clientVerCtrl.text.trim()) ?? 1,
                          'minDriverVersion': int.tryParse(driverVerCtrl.text.trim()) ?? 1,
                          'minAdminVersion': int.tryParse(adminVerCtrl.text.trim()) ?? 1,
                          'clientUpdateUrl': clientUrlCtrl.text.trim(),
                          'driverUpdateUrl': driverUrlCtrl.text.trim(),
                          'adminUpdateUrl': adminUrlCtrl.text.trim(),
                        }, SetOptions(merge: true));
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          snack(context, 'تم حفظ إعدادات التحديث الإجباري بنجاح');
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
              
              const SizedBox(height: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14)),
                icon: const Icon(Icons.category),
                label: const Text('إضافة قسم جديد للعملاء'),
                onPressed: () => _addCategory(context),
              ),
                      const SizedBox(height: 10),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green.shade800,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          icon: const Icon(Icons.account_balance_wallet),
          label: const Text('تقرير أرباح الإدارة وتقفيل الشهر المفصل'),
          onPressed: () => _showAdminProfitReport(context),
        ),
                    const SizedBox(height: 12),
                    const Center(
                      child: Text(
                        'أكواد QR تحميل ومشاركة تطبيقات المنظومة',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, color: Color(0xFF880E4F)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Column(
                          children: [
                            Container(
                              color: Colors.white,
                              padding: const EdgeInsets.all(6),
                              child: QrImageView(
                                data: (cfg['clientUpdateUrl'] ??
                                        'https://google.com')
                                    .toString(),
                                version: QrVersions.auto,
                                size: 95,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text('تطبيق العميل',
                                style: TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        Column(
                          children: [
                            Container(
                              color: Colors.white,
                              padding: const EdgeInsets.all(6),
                              child: QrImageView(
                                data: (cfg['driverUpdateUrl'] ??
                                        'https://google.com')
                                    .toString(),
                                version: QrVersions.auto,
                                size: 95,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text('تطبيق الكابتن',
                                style: TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        Column(
                          children: [
                            Container(
                              color: Colors.white,
                              padding: const EdgeInsets.all(6),
                              child: QrImageView(
                                data: (cfg['adminUpdateUrl'] ??
                                        'https://google.com')
                                    .toString(),
                                version: QrVersions.auto,
                                size: 95,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text('تطبيق الإدارة',
                                style: TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ],
                    ),
            ],
          );
        },
      ),
    );
  }
  static Future<void> _showAdminProfitReport(BuildContext context) async {
    final now = DateTime.now();
    DateTime startDate = DateTime(now.year, now.month, 1);
    DateTime endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);

    final ordersSnap = await FirebaseFirestore.instance
        .collection('orders')
        .where('status', isEqualTo: 'completed')
        .get();
    final driversSnap =
        await FirebaseFirestore.instance.collection('drivers').get();
    if (!context.mounted) return;

    double totalDriversDebt = 0;
    for (final d in driversSnap.docs) {
      totalDriversDebt += ((d.data()['debtBalance'] ?? 0) as num).toDouble();
    }

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          double normalProfit = 0, rideProfit = 0, b2bProfit = 0;
          double totalDistanceFees = 0, totalSurgeFees = 0, totalWaitFees = 0;
          int normalCount = 0, rideCount = 0, b2bCount = 0;
          final List<Map<String, dynamic>> filteredOrders = [];

          for (final doc in ordersSnap.docs) {
            final o = doc.data();
            final dt = (o['createdAt'] as Timestamp?)?.toDate();
            if (dt == null || dt.isBefore(startDate) || dt.isAfter(endDate)) {
              continue;
            }
            final adm = ((o['adminCommission'] ?? 0) as num).toDouble();
            final fee = ((o['deliveryFee'] ?? 0) as num).toDouble();
            final surge = ((o['surgeFee'] ?? 0) as num).toDouble();
            final wait = ((o['waitingFee'] ?? 0) as num).toDouble();
            final cat = (o['category'] ?? o['serviceType'] ?? '').toString();

            totalDistanceFees += fee;
            totalSurgeFees += surge;
            totalWaitFees += wait;

            if ((o['storeId'] ?? '').toString().isNotEmpty || cat == 'b2b') {
              b2bProfit += adm;
              b2bCount++;
            } else if (cat.contains('مشوار') ||
                cat.contains('بنوتة') ||
                cat.contains('اشحن') ||
                cat == 'ride' ||
                cat == 'banota' ||
                cat == 'shipping') {
              rideProfit += adm;
              rideCount++;
            } else {
              normalProfit += adm;
              normalCount++;
            }

            filteredOrders.add({
              'id': doc.id.substring(0, doc.id.length > 6 ? 6 : doc.id.length),
              'cat': cat.isEmpty ? 'طلب' : cat,
              'driver': o['driverName'] ?? 'غير محدد',
              'fee': fee,
              'adm': adm,
              'date': '${dt.year}/${dt.month}/${dt.day}',
            });
          }

          final netAdminProfit = normalProfit + rideProfit + b2bProfit;

          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              title: const Text('أرباح الإدارة وتقفيل الشهر'),
              content: SizedBox(
                width: double.maxFinite,
                height: 460,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: startDate,
                                firstDate: DateTime(2024),
                                lastDate: DateTime(2030),
                              );
                              if (picked != null) {
                                setSt(() => startDate = DateTime(
                                    picked.year, picked.month, picked.day));
                              }
                            },
                            child: Text(
                                'من: ${startDate.year}/${startDate.month}/${startDate.day}'),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: endDate,
                                firstDate: DateTime(2024),
                                lastDate: DateTime(2030),
                              );
                              if (picked != null) {
                                setSt(() => endDate = DateTime(picked.year,
                                    picked.month, picked.day, 23, 59, 59));
                              }
                            },
                            child: Text(
                                'إلى: ${endDate.year}/${endDate.month}/${endDate.day}'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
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
                            'صافي ربح الإدارة للفترة: ${netAdminProfit.toStringAsFixed(1)} ج',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: kPrimary),
                          ),
                          const Divider(height: 10),
                          Text('• أرباح الطلبات العادية ($normalCount): ${normalProfit.toStringAsFixed(1)} ج'),
                          Text('• أرباح المشاوير والشحن ($rideCount): ${rideProfit.toStringAsFixed(1)} ج'),
                          Text('• أرباح متاجر B2B ($b2bCount): ${b2bProfit.toStringAsFixed(1)} ج'),
                          Text('• إجمالي إضافات الذروة والمطر: ${totalSurgeFees.toStringAsFixed(1)} ج'),
                          Text('• إجمالي الانتظار والزحام: ${totalWaitFees.toStringAsFixed(1)} ج'),
                          Text(
                            '• مديونيات المناديب المعلقة حالياً: ${totalDriversDebt.toStringAsFixed(1)} ج',
                            style: TextStyle(
                                color: Colors.red.shade800,
                                fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text('تفاصيل أرباح كل طلب:',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const Divider(height: 6),
                    Expanded(
                      child: filteredOrders.isEmpty
                          ? const Center(child: Text('لا توجد طلبات مكتملة في هذه الفترة'))
                          : ListView.builder(
                              itemCount: filteredOrders.length,
                              itemBuilder: (_, i) {
                                final item = filteredOrders[i];
                                return ListTile(
                                  dense: true,
                                  title: Text(
                                      '#${item['id']} (${item['cat']}) - ربح الإدارة: ${item['adm']} ج'),
                                  subtitle: Text(
                                      'الكابتن: ${item['driver']} | الإجمالي: ${item['fee']} ج | ${item['date']}'),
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
          );
        },
      ),
    );
  }

  static Future<void> _toggleService(
      BuildContext context, String key, bool disabled) async {
    await FirebaseFirestore.instance.collection('app_config').doc('master').set({
      'disabledServices': {key: disabled}
    }, SetOptions(merge: true));
    if (context.mounted) {
      snack(context, disabled ? 'تم إيقاف القسم' : 'تم تشغيل القسم');
    }
  }

   static Widget _numField(TextEditingController c, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          hintText: 'اكتب القيمة...',
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  static Future<void> _editNormalPricing(
      BuildContext context, Map<String, dynamic> cfg) async {
    String v(String k) => (cfg[k] ?? '').toString();
    final baseKm = TextEditingController(text: v('normalFreeKm'));
    final baseClient = TextEditingController(text: v('normalBaseFare'));
    final baseDriver = TextEditingController(text: v('normalDriverBase'));
    final extraClient = TextEditingController(text: v('normalPerKm'));
    final extraDriver = TextEditingController(text: v('normalDriverPerKm'));
    final peakPct = TextEditingController(text: v('normalPeakPct'));
    final rainPct = TextEditingController(text: v('normalRainPct'));
    final busyPct = TextEditingController(text: v('normalBusyPct'));
    final freeWait = TextEditingController(text: v('normalFreeWait'));
    final waitRate = TextEditingController(text: v('normalWaitRate'));
    final cancelFee = TextEditingController(text: v('normalCancelFee'));

    bool isPeak = cfg['normalPeakOn'] == true;
    bool isRain = cfg['normalRainOn'] == true;
    bool isBusy = cfg['normalBusyOn'] == true;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('تسعيرة الطلبات (مطاعم/ماركت/صيدليات)'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('تُحسب من تحرك المندوب ← المتجر ← العميل:',
                      style: TextStyle(fontSize: 12, color: Colors.black54)),
                  const SizedBox(height: 8),
                  _numField(baseKm, 'عدد كيلومترات البداية (كم)'),
                  _numField(baseClient, 'سعر كيلومترات البداية للعميل (ج)'),
                  _numField(baseDriver, 'نصيب المندوب من البداية (ج)'),
                  _numField(extraClient, 'سعر الكيلو الإضافي للعميل (ج)'),
                  _numField(extraDriver, 'نصيب المندوب من الكيلو الإضافي (ج)'),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تشغيل وقت الذروة للطلبات'),
                    value: isPeak,
                    onChanged: (val) => setSt(() => isPeak = val),
                  ),
                  _numField(peakPct, 'نسبة زيادة الذروة للطلبات %'),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تشغيل وقت المطر للطلبات'),
                    value: isRain,
                    onChanged: (val) => setSt(() => isRain = val),
                  ),
                  _numField(rainPct, 'نسبة زيادة المطر للطلبات %'),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تشغيل الزحام/الضغط للطلبات'),
                    value: isBusy,
                    onChanged: (val) => setSt(() => isBusy = val),
                  ),
                  _numField(busyPct, 'نسبة زيادة الزحام للطلبات %'),
                  const Divider(),
                  _numField(freeWait, 'دقائق الانتظار المجانية'),
                  _numField(waitRate, 'سعر دقيقة الانتظار (100% للمندوب)'),
                  _numField(cancelFee, 'تعويض إلغاء العميل بعد الوصول (ج)'),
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
                    'normalFreeKm': double.tryParse(baseKm.text) ?? 0,
                    'normalBaseFare': double.tryParse(baseClient.text) ?? 0,
                    'normalDriverBase': double.tryParse(baseDriver.text) ?? 0,
                    'normalPerKm': double.tryParse(extraClient.text) ?? 0,
                    'normalDriverPerKm': double.tryParse(extraDriver.text) ?? 0,
                    'normalPeakOn': isPeak,
                    'normalPeakPct': double.tryParse(peakPct.text) ?? 0,
                    'normalRainOn': isRain,
                    'normalRainPct': double.tryParse(rainPct.text) ?? 0,
                    'normalBusyOn': isBusy,
                    'normalBusyPct': double.tryParse(busyPct.text) ?? 0,
                    'normalFreeWait': int.tryParse(freeWait.text) ?? 0,
                    'normalWaitRate': double.tryParse(waitRate.text) ?? 0,
                    'normalCancelFee': double.tryParse(cancelFee.text) ?? 0,
                  }, SetOptions(merge: true));
                  if (ctx.mounted) Navigator.pop(ctx);
                  snack(context, 'تم حفظ تسعيرة قسم الطلبات');
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> _editRideOrBanotaPricing(
      BuildContext context, Map<String, dynamic> cfg, String prefix, String title) async {
    String v(String k) => (cfg['$prefix$k'] ?? '').toString();
    final mOpen = TextEditingController(text: v('MotoBase'));
    final mKm = TextEditingController(text: v('MotoPerKm'));
    final mMin = TextEditingController(text: v('MotoPerMin'));
    final mMinFare = TextEditingController(text: v('MotoMinFare'));
    final mComm = TextEditingController(text: v('MotoCommPct'));
    final mWait = TextEditingController(text: v('MotoWaitRate'));

    final cOpen = TextEditingController(text: v('CarBase'));
    final cKm = TextEditingController(text: v('CarPerKm'));
    final cMin = TextEditingController(text: v('CarPerMin'));
    final cMinFare = TextEditingController(text: v('CarMinFare'));
    final cComm = TextEditingController(text: v('CarCommPct'));
    final cWait = TextEditingController(text: v('CarWaitRate'));

    final peakPct = TextEditingController(text: v('PeakPct'));
    final rainPct = TextEditingController(text: v('RainPct'));
    final busyPct = TextEditingController(text: v('BusyPct'));
    final freeWait = TextEditingController(text: v('FreeWait'));
    final cancelFee = TextEditingController(text: v('CancelFee'));

    bool isPeak = cfg['${prefix}PeakOn'] == true;
    bool isRain = cfg['${prefix}RainOn'] == true;
    bool isBusy = cfg['${prefix}BusyOn'] == true;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('أولاً: تسعيرة الموتوسيكل:',
                      style: TextStyle(fontWeight: FontWeight.bold, color: kPrimary)),
                  const SizedBox(height: 6),
                  _numField(mOpen, 'فتح المشوار - موتوسيكل (ج)'),
                  _numField(mKm, 'سعر الكيلومتر - موتوسيكل (ج)'),
                  _numField(mMin, 'سعر الدقيقة - موتوسيكل (ج)'),
                  _numField(mMinFare, 'الحد الأدنى - موتوسيكل (ج)'),
                  _numField(mComm, 'نسبة عمولة التطبيق - موتوسيكل %'),
                  _numField(mWait, 'سعر دقيقة انتظار الموتوسيكل (ج)'),
                  const Divider(),
                  const Text('ثانياً: تسعيرة العربية:',
                      style: TextStyle(fontWeight: FontWeight.bold, color: kPrimary)),
                  const SizedBox(height: 6),
                  _numField(cOpen, 'فتح المشوار - عربية (ج)'),
                  _numField(cKm, 'سعر الكيلومتر - عربية (ج)'),
                  _numField(cMin, 'سعر الدقيقة - عربية (ج)'),
                  _numField(cMinFare, 'الحد الأدنى - عربية (ج)'),
                  _numField(cComm, 'نسبة عمولة التطبيق - عربية %'),
                  _numField(cWait, 'سعر دقيقة انتظار العربية (ج)'),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تشغيل وقت الذروة لهذا القسم'),
                    value: isPeak,
                    onChanged: (val) => setSt(() => isPeak = val),
                  ),
                  _numField(peakPct, 'نسبة زيادة الذروة %'),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تشغيل وقت المطر لهذا القسم'),
                    value: isRain,
                    onChanged: (val) => setSt(() => isRain = val),
                  ),
                  _numField(rainPct, 'نسبة زيادة المطر %'),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تشغيل الزحام/الضغط لهذا القسم'),
                    value: isBusy,
                    onChanged: (val) => setSt(() => isBusy = val),
                  ),
                  _numField(busyPct, 'نسبة زيادة الزحام %'),
                  const Divider(),
                     _numField(freeWait, 'دقائق الانتظار المجانية'),
                  _numField(cancelFee, 'تعويض إلغاء العميل بعد الوصول (ج)'),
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
                    '${prefix}MotoBase': double.tryParse(mOpen.text) ?? 0,
                    '${prefix}MotoPerKm': double.tryParse(mKm.text) ?? 0,
                    '${prefix}MotoPerMin': double.tryParse(mMin.text) ?? 0,
                    '${prefix}MotoMinFare': double.tryParse(mMinFare.text) ?? 0,
                    '${prefix}MotoCommPct': double.tryParse(mComm.text) ?? 0,
                    '${prefix}MotoWaitRate': double.tryParse(mWait.text) ?? 0,
                    '${prefix}CarBase': double.tryParse(cOpen.text) ?? 0,
                    '${prefix}CarPerKm': double.tryParse(cKm.text) ?? 0,
                    '${prefix}CarPerMin': double.tryParse(cMin.text) ?? 0,
                    '${prefix}CarMinFare': double.tryParse(cMinFare.text) ?? 0,
                    '${prefix}CarCommPct': double.tryParse(cComm.text) ?? 0,
                    '${prefix}CarWaitRate': double.tryParse(cWait.text) ?? 0,
                    '${prefix}PeakOn': isPeak,
                    '${prefix}PeakPct': double.tryParse(peakPct.text) ?? 0,
                    '${prefix}RainOn': isRain,
                    '${prefix}RainPct': double.tryParse(rainPct.text) ?? 0,
                    '${prefix}BusyOn': isBusy,
                    '${prefix}BusyPct': double.tryParse(busyPct.text) ?? 0,
                    '${prefix}FreeWait': int.tryParse(freeWait.text) ?? 0,
                    '${prefix}CancelFee': double.tryParse(cancelFee.text) ?? 0,
                  }, SetOptions(merge: true));
                  if (ctx.mounted) Navigator.pop(ctx);
                  snack(context, 'تم حفظ $title');
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> _editShippingPricing(
      BuildContext context, Map<String, dynamic> cfg) async {
    String v(String k) => (cfg[k] ?? '').toString();
    final d0_3 = TextEditingController(text: v('shipDist0_3'));
    final d3_5 = TextEditingController(text: v('shipDist3_5'));
    final d5_10 = TextEditingController(text: v('shipDist5_10'));
    final d10_15 = TextEditingController(text: v('shipDist10_15'));
    final d15_20 = TextEditingController(text: v('shipDist15_20'));
    final dOver20 = TextEditingController(text: v('shipExtraPerKm'));

    final w0_1 = TextEditingController(text: v('shipWt0_1'));
    final w1_5 = TextEditingController(text: v('shipWt1_5'));
    final w5_10 = TextEditingController(text: v('shipWt5_10'));
    final w10_20 = TextEditingController(text: v('shipWt10_20'));
    final commPct = TextEditingController(text: v('shipCommPct'));

    final peakPct = TextEditingController(text: v('shipPeakPct'));
    final rainPct = TextEditingController(text: v('shipRainPct'));
    final busyPct = TextEditingController(text: v('shipBusyPct'));
    final freeWait = TextEditingController(text: v('shipFreeWait'));
    final waitRate = TextEditingController(text: v('shipWaitRate'));
    final cancelFee = TextEditingController(text: v('shipCancelFee'));

    bool isPeak = cfg['shipPeakOn'] == true;
    bool isRain = cfg['shipRainOn'] == true;
    bool isBusy = cfg['shipBusyOn'] == true;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('تسعيرة قسم الشحن (اشحن لي)'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('أولاً: شرائح المسافة (ج):',
                      style: TextStyle(fontWeight: FontWeight.bold, color: kPrimary)),
                  const SizedBox(height: 6),
                  _numField(d0_3, 'حتى 3 كم (ج)'),
                  _numField(d3_5, 'من 3 إلى 5 كم (ج)'),
                  _numField(d5_10, 'من 5 إلى 10 كم (ج)'),
                  _numField(d10_15, 'من 10 إلى 15 كم (ج)'),
                  _numField(d15_20, 'من 15 إلى 20 كم (ج)'),
                  _numField(dOver20, 'سعر الكيلو الإضافي بعد 20 كم (ج)'),
                  const Divider(),
                  const Text('ثانياً: إضافات الوزن (ج):',
                      style: TextStyle(fontWeight: FontWeight.bold, color: kPrimary)),
                  const SizedBox(height: 6),
                  _numField(w0_1, 'وزن حتى 1 كجم (ج)'),
                  _numField(w1_5, 'وزن من 1 إلى 5 كجم (ج)'),
                  _numField(w5_10, 'وزن من 5 إلى 10 كجم (ج)'),
                  _numField(w10_20, 'وزن من 10 إلى 20 كجم (ج)'),
                  _numField(commPct, 'نسبة عمولة التطبيق على الشحن %'),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تشغيل وقت الذروة للشحن'),
                    value: isPeak,
                    onChanged: (val) => setSt(() => isPeak = val),
                  ),
                  _numField(peakPct, 'نسبة زيادة الذروة للشحن %'),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تشغيل وقت المطر للشحن'),
                    value: isRain,
                    onChanged: (val) => setSt(() => isRain = val),
                  ),
                  _numField(rainPct, 'نسبة زيادة المطر للشحن %'),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تشغيل الزحام/الضغط للشحن'),
                    value: isBusy,
                    onChanged: (val) => setSt(() => isBusy = val),
                  ),
                  _numField(busyPct, 'نسبة زيادة الزحام للشحن %'),
                  const Divider(),
                  _numField(freeWait, 'دقائق الانتظار المجانية للشحن'),
                  _numField(waitRate, 'سعر دقيقة الانتظار للشحن (ج)'),
                  _numField(cancelFee, 'تعويض إلغاء الشحنة بعد الوصول (ج)'),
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
                    'shipDist0_3': double.tryParse(d0_3.text) ?? 0,
                    'shipDist3_5': double.tryParse(d3_5.text) ?? 0,
                    'shipDist5_10': double.tryParse(d5_10.text) ?? 0,
                    'shipDist10_15': double.tryParse(d10_15.text) ?? 0,
                    'shipDist15_20': double.tryParse(d15_20.text) ?? 0,
                    'shipExtraPerKm': double.tryParse(dOver20.text) ?? 0,
                    'shipWt0_1': double.tryParse(w0_1.text) ?? 0,
                    'shipWt1_5': double.tryParse(w1_5.text) ?? 0,
                    'shipWt5_10': double.tryParse(w5_10.text) ?? 0,
                    'shipWt10_20': double.tryParse(w10_20.text) ?? 0,
                    'shipCommPct': double.tryParse(commPct.text) ?? 0,
                    'shipPeakOn': isPeak,
                    'shipPeakPct': double.tryParse(peakPct.text) ?? 0,
                    'shipRainOn': isRain,
                    'shipRainPct': double.tryParse(rainPct.text) ?? 0,
                    'shipBusyOn': isBusy,
                    'shipBusyPct': double.tryParse(busyPct.text) ?? 0,
                    'shipFreeWait': int.tryParse(freeWait.text) ?? 0,
                    'shipWaitRate': double.tryParse(waitRate.text) ?? 0,
                    'shipCancelFee': double.tryParse(cancelFee.text) ?? 0,
                  }, SetOptions(merge: true));
                  if (ctx.mounted) Navigator.pop(ctx);
                  snack(context, 'تم حفظ تسعيرة قسم الشحن');
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
    }
  
  static Future<void> _editTextsAndNumbers(
      BuildContext context, Map<String, dynamic> cfg) async {
    final comm = TextEditingController(
        text: (cfg['adminCommissionPercent'] ?? 15).toString());
    final bonusT = TextEditingController(
        text: (cfg['dailyBonusTarget'] ?? 15).toString());
    final bonusA = TextEditingController(
        text: (cfg['dailyBonusAmount'] ?? 50).toString());
    final wa1 = TextEditingController(
        text: (cfg['supportWhatsapp'] ?? '01275232580').toString());
    final wa2 = TextEditingController(
        text: (cfg['supportWhatsapp2'] ?? '').toString());
    final vc = TextEditingController(
        text: (cfg['vodafoneCashNumber'] ?? '01108575627').toString());
    final md =
        TextEditingController(text: (cfg['maxDriverDebt'] ?? 100).toString());
    final abt =
        TextEditingController(text: (cfg['aboutText'] ?? '').toString());
    final cInst = TextEditingController(
        text: (cfg['clientInstructionsText'] ?? '').toString());
    final dInst = TextEditingController(
        text: (cfg['driverInstructionsText'] ?? '').toString());
    final driveC = TextEditingController(text: (cfg['appDriveLink'] ?? '').toString());
    final verC = TextEditingController(text: (cfg['minAppVersion'] ?? 1).toString());
    
    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('عمولة المندوب والأرقام والنصوص'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: comm,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'نسبة عمولة الإدارة من المندوب (%)')),
                TextField(
                    controller: bonusT,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'تارجت البونص اليومي (رحلات)')),
                TextField(
                    controller: bonusA,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'قيمة البونص اليومي (ج)')),
                TextField(
                    controller: wa1,
                    decoration: const InputDecoration(labelText: 'واتساب 1')),
                TextField(
                    controller: wa2,
                    decoration:
                        const InputDecoration(labelText: 'واتساب 2 إضافي')),
                TextField(controller: driveC, decoration: const InputDecoration(labelText: 'رابط التطبيق على Google Drive (للـ QR والتحديث)')),
                TextField(controller: verC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'رقم التحديث الإجباري (مثلاً 2 يجبر الكل يحدث)')),     
                TextField(
                    controller: vc,
                    decoration:
                        const InputDecoration(labelText: 'رقم المحفظة')),
                TextField(
                    controller: md,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'الحد العام للمديونية')),
                TextField(
                    controller: abt,
                    maxLines: 2,
                    decoration:
                        const InputDecoration(labelText: 'نص حول المنصة')),
                TextField(
                    controller: cInst,
                    maxLines: 2,
                    decoration:
                        const InputDecoration(labelText: 'إرشادات العميل')),
                TextField(
                    controller: dInst,
                    maxLines: 2,
                    decoration:
                        const InputDecoration(labelText: 'إرشادات الكابتن')),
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
                  'adminCommissionPercent':
                      double.tryParse(comm.text) ?? 15,
                  'dailyBonusTarget': int.tryParse(bonusT.text) ?? 15,
                  'dailyBonusAmount': double.tryParse(bonusA.text) ?? 50,
                  'supportWhatsapp': wa1.text.trim(),
                  'supportWhatsapp2': wa2.text.trim(),
                  'vodafoneCashNumber': vc.text.trim(),
                  if (driveC.text.trim().isNotEmpty) 'appDriveLink': driveC.text.trim(),
                  'minAppVersion': int.tryParse(verC.text) ?? 1, 
                  'maxDriverDebt': double.tryParse(md.text) ?? 100,
                  if (abt.text.trim().isNotEmpty) 'aboutText': abt.text.trim(),
                  if (cInst.text.trim().isNotEmpty)
                    'clientInstructionsText': cInst.text.trim(),
                  if (dInst.text.trim().isNotEmpty)
                    'driverInstructionsText': dInst.text.trim(),
                }, SetOptions(merge: true));
                if (ctx.mounted) Navigator.pop(ctx);
                snack(context, 'تم التحديث على جميع التطبيقات');
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

    static Future<void> _addCategory(BuildContext context) async {
    await AdminCatalogManager.showCategoriesManagerDialog(context);
  }

  static Widget buildSupportAndSupervisorsTab({
    required BuildContext context,
    required bool isOwner,
    required bool canSupport,
    required String todayKey,
    required VoidCallback onRefresh,
  }) {
    return RefreshIndicator(
      color: kPrimary,
      onRefresh: () async => onRefresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        children: [
          if (isOwner) ...[
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14)),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('إضافة مشرف جديد وتحديد صلاحياته'),
              onPressed: () => _supervisorDialog(context),
            ),
            const SizedBox(height: 10),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('supervisors')
                  .snapshots(),
              builder: (context, snap) {
                final docs = snap.data?.docs ?? [];
                return Column(
                  children: docs.map((doc) {
                    final m = doc.data() as Map<String, dynamic>;
                    final daily =
                        Map<String, dynamic>.from(m['dailyReports'] ?? {});
                    final rep =
                        Map<String, dynamic>.from(daily[todayKey] ?? {});
                    final mins =
                        (((rep['workSeconds'] ?? 0) as num).toInt()) ~/ 60;
                    return Card(
                      color: kCardPink,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${m['name'] ?? ''} (${doc.id})',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: kPrimary)),
                            Text(
                                'اليوم: $mins دقيقة | طلبات: ${rep['ordersHandled'] ?? 0} | كباتن: ${rep['driversApproved'] ?? 0}'),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.blue.shade800,
                                      foregroundColor: Colors.white),
                                  icon:
                                      const Icon(Icons.location_on, size: 16),
                                  label: const Text('تتبع موقع المشرف'),
                         onPressed: () => openMapLocation(
                      context,
                      m['lat'],
                      m['lng'],
                      label: 'بث مباشر: ${m['name'] ?? 'المشرف'}',
                      collection: 'supervisors',
                      docId: doc.id,
                    ),
                                ),
                                   ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.deepPurple,
                                      foregroundColor: Colors.white),
                                  icon: const Icon(Icons.history_edu, size: 16),
                                  label: const Text('سجل نشاطه'),
                                  onPressed: () => showSupervisorActivityDialog(
                                    context,
                                    doc.id,
                                    (m['name'] ?? 'المشرف').toString(),
                                  ),
                                ),
                         if (isOwner) ...[
                          OutlinedButton.icon(
                            icon: const Icon(Icons.security, size: 16),
                            label: const Text('الصلاحيات'),
                            onPressed: () => _supervisorDialog(context,
                                id: doc.id, data: m),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: (m['isActive'] == false)
                                  ? Colors.green
                                  : Colors.orange.shade800,
                            ),
                            icon: Icon(
                              (m['isActive'] == false)
                                  ? Icons.check_circle
                                  : Icons.block,
                              size: 16,
                            ),
                            label: Text((m['isActive'] == false)
                                ? 'فك الحظر'
                                : 'حظر المشرف'),
                            onPressed: () async {
                              final currentActive = m['isActive'] != false;
                              await doc.reference
                                  .update({'isActive': !currentActive});
                              if (context.mounted) {
                                snack(
                                    context,
                                    currentActive
                                        ? 'تم حظر المشرف وإيقاف حسابه'
                                        : 'تم فك الحظر عن المشرف');
                              }
                            },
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
                                    title: const Text('تأكيد حذف المشرف'),
                                    content: Text(
                                        'هل أنت متأكد من حذف المشرف "${m['name'] ?? ''}" نهائياً؟ لا يمكن التراجع عن هذا الإجراء.'),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, false),
                                        child: const Text('إلغاء'),
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.red,
                                          foregroundColor: Colors.white,
                                        ),
                                        onPressed: () =>
                                            Navigator.pop(ctx, true),
                                        child: const Text('نعم، حذف'),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                              if (confirm == true) {
                                await doc.reference.delete();
                                if (context.mounted) {
                                  snack(context, 'تم حذف المشرف نهائياً');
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
            const Divider(height: 24),
          ],
           if (canSupport) ...[
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('admin_notifications')
                    .where('isRead', isEqualTo: false)
                    .snapshots(),
                builder: (context, nSnap) {
                  final notes = nSnap.data?.docs ?? [];
                  if (notes.isEmpty) return const SizedBox.shrink();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.orange.shade700),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('تنبيهات السداد والإدارة (${notes.length}):',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.deepOrange)),
                        ...notes.map((nd) {
                          final ndata = nd.data() as Map<String, dynamic>;
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.notifications_active, color: Colors.deepOrange),
                            title: Text(ndata['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            subtitle: Text(ndata['body']?.toString() ?? '', style: const TextStyle(fontSize: 11)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'تمت القراءة',
                                  icon: const Icon(Icons.check_circle, color: Colors.green),
                                  onPressed: () => nd.reference.update({'isRead': true}),
                                ),
                                if (isOwner)
                                  IconButton(
                                    tooltip: 'حذف نهائي (للمدير فقط)',
                                    icon: const Icon(Icons.delete_forever, color: Colors.red),
                                    onPressed: () async {
                                      await nd.reference.delete();
                                      if (context.mounted) {
                                        snack(context, 'تم حذف التنبيه نهائياً');
                                      }
                                    },
                                  ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  );
                },
              ),
              if (isOwner)
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('offer_package_requests')
                      .where('status', isEqualTo: 'pending')
                      .snapshots(),
                  builder: (context, pkgSnap) {
                    final reqs = pkgSnap.data?.docs ?? [];
                    if (reqs.isEmpty) return const SizedBox.shrink();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.purple.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: kPrimary),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('طلبات شحن باقات عروض المتاجر (${reqs.length}):',
                              style: const TextStyle(fontWeight: FontWeight.bold, color: kPrimary)),
                          ...reqs.map((rDoc) {
                            final r = rDoc.data() as Map<String, dynamic>;
                            final int count = ((r['offersCount'] ?? 5) as num).toInt();
                            final b64 = (r['receiptBase64'] ?? '').toString();
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${r['storeName'] ?? ''} — باقة $count عروض (${r['price'] ?? 0} ج)',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                                    if (b64.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 6),
                                        child: Image.memory(base64Decode(b64), height: 120),
                                      ),
                                    Row(
                                      children: [
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                                          onPressed: () async {
                                            await FirebaseFirestore.instance
                                                .collection('stores')
                                                .doc(r['storeId'].toString())
                                                .set({
                                              'offerCredits': FieldValue.increment(count),
                                            }, SetOptions(merge: true));
                                            await rDoc.reference.update({'status': 'approved'});
                                            if (context.mounted) {
                                              snack(context, 'تم شحن $count عروض للمتجر بنجاح');
                                            }
                                          },
                                          child: const Text('اعتماد وشحن الرصيد'),
                                        ),
                                        const SizedBox(width: 8),
                                        IconButton(
                                          icon: const Icon(Icons.delete, color: Colors.red),
                                          onPressed: () => rDoc.reference.delete(),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    );
                  },
                ),
            _DriversChatSearchSection(),
            const Divider(),
            _StoresChatSearchSection(),
            const Divider(),
            _ClientsDirectoryAndChatSection(isOwner: isOwner),
          ],
        ],
      ),
    );
  }

    static Future<void> _supervisorDialog(BuildContext context,
      {String? id, Map<String, dynamic>? data}) async {
    final nameC =
        TextEditingController(text: (data?['name'] ?? '').toString());
    final phoneC = TextEditingController(text: id ?? '');
    final passC =
        TextEditingController(text: (data?['password'] ?? '').toString());
    final perms = Map<String, dynamic>.from(data?['permissions'] ?? {});
    bool pAll = perms['all'] == true;
    bool pOps = perms['operations'] == true;
    bool pDrv = perms['drivers'] == true;
    bool pStr = perms['stores'] == true;
    bool pPrc = perms['pricing'] == true;
    bool pSup = perms['support'] == true;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text(id == null ? 'إضافة مشرف جديد' : 'تعديل بيانات وصلاحيات المشرف'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameC,
                    decoration: const InputDecoration(labelText: 'اسم المشرف'),
                  ),
                  TextField(
                    controller: phoneC,
                    keyboardType: TextInputType.phone,
                    maxLength: 11,
                    decoration: const InputDecoration(labelText: 'رقم هاتف المشرف (11 رقم)'),
                  ),
                  TextField(
                    controller: passC,
                    decoration: const InputDecoration(labelText: 'كلمة المرور'),
                  ),
                  CheckboxListTile(
                    title: const Text('كل الصلاحيات'),
                    value: pAll,
                    onChanged: (v) => setSt(() => pAll = v ?? false),
                  ),
                  CheckboxListTile(
                    title: const Text('العمليات'),
                    value: pOps,
                    onChanged: (v) => setSt(() => pOps = v ?? false),
                  ),
                  CheckboxListTile(
                    title: const Text('الكباتن والإيصالات'),
                    value: pDrv,
                    onChanged: (v) => setSt(() => pDrv = v ?? false),
                  ),
                  CheckboxListTile(
                    title: const Text('متاجر B2B'),
                    value: pStr,
                    onChanged: (v) => setSt(() => pStr = v ?? false),
                  ),
                  CheckboxListTile(
                    title: const Text('التسعير والإعلانات'),
                    value: pPrc,
                    onChanged: (v) => setSt(() => pPrc = v ?? false),
                  ),
                  CheckboxListTile(
                    title: const Text('الدعم الفني'),
                    value: pSup,
                    onChanged: (v) => setSt(() => pSup = v ?? false),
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
                    backgroundColor: kPrimary, foregroundColor: Colors.white),
                onPressed: () async {
                  final ph = phoneC.text.trim();
                  if (ph.length < 11 || nameC.text.trim().isEmpty) {
                    snack(context, 'أدخل اسم المشرف ورقم هاتف من 11 رقماً', isError: true);
                    return;
                  }
                  final payload = <String, dynamic>{
                    'name': nameC.text.trim(),
                    'phone': ph,
                    'password': passC.text.trim(),
                    'isActive': data?['isActive'] ?? true,
                    'permissions': {
                      'all': pAll,
                      'operations': pOps,
                      'drivers': pDrv,
                      'stores': pStr,
                      'pricing': pPrc,
                      'support': pSup,
                    },
                  };
                  if (id != null && id != ph) {
                    if (data?['dailyReports'] != null) {
                      payload['dailyReports'] = data!['dailyReports'];
                    }
                    await FirebaseFirestore.instance
                        .collection('supervisors')
                        .doc(ph)
                        .set(payload, SetOptions(merge: true));
                    await FirebaseFirestore.instance
                        .collection('supervisors')
                        .doc(id)
                        .delete();
                  } else {
                    await FirebaseFirestore.instance
                        .collection('supervisors')
                        .doc(ph)
                        .set(payload, SetOptions(merge: true));
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                  snack(context, 'تم حفظ بيانات المشرف وصلاحياته');
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
  }
      static Future<void> manageStoreMenuDialog(
      BuildContext context, String storeId, String storeName) async {
    final itemNameCtrl = TextEditingController();
    final itemPriceCtrl = TextEditingController();
    String? pickedImgB64;

    Future<void> pickMenuImg(ImageSource src, StateSetter setSt) async {
      final f = await ImagePicker().pickImage(
        source: src,
        imageQuality: 50,
        maxWidth: 700,
      );
      if (f == null) return;
      final bytes = await File(f.path).readAsBytes();
      setSt(() => pickedImgB64 = base64Encode(bytes));
    }

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text('أصناف ومنتجات: $storeName',
                style: TextStyle(
                    color: kPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 15)),
            content: SizedBox(
              width: double.maxFinite,
              height: 440,
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal.shade800,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('تحديث المنيو والعروض تلقائياً عبر QR المتجر'),
                      onPressed: () => QrMenuScanner.scanAndImportMenu(
                        context: context,
                        storeId: storeId,
                        storeName: storeName,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: itemNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'اسم الصنف / الدواء',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: itemPriceCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'السعر (ج)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.camera_alt, size: 17),
                          label: const Text('كاميرا', style: TextStyle(fontSize: 12)),
                          onPressed: () => pickMenuImg(ImageSource.camera, setSt),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.photo_library, size: 17),
                          label: const Text('استوديو', style: TextStyle(fontSize: 12)),
                          onPressed: () => pickMenuImg(ImageSource.gallery, setSt),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kPrimary,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('إضافة'),
                        onPressed: () async {
                          final name = itemNameCtrl.text.trim();
                          final price =
                              double.tryParse(itemPriceCtrl.text.trim()) ?? 0;
                          if (name.isEmpty || price <= 0) return;
                          await FirebaseFirestore.instance
                              .collection('stores')
                              .doc(storeId)
                              .collection('menu_items')
                              .add({
                            'name': name,
                            'price': price,
                            'imageBase64': pickedImgB64 ?? '',
                            'isAvailable': true,
                            'createdAt': FieldValue.serverTimestamp(),
                          });
                          itemNameCtrl.clear();
                          itemPriceCtrl.clear();
                          setSt(() => pickedImgB64 = null);
                        },
                      ),
                    ],
                  ),
                  if (pickedImgB64 != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              base64Decode(pickedImgB64!),
                              width: 46,
                              height: 46,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text('تم اختيار صورة الصنف ✅',
                              style: TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12)),
                        ],
                      ),
                    ),
                  const Divider(height: 14),
                  Expanded(
                    child: StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('stores')
                          .doc(storeId)
                          .collection('menu_items')
                          .orderBy('createdAt', descending: true)
                          .snapshots(),
                      builder: (context, snap) {
                        if (!snap.hasData) {
                          return Center(
                              child:
                                  CircularProgressIndicator(color: kPrimary));
                        }
                        final items = snap.data!.docs;
                        if (items.isEmpty) {
                          return const Center(
                            child: Text(
                              'لا توجد أصناف مسجلة لهذا المتجر بعد',
                              style: TextStyle(color: Colors.black54),
                            ),
                          );
                        }
                        return ListView.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, i) {
                            final itemDoc = items[i];
                            final data =
                                itemDoc.data() as Map<String, dynamic>;
                            final imgB64 =
                                (data['imageBase64'] ?? '').toString();
                            return ListTile(
                              dense: true,
                              leading: imgB64.isNotEmpty
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.memory(
                                        base64Decode(imgB64),
                                        width: 44,
                                        height: 44,
                                        fit: BoxFit.cover,
                                      ),
                                    )
                                  : Icon(Icons.shopping_bag, color: kPrimary),
                              title: Text(
                                (data['name'] ?? '').toString(),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                '${data['price'] ?? 0} ج.م',
                                style: TextStyle(color: kPrimary),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete,
                                    color: Colors.red, size: 20),
                                onPressed: () => itemDoc.reference.delete(),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: kPrimary, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إغلاق'),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  static Future<void> showDriverActivityDialog(
      BuildContext context, String driverId, String driverName) async {
    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('سجل نشاط الكابتن: $driverName',
              style: const TextStyle(color: kPrimary, fontWeight: FontWeight.bold, fontSize: 15)),
          content: SizedBox(
            width: double.maxFinite,
            height: 380,
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('drivers')
                  .doc(driverId)
                  .collection('daily_logs')
                  .orderBy('createdAt', descending: true)
                  .limit(50)
                  .snapshots(),
              builder: (context, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const Center(child: Text('لا توجد حركات مسجلة لهذا الكابتن بعد'));
                }
                return ListView.separated(
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final m = docs[i].data() as Map<String, dynamic>;
                    return ListTile(
                      dense: true,
                      leading: const Icon(Icons.access_time_filled, color: kPrimary, size: 20),
                      title: Text(m['action']?.toString() ?? '',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      subtitle: Text('${m['dateKey'] ?? ''} | الساعة ${m['timeStr'] ?? ''}\n${m['details'] ?? ''}'),
                    );
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
          ],
        ),
      ),
    );
  }
  
  static Future<void> showSupervisorActivityDialog(
      BuildContext context, String supId, String supName) async {
    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('سجل نشاط المشرف: $supName',
              style: const TextStyle(color: kPrimary, fontWeight: FontWeight.bold, fontSize: 15)),
          content: SizedBox(
            width: double.maxFinite,
            height: 380,
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('supervisors')
                  .doc(supId)
                  .collection('activity_logs')
                  .orderBy('createdAt', descending: true)
                  .limit(50)
                  .snapshots(),
              builder: (context, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const Center(child: Text('لا توجد حركات مسجلة لهذا المشرف بعد'));
                }
                return ListView.separated(
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final m = docs[i].data() as Map<String, dynamic>;
                    return ListTile(
                      dense: true,
                      leading: const Icon(Icons.admin_panel_settings, color: Colors.deepPurple, size: 20),
                      title: Text(m['action']?.toString() ?? '',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      subtitle: Text('${m['dateKey'] ?? ''} | الساعة ${m['timeStr'] ?? ''}'),
                    );
                  },
                );
              },
            ),
          ),
          actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
          ],
        ),
      ),
    );
  }
}

class _ClientsDirectoryAndChatSection extends StatefulWidget {
  final bool isOwner;
  const _ClientsDirectoryAndChatSection({required this.isOwner});

  @override
  State<_ClientsDirectoryAndChatSection> createState() =>
      _ClientsDirectoryAndChatSectionState();
}

class _ClientsDirectoryAndChatSectionState
    extends State<_ClientsDirectoryAndChatSection> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'العملاء المسجلون وشات الدعم:',
          style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFFD81B60),
              fontSize: 15),
        ),
        const SizedBox(height: 8),
        TextField(
          onChanged: (v) => setState(() => _q = v.trim()),
          decoration: InputDecoration(
            hintText: 'ابحث عن عميل بالاسم أو رقم الموبايل...',
            prefixIcon: const Icon(Icons.search, color: Color(0xFF880E4F)),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 8),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('clients').snapshots(),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final docs = snap.data!.docs.where((d) {
              final m = d.data() as Map<String, dynamic>;
              if (_q.isEmpty) return true;
              final nm = (m['name'] ?? '').toString().toLowerCase();
              final ph = '${d.id} ${m['phone'] ?? ''}';
              return nm.contains(_q.toLowerCase()) || ph.contains(_q);
            }).toList();

            if (docs.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: Text('لا يوجد عملاء مطابقون للبحث'),
              );
            }

            return Column(
              children: docs.map((d) {
                final m = d.data() as Map<String, dynamic>;
                final name = (m['name'] ?? 'عميل').toString();
                final phone = (m['phone'] ?? d.id).toString();
                final pts = m['points'] ?? 0;
                final cancelDebt = m['pendingCancelFee'] ?? 0;
                final isBlocked = m['isBlocked'] == true;
                return Card(
                  color: isBlocked ? Colors.red.shade50 : Colors.white,
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFFCE4EC),
                      child: Icon(Icons.person, color: Color(0xFFD81B60)),
                    ),
                    title: Text('$name ($phone)',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      'النقاط: $pts | غرامة إلغاء معلقة: $cancelDebt ج',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'فتح شات العميل',
                          icon: const Icon(Icons.chat, color: Color(0xFF880E4F)),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AdminChatScreen(
                                chatDocPath: 'support_chats/${d.id}/messages',
                                title: 'عميل: $name ($phone)',
                              ),
                            ),
                          ),
                        ),
                        if (widget.isOwner) ...[
                          IconButton(
                            tooltip: isBlocked ? 'فك حظر العميل' : 'حظر العميل',
                            icon: Icon(
                              isBlocked ? Icons.lock_open : Icons.block,
                              color: isBlocked ? Colors.green : Colors.orange,
                            ),
                            onPressed: () => d.reference
                                .update({'isBlocked': !isBlocked}),
                          ),
                          IconButton(
                            tooltip: 'حذف العميل نهائياً',
                            icon: const Icon(Icons.delete_forever,
                                color: Colors.red),
                            onPressed: () => d.reference.delete(),
                          ),
                        ],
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
class _DriversChatSearchSection extends StatefulWidget {
  @override
  State<_DriversChatSearchSection> createState() =>
      _DriversChatSearchSectionState();
}

class _DriversChatSearchSectionState extends State<_DriversChatSearchSection> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('شات دعم الكباتن:',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF880E4F),
                fontSize: 15)),
        const SizedBox(height: 6),
        TextField(
          onChanged: (v) => setState(() => _q = v.trim()),
          decoration: InputDecoration(
            hintText: 'ابحث عن كابتن بالاسم أو رقم الموبايل...',
            prefixIcon: const Icon(Icons.search, color: Color(0xFF880E4F)),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 6),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('drivers').snapshots(),
          builder: (context, snap) {
            final docs = (snap.data?.docs ?? []).where((d) {
              final m = d.data() as Map<String, dynamic>;
              final hiddenAt = m['chatHiddenAt'] as Timestamp?;
              final lastMsgAt = m['lastSupportMsgAt'] as Timestamp?;
              if (hiddenAt != null &&
                  (lastMsgAt == null ||
                      lastMsgAt.millisecondsSinceEpoch <=
                          hiddenAt.millisecondsSinceEpoch)) {
                return false;
              }
              if (_q.isEmpty) return true;
              final nm = (m['name'] ?? '').toString().toLowerCase();
              return nm.contains(_q.toLowerCase()) || d.id.contains(_q);
            }).toList();
            return Column(
              children: docs.map((d) {
                final m = d.data() as Map<String, dynamic>;
                final titleStr = '${m['name'] ?? 'كابتن'} (${d.id})';
                return Card(
                  color: Colors.white,
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFFCE4EC),
                      child: Icon(Icons.two_wheeler, color: Color(0xFF880E4F)),
                    ),
                    title: Text(titleStr,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () async {
                        final msgs = await FirebaseFirestore.instance
                            .collection('driver_support')
                            .doc(d.id)
                            .collection('messages')
                            .get();
                        for (final msgDoc in msgs.docs) {
                          await msgDoc.reference.delete();
                        }
                        await d.reference.set({
                          'chatHiddenAt': FieldValue.serverTimestamp(),
                        }, SetOptions(merge: true));
                      },
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AdminChatScreen(
                          chatDocPath: 'driver_support/${d.id}/messages',
                          title: 'دعم: $titleStr',
                        ),
                      ),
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

class _StoresChatSearchSection extends StatefulWidget {
  @override
  State<_StoresChatSearchSection> createState() =>
      _StoresChatSearchSectionState();
}

class _StoresChatSearchSectionState extends State<_StoresChatSearchSection> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('شات دعم متاجر B2B:',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.teal,
                fontSize: 15)),
        const SizedBox(height: 6),
        TextField(
          onChanged: (v) => setState(() => _q = v.trim()),
          decoration: InputDecoration(
            hintText: 'ابحث عن متجر أو صيدلية بالاسم أو الرقم...',
            prefixIcon: const Icon(Icons.search, color: Colors.teal),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 6),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('stores').snapshots(),
          builder: (context, snap) {
            final docs = (snap.data?.docs ?? []).where((d) {
              final m = d.data() as Map<String, dynamic>;
              if (_q.isEmpty) return true;
              final nm = (m['name'] ?? '').toString().toLowerCase();
              final ph = '${m['phone'] ?? ''} ${d.id}';
              return nm.contains(_q.toLowerCase()) || ph.contains(_q);
            }).toList();
            return Column(
              children: docs.map((d) {
                final m = d.data() as Map<String, dynamic>;
                final titleStr =
                    '${m['name'] ?? 'متجر'} (${m['phone'] ?? d.id})';
                return Card(
                  color: Colors.white,
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE0F2F1),
                      child: Icon(Icons.store, color: Colors.teal),
                    ),
                    title: Text(titleStr,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AdminChatScreen(
                          chatDocPath: 'store_support/${d.id}/messages',
                          title: 'متجر: $titleStr',
                        ),
                      ),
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
