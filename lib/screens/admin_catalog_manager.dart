import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class AdminCatalogManager {
  static const Color kPrimary = Color(0xFF880E4F);
  static const Color kCardPink = Color(0xFFFCE4EC);

  static const Map<String, Map<String, dynamic>> kIconsMap = {
    'restaurant': {'label': 'مطعم', 'icon': Icons.restaurant, 'color': Colors.deepOrange},
    'drinks': {'label': 'مشروبات', 'icon': Icons.local_cafe, 'color': Colors.brown},
    'sweets': {'label': 'حلويات', 'icon': Icons.cake, 'color': Colors.pink},
    'supermarket': {'label': 'سوبرماركت', 'icon': Icons.shopping_cart, 'color': Colors.green},
    'pharmacy': {'label': 'صيدلية', 'icon': Icons.local_pharmacy, 'color': Colors.teal},
    'butcher': {'label': 'جزارة', 'icon': Icons.kebab_dining, 'color': Colors.red},
    'vegetables': {'label': 'خضار', 'icon': Icons.eco, 'color': Colors.lightGreen},
    'electronics': {'label': 'إلكترونيات', 'icon': Icons.devices, 'color': Colors.indigo},
    'clothes': {'label': 'ملابس', 'icon': Icons.checkroom, 'color': Colors.purple},
    'gifts': {'label': 'هدايا', 'icon': Icons.card_giftcard, 'color': Colors.amber},
    'store': {'label': 'متجر', 'icon': Icons.storefront, 'color': kPrimary},
  };

  static IconData getIcon(String? key) {
    return (kIconsMap[key]?['icon'] as IconData?) ?? Icons.storefront;
  }

  static Color getColor(String? key) {
    return (kIconsMap[key]?['color'] as Color?) ?? kPrimary;
  }

  static void _snack(BuildContext context, String msg, {bool isError = false}) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  static Future<void> showCategoriesManagerDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    String selectedIcon = 'drinks';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إدارة الأقسام والأيقونات', style: TextStyle(color: kPrimary, fontWeight: FontWeight.bold)),
            content: SizedBox(
              width: 340,
              height: 440,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'اسم القسم الجديد', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  const Text('اختر أيقونة القسم:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 62,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: kIconsMap.entries.map((e) {
                        final isSel = selectedIcon == e.key;
                        return GestureDetector(
                          onTap: () => setS(() => selectedIcon = e.key),
                          child: Container(
                            width: 70,
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: isSel ? kPrimary : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: isSel ? kPrimary : Colors.grey.shade300),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(e.value['icon'] as IconData, color: isSel ? Colors.white : (e.value['color'] as Color), size: 22),
                                const SizedBox(height: 2),
                                Text(e.value['label'].toString(), maxLines: 1, style: TextStyle(fontSize: 10, color: isSel ? Colors.white : Colors.black87)),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
                    icon: const Icon(Icons.add),
                    label: const Text('إضافة القسم الآن'),
                    onPressed: () async {
                      if (nameCtrl.text.trim().isEmpty) return;
                      await FirebaseFirestore.instance.collection('custom_categories').add({
                        'name': nameCtrl.text.trim(),
                        'iconKey': selectedIcon,
                        'isActive': true,
                        'createdAt': FieldValue.serverTimestamp(),
                      });
                      nameCtrl.clear();
                      _snack(context, 'تم إضافة القسم بأيقونته بنجاح');
                    },
                  ),
                  const Divider(height: 18),
                  Expanded(
                    child: StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance.collection('custom_categories').snapshots(),
                      builder: (context, snap) {
                        final docs = snap.data?.docs ?? [];
                        if (docs.isEmpty) return const Center(child: Text('لا توجد أقسام إضافية بعد'));
                        return ListView.builder(
                          itemCount: docs.length,
                          itemBuilder: (_, i) {
                            final d = docs[i];
                            final data = d.data() as Map<String, dynamic>;
                            final active = data['isActive'] != false;
                            final iconKey = data['iconKey']?.toString() ?? 'store';
                            return Card(
                              color: kCardPink,
                              child: ListTile(
                                dense: true,
                                leading: Icon(getIcon(iconKey), color: getColor(iconKey)),
                                title: Text(data['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Switch(value: active, activeColor: kPrimary, onChanged: (v) => d.reference.update({'isActive': v})),
                                    IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20), onPressed: () => d.reference.delete()),
                                  ],
                                ),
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
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق'))],
          ),
        ),
      ),
    );
  }
  static Future<void> showStoreEditorDialog(
    BuildContext context, {
    String? docId,
    Map<String, dynamic>? existingData,
  }) async {
    final isEdit = docId != null && existingData != null;
    final nameCtrl = TextEditingController(text: existingData?['name']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: existingData?['phone']?.toString() ?? '');
    final govCtrl = TextEditingController(text: existingData?['governorate']?.toString() ?? 'القاهرة');
    final addrCtrl = TextEditingController(text: existingData?['address']?.toString() ?? '');
    final prepCtrl = TextEditingController(text: (existingData?['prepMinutes'] ?? 20).toString());

    String selectedCategory = existingData?['category']?.toString() ?? 'مطاعم';
    String selectedIcon = existingData?['iconKey']?.toString() ?? 'restaurant';
    bool isB2B = existingData?['isB2B'] == true;
    bool isOpen = existingData?['isOpen'] != false;

    final customSnap = await FirebaseFirestore.instance.collection('custom_categories').get();
    final List<String> allCategories = ['مطاعم', 'سوبرماركت', 'صيدليات'];
    for (final d in customSnap.docs) {
      final n = (d.data()['name'] ?? '').toString().trim();
      if (n.isNotEmpty && !allCategories.contains(n)) allCategories.add(n);
    }
    if (!allCategories.contains(selectedCategory)) allCategories.add(selectedCategory);

    if (!context.mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text(isEdit ? 'تعديل بيانات المتجر' : 'إضافة متجر / مطعم / صيدلية', style: const TextStyle(color: kPrimary, fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم المتجر / المطعم *', border: OutlineInputBorder())),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedCategory,
                    decoration: const InputDecoration(labelText: 'القسم التابع له', border: OutlineInputBorder()),
                    items: allCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (v) { if (v != null) setS(() => selectedCategory = v); },
                  ),
                  const SizedBox(height: 10),
                  const Text('أيقونة المتجر:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 60,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: kIconsMap.entries.map((e) {
                        final isSel = selectedIcon == e.key;
                        return GestureDetector(
                          onTap: () => setS(() => selectedIcon = e.key),
                          child: Container(
                            width: 68,
                            margin: const EdgeInsets.only(left: 6),
                            decoration: BoxDecoration(
                              color: isSel ? kPrimary : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: isSel ? kPrimary : Colors.grey.shade300),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(e.value['icon'] as IconData, color: isSel ? Colors.white : (e.value['color'] as Color), size: 22),
                                Text(e.value['label'].toString(), style: TextStyle(fontSize: 10, color: isSel ? Colors.white : Colors.black87)),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم هاتف المتجر', border: OutlineInputBorder())),
                  const SizedBox(height: 8),
                  TextField(controller: govCtrl, decoration: const InputDecoration(labelText: 'المحافظة', border: OutlineInputBorder())),
                  const SizedBox(height: 8),
                  TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'العنوان بالتفصيل', border: OutlineInputBorder())),
                  const SizedBox(height: 8),
                  TextField(controller: prepCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'مدة التجهيز (بالدقائق)', border: OutlineInputBorder())),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('متجر B2B (تعاقد خاص)'), value: isB2B, activeColor: kPrimary, onChanged: (v) => setS(() => isB2B = v)),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('المتجر مفتوح حالياً'), value: isOpen, activeColor: Colors.green, onChanged: (v) => setS(() => isOpen = v)),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  final payload = <String, dynamic>{
                    'name': nameCtrl.text.trim(),
                    'category': selectedCategory,
                    'iconKey': selectedIcon,
                    'phone': phoneCtrl.text.trim(),
                    'governorate': govCtrl.text.trim(),
                    'address': addrCtrl.text.trim(),
                    'prepMinutes': int.tryParse(prepCtrl.text.trim()) ?? 20,
                    'isB2B': isB2B,
                    'isOpen': isOpen,
                    'isActive': true,
                    'updatedAt': FieldValue.serverTimestamp(),
                  };
                  if (isEdit) {
                    await FirebaseFirestore.instance.collection('stores').doc(docId).update(payload);
                    if (ctx.mounted) Navigator.pop(ctx);
                    _snack(context, 'تم تحديث بيانات المتجر بنجاح');
                  } else {
                    payload['createdAt'] = FieldValue.serverTimestamp();
                    await FirebaseFirestore.instance.collection('stores').add(payload);
                    if (ctx.mounted) Navigator.pop(ctx);
                    _snack(context, 'تم إضافة المتجر بنجاح');
                  }
                },
                child: Text(isEdit ? 'حفظ التعديلات' : 'إضافة المتجر'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> showStoreMenuDialog(
    BuildContext context, {
    required String storeId,
    required String storeName,
  }) async {
    final itemCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final imgUrlCtrl = TextEditingController();
    String selectedIcon = 'restaurant';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text('أصناف ومنيو: $storeName', style: const TextStyle(color: kPrimary, fontWeight: FontWeight.bold, fontSize: 16)),
            content: SizedBox(
              width: 350,
              height: 480,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(flex: 2, child: TextField(controller: itemCtrl, decoration: const InputDecoration(labelText: 'اسم الصنف *', border: OutlineInputBorder(), isDense: true))),
                      const SizedBox(width: 6),
                      Expanded(child: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر ج *', border: OutlineInputBorder(), isDense: true))),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(controller: imgUrlCtrl, decoration: const InputDecoration(labelText: 'رابط صورة الصنف (اختياري)', border: OutlineInputBorder(), isDense: true)),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: kIconsMap.entries.map((e) {
                        final isSel = selectedIcon == e.key;
                        return GestureDetector(
                          onTap: () => setS(() => selectedIcon = e.key),
                          child: Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(color: isSel ? kPrimary : Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
                            child: Icon(e.value['icon'] as IconData, color: isSel ? Colors.white : (e.value['color'] as Color), size: 20),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade700, foregroundColor: Colors.white),
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text('إضافة الصنف للمنيو'),
                    onPressed: () async {
                      if (itemCtrl.text.trim().isEmpty) return;
                      await FirebaseFirestore.instance.collection('stores').doc(storeId).collection('menu_items').add({
                        'name': itemCtrl.text.trim(),
                        'price': double.tryParse(priceCtrl.text.trim()) ?? 0,
                        'imageUrl': imgUrlCtrl.text.trim(),
                        'iconKey': selectedIcon,
                        'isAvailable': true,
                        'createdAt': FieldValue.serverTimestamp(),
                      });
                      itemCtrl.clear();
                      priceCtrl.clear();
                      imgUrlCtrl.clear();
                      _snack(context, 'تم إضافة الصنف');
                    },
                  ),
                  const Divider(height: 14),
                  Expanded(
                    child: StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance.collection('stores').doc(storeId).collection('menu_items').snapshots(),
                      builder: (context, snap) {
                        final docs = snap.data?.docs ?? [];
                        if (docs.isEmpty) return const Center(child: Text('لا توجد أصناف مضافة لهذا المتجر بعد'));
                        return ListView.builder(
                          itemCount: docs.length,
                          itemBuilder: (_, i) {
                            final d = docs[i];
                            final data = d.data() as Map<String, dynamic>;
                            final avail = data['isAvailable'] != false;
                            final iconKey = data['iconKey']?.toString() ?? 'restaurant';
                            return Card(
                              color: avail ? kCardPink : Colors.grey.shade200,
                              child: ListTile(
                                dense: true,
                                leading: Icon(getIcon(iconKey), color: getColor(iconKey)),
                                title: Text('${data['name']} - ${data['price']} ج', style: TextStyle(fontWeight: FontWeight.bold, decoration: avail ? null : TextDecoration.lineThrough)),
                                subtitle: Text(avail ? 'متاح للطلب' : 'خلصان / غير متاح', style: TextStyle(fontSize: 11, color: avail ? Colors.green.shade800 : Colors.red)),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Switch(value: avail, activeColor: Colors.green, onChanged: (v) => d.reference.update({'isAvailable': v})),
                                    IconButton(icon: const Icon(Icons.delete, color: Colors.red, size: 18), onPressed: () => d.reference.delete()),
                                  ],
                                ),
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
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('تم'))],
          ),
        ),
      ),
    );
  }

  static Future<void> showBulkImportDialog(BuildContext context) async {
    final areaCtrl = TextEditingController(text: 'المقطم القاهرة');
    final apiKeyCtrl = TextEditingController();
    final csvCtrl = TextEditingController();
    String selectedCategory = 'مطاعم';
    bool isLoading = false;

    final cfgDoc = await FirebaseFirestore.instance.collection('app_config').doc('general').get();
    if (cfgDoc.exists) apiKeyCtrl.text = (cfgDoc.data()?['googlePlacesApiKey'] ?? '').toString();

    if (!context.mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => DefaultTabController(
        length: 2,
        child: StatefulBuilder(
          builder: (ctx, setS) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              title: const Text('استيراد المتاجر بالجملة', style: TextStyle(color: kPrimary, fontWeight: FontWeight.bold, fontSize: 16)),
              content: SizedBox(
                width: 350,
                height: 390,
                child: Column(
                  children: [
                    const TabBar(
                      labelColor: kPrimary,
                      tabs: [
                        Tab(icon: Icon(Icons.travel_explore), text: 'خرائط جوجل'),
                        Tab(icon: Icon(Icons.table_chart), text: 'لصق CSV'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: TabBarView(
                        children: [
                          SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextField(controller: areaCtrl, decoration: const InputDecoration(labelText: 'اسم المنطقة / الحي', border: OutlineInputBorder())),
                                const SizedBox(height: 8),
                                DropdownButtonFormField<String>(
                                  value: selectedCategory,
                                  decoration: const InputDecoration(labelText: 'نوع النشاط المطلوب', border: OutlineInputBorder()),
                                  items: const [
                                    DropdownMenuItem(value: 'مطاعم', child: Text('مطاعم')),
                                    DropdownMenuItem(value: 'صيدليات', child: Text('صيدليات')),
                                    DropdownMenuItem(value: 'سوبرماركت', child: Text('سوبرماركت')),
                                  ],
                                  onChanged: (v) { if (v != null) setS(() => selectedCategory = v); },
                                ),
                                const SizedBox(height: 8),
                                TextField(controller: apiKeyCtrl, decoration: const InputDecoration(labelText: 'مفتاح Google Places API Key', border: OutlineInputBorder())),
                                const SizedBox(height: 12),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)),
                                  icon: isLoading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.cloud_download),
                                  label: Text(isLoading ? 'جاري الجلب...' : 'جلب وحفظ المتاجر تلقائياً'),
                                  onPressed: isLoading ? null : () async {
                                    final key = apiKeyCtrl.text.trim();
                                    final area = areaCtrl.text.trim();
                                    if (key.isEmpty || area.isEmpty) {
                                      _snack(context, 'أدخل المنطقة ومفتاح API أولاً', isError: true);
                                      return;
                                    }
                                    setS(() => isLoading = true);
                                    try {
                                      await FirebaseFirestore.instance.collection('app_config').doc('general').set({'googlePlacesApiKey': key}, SetOptions(merge: true));
                                      final query = Uri.encodeComponent('$selectedCategory في $area');
                                      final url = Uri.parse('https://googleapis.com');
                                      final res = await http.get(url);
                                      final body = jsonDecode(res.body) as Map<String, dynamic>;
                                      final results = (body['results'] as List?) ?? [];
                                      if (results.isEmpty) {
                                        setS(() => isLoading = false);
                                        _snack(context, 'لا توجد نتائج أو المفتاح غير مفعل', isError: true);
                                        return;
                                      }
                                      final iconKey = selectedCategory == 'صيدليات' ? 'pharmacy' : (selectedCategory == 'سوبرماركت' ? 'supermarket' : 'restaurant');
                                      final batch = FirebaseFirestore.instance.batch();
                                      int count = 0;
                                      for (final r in results) {
                                        batch.set(FirebaseFirestore.instance.collection('stores').doc(), {
                                          'name': r['name'] ?? '',
                                          'category': selectedCategory,
                                          'iconKey': iconKey,
                                          'address': r['formatted_address'] ?? area,
                                          'governorate': area,
                                          'lat': r['geometry']?['location']?['lat'],
                                          'lng': r['geometry']?['location']?['lng'],
                                          'isOpen': true,
                                          'isActive': true,
                                          'isB2B': false,
                                          'createdAt': FieldValue.serverTimestamp(),
                                        });
                                        count++;
                                      }
                                      await batch.commit();
                                      setS(() => isLoading = false);
                                      if (ctx.mounted) Navigator.pop(ctx);
                                      _snack(context, 'تم جلب وحفظ $count متجر من خرائط جوجل!');
                                    } catch (e) {
                                      setS(() => isLoading = false);
                                      _snack(context, 'خطأ: $e', isError: true);
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                          SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text('الصق البيانات: الاسم, القسم, المحافظة, العنوان, الهاتف', style: TextStyle(fontSize: 11)),
                                const SizedBox(height: 6),
                                TextField(controller: csvCtrl, maxLines: 7, decoration: const InputDecoration(hintText: 'مطعم البرنس, مطاعم, القاهرة, إمبابة, 01000000000', border: OutlineInputBorder())),
                                const SizedBox(height: 10),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade700, foregroundColor: Colors.white),
                                  icon: const Icon(Icons.upload_file),
                                  label: const Text('استيراد وحفظ القائمة الآن'),
                                  onPressed: () async {
                                    final lines = csvCtrl.text.trim().split('\n').where((l) => l.trim().isNotEmpty).toList();
                                    if (lines.isEmpty) return;
                                    final batch = FirebaseFirestore.instance.batch();
                                    int count = 0;
                                    for (final line in lines) {
                                      final parts = line.split(',').map((e) => e.trim()).toList();
                                      if (parts.isEmpty || parts[0].isEmpty) continue;
                                      final cat = parts.length > 1 && parts[1].isNotEmpty ? parts[1] : 'مطاعم';
                                      final iconKey = cat.contains('صيدل') ? 'pharmacy' : (cat.contains('سوبر') ? 'supermarket' : 'restaurant');
                                      batch.set(FirebaseFirestore.instance.collection('stores').doc(), {
                                        'name': parts[0],
                                        'category': cat,
                                        'iconKey': iconKey,
                                        'governorate': parts.length > 2 ? parts[2] : 'القاهرة',
                                        'address': parts.length > 3 ? parts[3] : '',
                                        'phone': parts.length > 4 ? parts[4] : '',
                                        'isOpen': true,
                                        'isActive': true,
                                        'isB2B': false,
                                        'createdAt': FieldValue.serverTimestamp(),
                                      });
                                      count++;
                                    }
                                    await batch.commit();
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    _snack(context, 'تم استيراد $count متجر بنجاح!');
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق'))],
            ),
          ),
        ),
      ),
    );
  }

  static Widget buildMaintenanceAndRadarBanner(BuildContext context) {
    return Column(
      children: [
        StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('app_config').doc('general').snapshots(),
          builder: (context, snap) {
            final data = snap.data?.data() as Map<String, dynamic>? ?? {};
            final isMaintenance = data['maintenanceMode'] == true;
            return Card(
              color: isMaintenance ? Colors.red.shade50 : Colors.blueGrey.shade50,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: isMaintenance ? Colors.red : Colors.blueGrey.shade200)),
              child: SwitchListTile(
                title: Text(isMaintenance ? 'وضع الصيانة مفعّل حالياً (التطبيق متوقف)' : 'وضع الصيانة السريع (Maintenance Mode)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: isMaintenance ? Colors.red.shade900 : Colors.black87)),
                subtitle: const Text('تفعيل رسالة التحديث المؤقت للعملاء والكباتن بضغطة زر', style: TextStyle(fontSize: 11)),
                secondary: Icon(Icons.engineering, color: isMaintenance ? Colors.red : kPrimary),
                value: isMaintenance,
                activeColor: Colors.red,
                onChanged: (v) async {
                  await FirebaseFirestore.instance.collection('app_config').doc('general').set({'maintenanceMode': v}, SetOptions(merge: true));
                  _snack(context, v ? 'تم تفعيل وضع الصيانة' : 'تم إيقاف وضع الصيانة وعودة التطبيق للعمل', isError: v);
                },
              ),
            );
          },
        ),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('orders').where('status', whereIn: ['accepted', 'picked_up', 'in_progress']).snapshots(),
          builder: (context, snap) {
            final docs = snap.data?.docs ?? [];
            final now = DateTime.now();
            final delayedOrders = docs.where((d) {
              final data = d.data() as Map<String, dynamic>;
              final ts = data['lastLocationUpdate'] as Timestamp?;
              if (ts == null) return false;
              return now.difference(ts.toDate()).inMinutes >= 10;
            }).toList();
            if (delayedOrders.isEmpty) return const SizedBox.shrink();
            return Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.amber.shade100, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.orange.shade700, width: 1.5)),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Colors.deepOrange, size: 28),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'تنبيه رادار المسار: يوجد ${delayedOrders.length} طلب نشط توقف فيه الكابتن أو انقطع تحديث موقعه لأكثر من 10 دقائق!',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
