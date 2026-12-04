import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'features/capture/services/receipt_scan_service.dart';

void main() => runApp(const MaterialApp(home: BatchScreen()));

class BatchScreen extends StatefulWidget {
  const BatchScreen({super.key});
  @override
  State<BatchScreen> createState() => _BatchState();
}

class _BatchState extends State<BatchScreen> {
  bool busy = false;
  String status = 'Chọn các ảnh hóa đơn đã lưu trên điện thoại.';
  File? output;

  Future<void> scan() async {
    setState(() => busy = true);
    try {
      final photos = await ImagePicker().pickMultiImage();
      if (photos.isEmpty) return;
      final dir = await getApplicationSupportDirectory();
      final file = File(
          '${dir.path}/ocr_${DateTime.now().millisecondsSinceEpoch}.jsonl');
      final scanner = ReceiptScanService();
      int errors = 0;
      for (var i = 0; i < photos.length; i++) {
        final photo = photos[i];
        final row = <String, dynamic>{'index': i + 1, 'file': photo.name};
        try {
          final result = await scanner.scan(File(photo.path));
          row['text'] = result.recognizedText;
        } catch (e) {
          row['error'] = e.toString();
          errors++;
        }
        await file.writeAsString('${jsonEncode(row)}\n',
            mode: FileMode.append, flush: true);
        if (mounted) {
          setState(() {
            output = file;
            status = 'Đã xử lý ${i + 1}/${photos.length} ảnh, lỗi: $errors';
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => status = 'Lỗi: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('MeMe · OCR hàng loạt')),
        body: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Text(status),
              ElevatedButton(
                  onPressed: busy ? null : scan,
                  child: const Text('Chọn và quét ảnh')),
              ElevatedButton(
                  onPressed: busy || output == null
                      ? null
                      : () async {
                          try {
                            await SharePlus.instance.share(ShareParams(files: [
                              XFile(output!.path, mimeType: 'text/plain')
                            ]));
                          } catch (e) {
                            if (mounted) {
                              setState(() => status = 'Lỗi xuất file: $e');
                            }
                          }
                        },
                  child: const Text('Chia sẻ file OCR')),
            ])),
      );
}
