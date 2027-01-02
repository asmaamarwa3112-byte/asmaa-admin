import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class QrMenuScanner {
  static const Color kPrimary = Color(0xFF880E4F);

  static Future<void> scanAndImportMenu({
    required BuildContext context,
    required String storeId,
    required String storeName,
  }) async {
    // 1. جلب مفتاح Gemini من إعدادات Firebase (إن وجد)
    String apiKey = '';
    try {
      final cfg = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('master')
          .get();
      apiKey = (cfg.data()?['geminiApiKey'] ?? '').toString().trim();
    } catch (_) {}

    if (apiKey.isEmpty) {
      if (!context.mounted) return;
      apiKey = await _askForApiKeyDialog(context) ?? '';
      if (apiKey.isEmpty) return;
    }

    if (!context.mounted) return;

    // 2. اختيار طريقة المسح: كاميرا QR مباشر أو تصوير منيو ورقي
    final mode = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('تحديث منيو: $storeName',
              style: const TextStyle(color: kPrimary, fontWeight: FontWeight.bold, fontSize: 16)),
          content: const Text(
            'امسح كود QR الخاص بالمتجر لسحب المنيو والعروض اليومية تلقائياً، أو صوّر ورقة المنيو:',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.photo_camera),
              label: const Text('تصوير منيو ورقي'),
              onPressed: () => Navigator.pop(ctx, 'photo'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('مسح QR Code'),
              onPressed: () => Navigator.pop(ctx, 'qr'),
            ),
          ],
        ),
      ),
    );

    if (mode == null || !context.mounted) return;

    String? qrUrl;
    String? imageBase64;

    if (mode == 'qr') {
      qrUrl = await Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (_) => const _QrCameraPage()),
      );
      if (qrUrl == null || qrUrl.isEmpty) return;
    } else {
      final img = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 75);
      if (img == null) return;
      imageBase64 = base64Encode(await File(img.path).readAsBytes());
    }

    if (!context.mounted) return;

    // 3. جاري التحليل والاستخراج بالذكاء الاصطناعي
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(color: kPrimary),
              SizedBox(width: 16),
              Expanded(child: Text('جاري سحب المنيو والعروض من الكود...')),
            ],
          ),
        ),
      ),
    );

    List<Map<String, dynamic>> extractedItems = [];
    try {
      extractedItems = await _extractWithGemini(
        apiKey: apiKey,
        qrUrl: qrUrl,
        imageBase64: imageBase64,
      );
    } catch (e) {
      if (context.mounted) Navigator.pop(context);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر سحب المنيو: $e'), backgroundColor: Colors.red),
        );
      }
      return;
    }

    if (context.mounted) Navigator.pop(context); // إغلاق مؤشر التحميل

    if (extractedItems.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('لم يتم العثور على أصناف وأسعار واضحة في هذا الرابط/الصورة'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (!context.mounted) return;

    // 4. عرض معاينة الأصناف المستخرجة قبل الاعتماد والنشر
    await _showReviewAndSaveDialog(
      context: context,
      storeId: storeId,
      storeName: storeName,
      items: extractedItems,
    );
  }

  static Future<String?> _askForApiKeyDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تفعيل قارئ المنيو الذكي (مرة واحدة)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'أدخل مفتاح Google Gemini API المجاني ليتم حفظه في النظام ويعمل تلقائياً للمدير والمشرفين والمتاجر:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(
                  labelText: 'Gemini API Key (AIza...)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
              onPressed: () async {
                final key = ctrl.text.trim();
                if (key.isEmpty) return;
                await FirebaseFirestore.instance
                    .collection('app_config')
                    .doc('master')
                    .set({'geminiApiKey': key}, SetOptions(merge: true));
                if (ctx.mounted) Navigator.pop(ctx, key);
              },
              child: const Text('حفظ وتشغيل'),
            ),
          ],
        ),
      ),
    );
  }

  static Future<List<Map<String, dynamic>>> _extractWithGemini({
    required String apiKey,
    String? qrUrl,
    String? imageBase64,
  }) async {
    const host = 'generativelanguage.' 'googleapis.com';
    final uri = Uri.https(
      host,
      '/v1beta/models/gemini-2.5-flash:generateContent',
      {'key': apiKey},
    );

    String pageContent = '';
    if (qrUrl != null && qrUrl.startsWith('http')) {
      try {
        final res = await http.get(Uri.parse(qrUrl)).timeout(const Duration(seconds: 10));
        if (res.statusCode == 200) {
          pageContent = res.body;
          if (pageContent.length > 25000) {
            pageContent = pageContent.substring(0, 25000);
          }
        }
      } catch (_) {}
    }

    const prompt = '''
استخرج كل الأصناف والمنتجات والوجبات والعروض اليومية وأسعارها من البيانات المرفقة.
أرجع النتيجة بصيغة JSON Array فقط بدون أي نص إضافي أو علامات markdown، بهذا الشكل بالضبط:
[{"name": "اسم الصنف أو العرض", "price": 50}]
ملاحظات:
- السعر يجب أن يكون رقماً فقط (مثال: 45 أو 120.5).
- إذا كان هناك عرض يومي أضف كلمة (عرض) في بداية اسم الصنف.
- تجاهل أي صنف بدون سعر.
''';

    final List<Map<String, dynamic>> parts = [
      {'text': prompt},
    ];

    if (qrUrl != null) {
      parts.add({'text': 'رابط الـ QR: $qrUrl\nمحتوى الصفحة:\n$pageContent'});
    }
    if (imageBase64 != null) {
      parts.add({
        'inline_data': {'mime_type': 'image/jpeg', 'data': imageBase64}
      });
    }

    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'contents': [
          {'parts': parts}
        ],
      }),
    );

    if (response.statusCode != 200) {
      throw 'خطأ في الاتصال بالذكاء الاصطناعي (${response.statusCode})';
    }

    final decoded = jsonDecode(response.body);
    String rawText = decoded['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? '[]';
    rawText = rawText.replaceAll('```json', '').replaceAll('```', '').trim();

    final List<dynamic> list = jsonDecode(rawText);
    return list.map((e) {
      return {
        'name': (e['name'] ?? '').toString().trim(),
        'price': double.tryParse((e['price'] ?? '0').toString()) ?? 0.0,
      };
    }).where((e) => (e['name'] as String).isNotEmpty && (e['price'] as double) > 0).toList();
  }

  static Future<void> _showReviewAndSaveDialog({
    required BuildContext context,
    required String storeId,
    required String storeName,
    required List<Map<String, dynamic>> items,
  }) async {
    bool replaceOldMenu = true;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text('تم استخراج ${items.length} صنف وعرض',
                style: const TextStyle(color: kPrimary, fontWeight: FontWeight.bold, fontSize: 15)),
            content: SizedBox(
              width: double.maxFinite,
              height: 360,
              child: Column(
                children: [
                  CheckboxListTile(
                    dense: true,
                    activeColor: kPrimary,
                    value: replaceOldMenu,
                    title: const Text('تحديث واستبدال المنيو القديم بالكامل (موصى به للعروض اليومية)',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    onChanged: (v) => setSt(() => replaceOldMenu = v ?? true),
                  ),
                  const Divider(),
                  Expanded(
                    child: ListView.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) => ListTile(
                        dense: true,
                        title: Text(items[i]['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('${items[i]['price']} ج',
                                style: const TextStyle(color: kPrimary, fontWeight: FontWeight.bold)),
                            IconButton(
                              icon: const Icon(Icons.close, color: Colors.red, size: 18),
                              onPressed: () => setSt(() => items.removeAt(i)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade700, foregroundColor: Colors.white),
                icon: const Icon(Icons.cloud_upload),
                label: const Text('اعتماد ونشر للعملاء'),
                onPressed: () async {
                  final menuRef = FirebaseFirestore.instance
                      .collection('stores')
                      .doc(storeId)
                      .collection('menu_items');

                  if (replaceOldMenu) {
                    final oldDocs = await menuRef.get();
                    for (final d in oldDocs.docs) {
                      await d.reference.delete();
                    }
                  }

                  for (final item in items) {
                    await menuRef.add({
                      'name': item['name'],
                      'price': item['price'],
                      'imageBase64': '',
                      'isAvailable': true,
                      'createdAt': FieldValue.serverTimestamp(),
                    });
                  }

                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('تم تحديث منيو "$storeName" ونشر ${items.length} صنف للعملاء بنجاح ✅'),
                        backgroundColor: Colors.green.shade700,
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QrCameraPage extends StatefulWidget {
  const _QrCameraPage();

  @override
  State<_QrCameraPage> createState() => _QrCameraPageState();
}

class _QrCameraPageState extends State<_QrCameraPage> {
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFF880E4F),
          foregroundColor: Colors.white,
          title: const Text('وجّه الكاميرا نحو QR المتجر'),
        ),
        body: MobileScanner(
          onDetect: (capture) {
            if (_done) return;
            final code = capture.barcodes.firstOrNull?.rawValue;
            if (code != null && code.isNotEmpty) {
              _done = true;
              Navigator.pop(context, code);
            }
          },
        ),
      ),
    );
  }
}
