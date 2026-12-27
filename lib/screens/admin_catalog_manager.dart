import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:io';
import 'package:image_picker/image_picker.dart';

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
                          IconButton(
                            tooltip: 'تسعيرة خاصة لهذا القسم',
                            icon: const Icon(Icons.price_change, color: kPrimary, size: 20),
                            onPressed: () {
                              final catName = (data['name'] ?? '').toString();
                              final baseKmC = TextEditingController(text: (data['customFreeKm'] ?? '').toString());
                              final baseFareC = TextEditingController(text: (data['customBaseFare'] ?? '').toString());
                              final perKmC = TextEditingController(text: (data['customPerKm'] ?? '').toString());
                              final drvShareC = TextEditingController(text: (data['customDriverBase'] ?? '').toString());
                              showDialog(
                                context: context,
                                builder: (pCtx) => Directionality(
                                  textDirection: TextDirection.rtl,
                                  child: AlertDialog(
                                    title: Text('تسعيرة قسم: $catName', style: const TextStyle(color: kPrimary, fontSize: 15, fontWeight: FontWeight.bold)),
                                    content: SingleChildScrollView(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Text('اترك الحقول فارغة لاستخدام تسعيرة الطلبات العامة', style: TextStyle(fontSize: 11, color: Colors.black54)),
                                          const SizedBox(height: 8),
                                          TextField(controller: baseKmC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'كيلومترات البداية', border: OutlineInputBorder())),
                                          const SizedBox(height: 8),
                                          TextField(controller: baseFareC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر فتح العداد للعميل (ج)', border: OutlineInputBorder())),
                                          const SizedBox(height: 8),
                                          TextField(controller: drvShareC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'نصيب المندوب من البداية (ج)', border: OutlineInputBorder())),
                                          const SizedBox(height: 8),
                                          TextField(controller: perKmC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر الكيلو الإضافي (ج)', border: OutlineInputBorder())),
                                        ],
                                      ),
                                    ),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(pCtx), child: const Text('إلغاء')),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
                                        onPressed: () async {
                                          await d.reference.update({
                                            'customFreeKm': double.tryParse(baseKmC.text.trim()),
                                            'customBaseFare': double.tryParse(baseFareC.text.trim()),
                                            'customDriverBase': double.tryParse(drvShareC.text.trim()),
                                            'customPerKm': double.tryParse(perKmC.text.trim()),
                                          });
                                          if (pCtx.mounted) Navigator.pop(pCtx);
                                          _snack(context, 'تم حفظ التسعيرة الخاصة لقسم $catName');
                                        },
                                        child: const Text('حفظ'),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          Switch(
                            value: active,
                            activeColor: kPrimary,
                            onChanged: (v) => d.reference.update({'isActive': v}),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                            onPressed: () => d.reference.delete(),
                          ),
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
    final passCtrl = TextEditingController(text: existingData?['password']?.toString() ?? '');
    final govCtrl = TextEditingController(text: existingData?['governorate']?.toString() ?? 'القاهرة');
    final zoneCtrl = TextEditingController(text: existingData?['zone']?.toString() ?? 'مدينة نصر');
    final addrCtrl = TextEditingController(text: existingData?['address']?.toString() ?? '');
    final prepCtrl = TextEditingController(text: (existingData?['prepMinutes'] ?? 20).toString());
    final commValCtrl = TextEditingController(text: (existingData?['commissionValue'] ?? 10).toString());
    final vatCtrl = TextEditingController(text: (existingData?['vatRate'] ?? 14).toString());

    String selectedCategory = existingData?['category']?.toString() ?? 'مطاعم';
    String selectedIcon = existingData?['iconKey']?.toString() ?? 'restaurant';
    String commissionType = existingData?['commissionType']?.toString() ?? 'percent'; // percent | fixed
    bool isB2B = existingData?['isB2B'] == true;
    bool isOpen = existingData?['isOpen'] != false;
    List<String> assignedDrivers = List<String>.from(existingData?['assignedDrivers'] ?? []);
    String contractB64 = (existingData?['contractBase64'] ?? '').toString();
       
    final customSnap = await FirebaseFirestore.instance.collection('custom_categories').get();
    final List<String> allCategories = ['مطاعم', 'سوبرماركت', 'صيدليات'];
    for (final d in customSnap.docs) {
      final n = (d.data()['name'] ?? '').toString().trim();
      if (n.isNotEmpty && !allCategories.contains(n)) allCategories.add(n);
    }
    if (!allCategories.contains(selectedCategory)) allCategories.add(selectedCategory);

    // جلب المناديب المعتمدين لإمكانية تخصيصهم للـ B2B مستقبلاً
    final driversSnap = await FirebaseFirestore.instance.collection('drivers').where('isApproved', isEqualTo: true).get();

    if (!context.mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text(isEdit ? 'تعديل بيانات المتجر والحساب' : 'إضافة متجر / مطعم / صيدلية', style: const TextStyle(color: kPrimary, fontWeight: FontWeight.bold, fontSize: 16)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم المتجر / المطعم *', border: OutlineInputBorder())),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: selectedCategory,
                    decoration: const InputDecoration(labelText: 'القسم التابع له', border: OutlineInputBorder()),
                    items: allCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (v) { if (v != null) setS(() => selectedCategory = v); },
                  ),
                  const SizedBox(height: 8),
                  const Text('أيقونة المتجر:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 58,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: kIconsMap.entries.map((e) {
                        final isSel = selectedIcon == e.key;
                        return GestureDetector(
                          onTap: () => setS(() => selectedIcon = e.key),
                          child: Container(
                            width: 66,
                            margin: const EdgeInsets.only(left: 6),
                            decoration: BoxDecoration(
                              color: isSel ? kPrimary : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: isSel ? kPrimary : Colors.grey.shade300),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(e.value['icon'] as IconData, color: isSel ? Colors.white : (e.value['color'] as Color), size: 20),
                                Text(e.value['label'].toString(), style: TextStyle(fontSize: 10, color: isSel ? Colors.white : Colors.black87)),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم هاتف المتجر (اسم المستخدم)', border: OutlineInputBorder())),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: govCtrl, decoration: const InputDecoration(labelText: 'المحافظة', border: OutlineInputBorder()))),
                      const SizedBox(width: 6),
                      Expanded(child: TextField(controller: zoneCtrl, decoration: const InputDecoration(labelText: 'الزون / الحي', border: OutlineInputBorder()))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'العنوان بالتفصيل', border: OutlineInputBorder())),
                  const SizedBox(height: 8),
                  TextField(controller: prepCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'مدة التجهيز (دقيقة)', border: OutlineInputBorder())),
                                    if (isB2B) ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(foregroundColor: kPrimary, side: const BorderSide(color: kPrimary)),
                            icon: const Icon(Icons.upload_file, size: 18),
                            label: Text(contractB64.isEmpty ? 'رفع صورة العقد / العهدة' : 'تحديث صورة العقد ✓', style: const TextStyle(fontSize: 12)),
                            onPressed: () async {
                              final img = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 50, maxWidth: 900);
                              if (img != null) {
                                final bytes = await File(img.path).readAsBytes();
                                setS(() => contractB64 = base64Encode(bytes));
                              }
                            },
                          ),
                        ),
                        if (contractB64.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          IconButton(
                            tooltip: 'معاينة العقد',
                            icon: const Icon(Icons.visibility, color: Colors.green),
                            onPressed: () {
                              showDialog(
                                context: ctx,
                                builder: (_) => Dialog(
                                  child: InteractiveViewer(child: Image.memory(base64Decode(contractB64))),
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('متجر B2B (تعاقد رسمي وحساب خاص)', style: TextStyle(fontWeight: FontWeight.bold, color: kPrimary)),
                    value: isB2B,
                    activeColor: kPrimary,
                    onChanged: (v) => setS(() => isB2B = v),
                  ),
                  if (isB2B) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: kCardPink, borderRadius: BorderRadius.circular(10), border: Border.all(color: kPrimary.withOpacity(0.3))),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('إعدادات حساب وتعاقد B2B والضرائب:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: kPrimary)),
                          const SizedBox(height: 8),
                          TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'كلمة مرور دخول المتجر *', border: OutlineInputBorder(), fillColor: Colors.white, filled: true)),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            value: commissionType,
                            decoration: const InputDecoration(labelText: 'نظام عمولة الشركة', border: OutlineInputBorder(), fillColor: Colors.white, filled: true),
                            items: const [
                              DropdownMenuItem(value: 'percent', child: Text('نسبة مئوية (%) من قيمة الطلب')),
                              DropdownMenuItem(value: 'fixed', child: Text('مبلغ ثابت (جنيه) على كل طلب')),
                            ],
                            onChanged: (v) { if (v != null) setS(() => commissionType = v); },
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(child: TextField(controller: commValCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: commissionType == 'percent' ? 'نسبة العمولة %' : 'قيمة العمولة ج', border: const OutlineInputBorder(), fillColor: Colors.white, filled: true))),
                              const SizedBox(width: 6),
                              Expanded(child: TextField(controller: vatCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ضريبة ق.م % (VAT)', border: OutlineInputBorder(), fillColor: Colors.white, filled: true))),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text('تخصيص مناديب (اختياري - أولوية نطاق 500 متر):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                          const Text('لو لم يتواجد مندوب مخصص ضمن 500م، يتحول الطلب لأقرب مندوب بالمنطقة.', style: TextStyle(fontSize: 10, color: Colors.black54)),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            children: driversSnap.docs.map((dd) {
                              final dData = dd.data();
                              final dName = (dData['name'] ?? 'مندوب').toString();
                              final selected = assignedDrivers.contains(dd.id);
                              return FilterChip(
                                 label: Text(dName, style: const TextStyle(fontSize: 11)),
                                selected: selected,
                                selectedColor: kPrimary.withOpacity(0.2),
                                onSelected: (val) {
                                  setS(() {
                                    if (val) {
                                      assignedDrivers.add(dd.id);
                                    } else {
                                      assignedDrivers.remove(dd.id);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('المتجر مفتوح حالياً للطلبات'), value: isOpen, activeColor: Colors.green, onChanged: (v) => setS(() => isOpen = v)),
                  if (isEdit)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: kPrimary, side: const BorderSide(color: kPrimary)),
                      icon: const Icon(Icons.restaurant_menu),
                      label: const Text('إدارة أصناف ومنيو هذا المتجر'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        showStoreMenuDialog(context, storeId: docId, storeName: nameCtrl.text.trim());
                      },
                    ),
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
                    'password': passCtrl.text.trim(),
                    'governorate': govCtrl.text.trim(),
                    'zone': zoneCtrl.text.trim(),
                    'address': addrCtrl.text.trim(),
                    'prepMinutes': int.tryParse(prepCtrl.text.trim()) ?? 20,
                    'isB2B': isB2B,
                    'commissionType': commissionType,
                    'commissionValue': double.tryParse(commValCtrl.text.trim()) ?? 0,
                    'vatRate': double.tryParse(vatCtrl.text.trim()) ?? 14,
                    'assignedDrivers': assignedDrivers,
                    'contractBase64': contractB64,
                    'isOpen': isOpen,
                    'isActive': true,
                    'updatedAt': FieldValue.serverTimestamp(),
                  };
                  if (isEdit) {
                    await FirebaseFirestore.instance.collection('stores').doc(docId).update(payload);
                    if (ctx.mounted) Navigator.pop(ctx);
                    _snack(context, 'تم تحديث بيانات المتجر والحساب بنجاح');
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
                                      final url = Uri.parse(
                                      'https://googleapis.com');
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
   // 6. إرسال العروض والإشعارات الترويجية للعملاء حسب المنطقة أو للجميع
  static Future<void> showPromoBroadcastDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    final zoneCtrl = TextEditingController(text: 'الكل');

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إرسال عرض ترويجي للعملاء', style: TextStyle(color: kPrimary, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'عنوان العرض (مثال: توصيل مجاني اليوم!)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: msgCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'تفاصيل العرض أو كود الخصم', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: zoneCtrl,
                  decoration: const InputDecoration(
                    labelText: 'المنطقة المستهدفة (اكتب "الكل" أو اسم الزون مثل: مدينة نصر)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
              icon: const Icon(Icons.campaign),
              label: const Text('نشر العرض الآن'),
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty || msgCtrl.text.trim().isEmpty) return;
                await FirebaseFirestore.instance.collection('app_config').doc('promo_banner').set({
                  'title': titleCtrl.text.trim(),
                  'message': msgCtrl.text.trim(),
                  'targetZone': zoneCtrl.text.trim().isEmpty ? 'الكل' : zoneCtrl.text.trim(),
                  'isActive': true,
                  'updatedAt': FieldValue.serverTimestamp(),
                });
                if (ctx.mounted) Navigator.pop(ctx);
                _snack(context, 'تم نشر العرض الترويجي للعملاء بنجاح!');
              },
            ),
          ],
        ),
      ),
    );
  }
}
