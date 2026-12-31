import 'package:file_selector/file_selector.dart';
import 'package:flutter/cupertino.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'theme.dart';

final _file = RegExp(r'^\[file:([0-9a-f-]{36}\.(?:pdf|txt)):([^\[\]:]{1,80})\]$');

/// The stored name and the shown name of a file message, or null.
({String id, String label})? parseFile(String text) {
  final m = _file.firstMatch(text);
  return m == null ? null : (id: m[1]!, label: m[2]!);
}

String fileMessage(String id, String label) {
  var clean = label.replaceAll(RegExp(r'[\[\]:\r\n]'), ' ').trim();
  if (clean.length > 80) clean = clean.substring(clean.length - 80);
  return '[file:$id:${clean.isEmpty ? 'file' : clean}]';
}

/// Picks a PDF or text file up to 5 MB and uploads it. Null when cancelled.
Future<String?> pickAndUploadFile() async {
  const types = XTypeGroup(
      label: 'PDF, TXT',
      extensions: ['pdf', 'txt'],
      mimeTypes: ['application/pdf', 'text/plain'],
      uniformTypeIdentifiers: ['com.adobe.pdf', 'public.plain-text']);
  final file = await openFile(acceptedTypeGroups: [types]);
  if (file == null) return null;
  if (await file.length() > 5 * 1024 * 1024) throw Exception('The file must be under 5 MB');
  return fileMessage(await uploadDocument(await file.readAsBytes()), file.name);
}

class FileBubble extends StatelessWidget {
  const FileBubble(this.id, this.label, {super.key});
  final String id, label;

  @override
  Widget build(BuildContext context) => CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () => launchUrl(Uri.parse('$apiUrl/media/$id'), mode: LaunchMode.externalApplication),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(CupertinoIcons.doc, semanticLabel: t(context, 'File', 'ملف')),
          const SizedBox(width: 6),
          Flexible(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis)),
        ]),
      );
}
