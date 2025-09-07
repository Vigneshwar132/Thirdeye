import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_storage/firebase_storage.dart'; // <== important for PDF upload!
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'custom_analysis_page.dart';

class UploadPage extends StatefulWidget {
final String userId;
const UploadPage({required this.userId});
@override
_UploadPageState createState() => _UploadPageState();
}

class _UploadPageState extends State<UploadPage> with TickerProviderStateMixin {
String selected = 'not_uploaded';
Set<String> uploadingIds = {};
Map<String, AnimationController> _controllers = {};
bool _busy = false;
final GoogleSignIn _googleSignIn = GoogleSignIn(
scopes: [
'email',
'https://www.googleapis.com/auth/youtube.upload',
'https://www.googleapis.com/auth/youtube',
],
);

@override
void dispose() {
for (var controller in _controllers.values) {
controller.dispose();
}
super.dispose();
}

@override
Widget build(BuildContext context) {
const lightBlue = Color(0xFFE3F0FF);

// Button press state notifiers
final addPressed = ValueNotifier<bool>(false);
final uploadPressed = ValueNotifier<bool>(false);
final reportsPressed = ValueNotifier<bool>(false);

return Scaffold(
appBar: AppBar(
title: const Text('Upload Matches'),
),
body: SafeArea(
child: Column(
children: [
const SizedBox(height: 12),
// Add a Match Button styled like Home page buttons
// Inside your build method, place this at the top before the tabs
Center(
child: SizedBox(
width: 300,
// Adjust this width as needed for desired button size
height: 52,
child: ValueListenableBuilder<bool>(
valueListenable: addPressed,
builder: (context, pressed, _) {
final color = _busy
? Colors.grey[300]
    : pressed ? Colors.blue : Colors.transparent;
final textColor = _busy
? Colors.grey
    : pressed ? Colors.white : Colors.black;

return AnimatedContainer(
duration: const Duration(milliseconds: 120),
width: double.infinity,
height: 52,
decoration: BoxDecoration(
color: color,
borderRadius: BorderRadius.circular(11),
border: Border.all(color: Colors.blue, width: 2),
),
child: Material(
color: Colors.transparent,
child: InkWell(
borderRadius: BorderRadius.circular(11),
splashColor: Colors.blue.withOpacity(0.16),
onTap: _busy ? null : () async {
addPressed.value = true;
await _addMatch();
await Future.delayed(
const Duration(milliseconds: 180));
addPressed.value = false;
},
child: Center(
child: _busy
? const SizedBox(
height: 24,
width: 24,
child: CircularProgressIndicator(
strokeWidth: 2,
color: Colors.white,
),
)
    : Text(
'Add a Match',
style: TextStyle(
color: textColor,
fontWeight: FontWeight.bold,
fontSize: 18,
),
),
),
),
),
);
},
),
),
),
const SizedBox(height: 16),
// Toggle Buttons
Row(
mainAxisAlignment: MainAxisAlignment.center,
children: [
toggleTab('not_uploaded'),
const SizedBox(width: 12),
toggleTab('uploaded'),
],
),
const SizedBox(height: 16),
// Match List
Expanded(
child: StreamBuilder<QuerySnapshot>(
stream: FirebaseFirestore.instance
    .collection('matches_thirdeye')
    .where('userId', isEqualTo: widget.userId)
    .where('status', isEqualTo: selected)
    .orderBy('date', descending: true)
    .orderBy('matchNumber')
    .snapshots(),
builder: (context, snapshot) {
if (snapshot.connectionState == ConnectionState.waiting) {
return const Center(
child: CircularProgressIndicator(),
);
}

if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
return const Center(child: Text('No matches.'));
}

final groupedMatches = <String, List<QueryDocumentSnapshot>>{
};

for (var doc in snapshot.data!.docs) {
final data = doc.data() as Map<String, dynamic>;
final date = data['date'] ?? 'Unknown date';
groupedMatches.putIfAbsent(date, () => []).add(doc);
}

return ListView.builder(
padding: const EdgeInsets.symmetric(horizontal: 16),
itemCount: groupedMatches.keys.length,
itemBuilder: (context, index) {
final dateKey = groupedMatches.keys.elementAt(index);
final matches = groupedMatches[dateKey]!;

String headerText = dateKey;
try {
final parsedDate = DateTime.parse(dateKey);
headerText = DateFormat('EEEE, d MMMM').format(
parsedDate);
} catch (_) {}

return Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
if (index != 0) SizedBox(height: 20),
Padding(
padding: const EdgeInsets.symmetric(vertical: 8),
child: Text(
headerText,
style: const TextStyle(
fontSize: 18,
fontWeight: FontWeight.bold,
color: Colors.black87,
),
),
),
...matches.map((doc) {
final data = doc.data() as Map<String, dynamic>;
final matchNumber = data['matchNumber'] ?? 'N/A';
final uploadedTime = data['uploadedAt'] ?? '';
final isUploading = uploadingIds.contains(doc.id);
if (isUploading &&
!_controllers.containsKey(doc.id)) {
_controllers[doc.id] = AnimationController(
vsync: this,
duration: const Duration(milliseconds: 900),
)
..repeat();
}

return Card(
margin: const EdgeInsets.only(bottom: 8),
child: ListTile(
leading: SizedBox(
width: 48,
child: Image.asset('assets/bgmi_logo.png'),
),
title: Text('Match $matchNumber'),
subtitle: selected == 'uploaded' ? Text(
uploadedTime) : null,
trailing: _buildTrailingWidget(doc.id, data),
),
);
}).toList(),
],
);
},
);
},
),
),
],
),
),
);
}

Widget _buildTrailingWidget(String docId, Map<String, dynamic> data) {
final status = data['status'] ?? '';

if (status == 'not_uploaded') {
return IconButton(
icon: const Icon(Icons.cloud_upload),
onPressed: () => _handleUpload(docId, data),
tooltip: 'Upload',
);
} else if (status == 'uploaded') {
return ElevatedButton(
onPressed: () => _handleAnalyze(docId, data),
child: const Text('Analyze'),
);
} else if (status == 'reported') {
return Text('Report Ready',
style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold));
}
return SizedBox.shrink();
}
Future<void> _handleAnalyze(String matchId, Map<String, dynamic> matchData) async {
  if (_busy) return;
  setState(() => _busy = true);

  try {
    print("🔹 Starting analysis for matchId: $matchId");

    // Collect user inputs
    final analysisInputs = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => CustomAnalysisPage(
          matchId: matchId,
          matchData: matchData,
          userId: widget.userId,
        ),
      ),
    );

    if (analysisInputs == null) {
      print("⚠️ User cancelled analysis inputs.");
      setState(() => _busy = false);
      return;
    }

    print("📥 Collected user inputs: $analysisInputs");

    final backendUrl = Uri.parse('http://192.168.68.110:5000/analyze-youtube');
    final payload = jsonEncode({
      "video_url": matchData["youtubeUrl"],
      "match_id": matchId,
      "user_inputs": analysisInputs,
    });

    print("🌐 Sending POST request to $backendUrl with payload:\n$payload");

    // Loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        title: Text("Analyzing Video"),
        content: SizedBox(
          height: 80,
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
    );

    late http.Response response;
    try {
      response = await http.post(
        backendUrl,
        headers: {'Content-Type': 'application/json'},
        body: payload,
      );
      print("📤 Received response with status: ${response.statusCode}");
      print("📤 Response body: ${response.body}");
    } catch (networkError) {
      Navigator.of(context, rootNavigator: true).pop();
      print("❌ Network error: $networkError");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Network error: $networkError")),
        );
      }
      setState(() => _busy = false);
      return;
    }

    Navigator.of(context, rootNavigator: true).pop();

    if (response.statusCode != 200) {
      print("❌ Backend error: ${response.body}");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Analysis failed: ${response.body}")),
        );
      }
      setState(() => _busy = false);
      return;
    }

    final result = jsonDecode(response.body);
    final analysisText = result["analysis_text"] ?? "No analysis generated.";

    // 📝 Parse sections with RegExp
    final analysisReport = RegExp(r"=== ANALYSIS REPORT ===\n([\s\S]*?)\n=== SUMMARY STATS ===")
        .firstMatch(analysisText)
        ?.group(1)
        ?.trim() ?? "";

    final summaryStatsBlock = RegExp(r"=== SUMMARY STATS ===\n([\s\S]*?)\n=== MISTAKES ===")
        .firstMatch(analysisText)
        ?.group(1)
        ?.trim() ?? "";

    final mistakesBlock = RegExp(r"=== MISTAKES ===\n([\s\S]*?)\n=== IMPROVEMENTS ===")
        .firstMatch(analysisText)
        ?.group(1)
        ?.trim() ?? "";

    final improvementsBlock = RegExp(r"=== IMPROVEMENTS ===\n([\s\S]*)")
        .firstMatch(analysisText)
        ?.group(1)
        ?.trim() ?? "";

    // 🎯 Extract numbers from summary stats
    final score = int.tryParse(RegExp(r"Score:\s*(\d+)").firstMatch(summaryStatsBlock)?.group(1) ?? "0") ?? 0;
    final aim = int.tryParse(RegExp(r"Aim:\s*(\d+)").firstMatch(summaryStatsBlock)?.group(1) ?? "0") ?? 0;
    final rotations = int.tryParse(RegExp(r"Rotations:\s*(\d+)").firstMatch(summaryStatsBlock)?.group(1) ?? "0") ?? 0;
    final zoneControl = int.tryParse(RegExp(r"Zone Control:\s*(\d+)").firstMatch(summaryStatsBlock)?.group(1) ?? "0") ?? 0;

    final summaryStats = {
      "score": score,
      "focus_area_scores": {
        "aim": aim,
        "rotations": rotations,
        "zone_control": zoneControl,
      },
      "mistakes": mistakesBlock.split("\n").where((m) => m.trim().isNotEmpty).toList(),
      "improvements": improvementsBlock.split("\n").where((m) => m.trim().isNotEmpty).toList(),
    };

    print("✅ Parsed Analysis Report:\n$analysisReport");
    print("✅ Parsed Summary Stats: $summaryStats");

    // 💾 Update Firestore
    await FirebaseFirestore.instance
        .collection('matches_thirdeye')
        .doc(matchId)
        .update({
      'analysis_report': analysisReport,
      'summary_stats': summaryStats,
      'status': 'reported',
      'analysis_completed_at': DateTime.now().toIso8601String(),
    });

    print("💾 Firestore updated successfully");

    if (mounted) {
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Analysis Complete'),
          content: Text(
            analysisReport.length > 200 ? analysisReport.substring(0, 200) + "..." : analysisReport,
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK')),
          ],
        ),
      );
    }
  } catch (e, stackTrace) {
    print("❌ Exception occurred: $e\n$stackTrace");
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Analysis failed: $e')),
      );
    }
  } finally {
    if (mounted) setState(() => _busy = false);
    print("🔹 Analysis process finished for matchId: $matchId");
  }
}


Widget toggleTab(String tab) {
final bool isActive = (tab == selected);
return GestureDetector(
onTap: () => setState(() => selected = tab),
child: AnimatedContainer(
duration: const Duration(milliseconds: 300),
padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 20),
decoration: BoxDecoration(
color: isActive ? Colors.blue : Colors.transparent,
border: Border.all(color: Colors.blue),
borderRadius: BorderRadius.circular(11),
),
child: Text(
tab == 'not_uploaded' ? 'Not yet uploaded' : 'Uploaded successfully',
style: TextStyle(
color: isActive ? Colors.white : Colors.blue,
fontWeight: FontWeight.bold,
),
),
),
);
}


Future<void> _addMatch() async {
setState(() => _busy = true);
final result = await FilePicker.platform.pickFiles(
type: FileType.video, allowMultiple: false);
if (result != null && result.files.single.path != null) {
final filePath = result.files.single.path!;
final snapshot = await FirebaseFirestore.instance
    .collection('matches_thirdeye')
    .where('userId', isEqualTo: widget.userId)
    .get();
final matchNumber = snapshot.docs.length + 1;
final now = DateTime.now();
final dateStr = DateFormat('yyyy-MM-dd').format(now);
final timeStr = DateFormat('HH:mm').format(now);
final weekday = DateFormat('EEEE').format(now);

await FirebaseFirestore.instance.collection('matches_thirdeye').add({
'userId': widget.userId,
'matchNumber': matchNumber,
'filePath': filePath,
'date': dateStr,
'time': timeStr,
'weekday': weekday,
'status': 'not_uploaded',
});

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(content: Text('Match $matchNumber added!')),
);
}
setState(() => _busy = false);
}

Future<bool> _waitForProcessing(String youtubeId, String accessToken,
{int maxTries = 60}) async {
for (int i = 0; i < maxTries; i++) {
await Future.delayed(const Duration(seconds: 10));
final statusUrl = Uri.parse(
'https://www.googleapis.com/youtube/v3/videos?part=processingDetails&id=$youtubeId');
final res = await http.get(statusUrl, headers: {
'Authorization': 'Bearer $accessToken',
'Accept': 'application/json',
});
if (res.statusCode == 200) {
final data = jsonDecode(res.body);
if (data['items'] != null && data['items'].isNotEmpty &&
data['items'][0]['processingDetails'] != null) {
final status = data['items'][0]['processingDetails']['processingStatus'];
if (status == 'succeeded') return true;
if (status == 'failed') return false;
}
}
}
return false;
}

Future<void> _handleUpload(String docId, Map<String, dynamic> data) async {
setState(() {
uploadingIds.add(docId);
});

try {
// Attempt silent sign-in to get fresh access token
final account = await _googleSignIn.signInSilently();
if (account == null) {
// Could not refresh silently, request explicit sign-in
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(content: Text("Please sign in again to continue.")));
setState(() {
uploadingIds.remove(docId);
});
return;
}

final auth = await account.authentication;
final accessToken = auth.accessToken;
if (accessToken == null) {
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(content: Text("Failed to get access token.")));
setState(() {
uploadingIds.remove(docId);
});
return;
}

final file = File(data['filePath']);
final initUrl = Uri.parse(
'https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status');
final metadata = {
"snippet": {
"title": "Match Upload ${DateTime.now()}",
"description": "Uploaded from Third Eye app",
},
"status": {"privacyStatus": "public"},
};
final initRes = await http.post(
initUrl,
headers: {
"Authorization": "Bearer $accessToken",
"Content-Type": "application/json",
"X-Upload-Content-Length": file.lengthSync().toString(),
"X-Upload-Content-Type": "video/mp4",
},
body: jsonEncode(metadata),
);

if (initRes.statusCode != 200) {
ScaffoldMessenger.of(context).showSnackBar(
SnackBar(content: Text("YouTube initiation failed: ${initRes.body}")),
);
setState(() {
uploadingIds.remove(docId);
});
return;
}

// Continue with your existing upload URL and video upload logic...
final uploadUrl = initRes.headers['location'];
if (uploadUrl == null) {
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(content: Text("No upload URL received.")));
setState(() {
uploadingIds.remove(docId);
});
return;
}

final uploadRes = await http.put(
Uri.parse(uploadUrl),
headers: {
"Authorization": "Bearer $accessToken",
"Content-Type": "video/mp4",
},
body: await file.readAsBytes(),
);

if (uploadRes.statusCode == 200 || uploadRes.statusCode == 201) {
final responseJson = jsonDecode(uploadRes.body);
final youtubeId = responseJson['id'];
final youtubeUrl = "https://www.youtube.com/watch?v=$youtubeId";

ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(content: Text("Waiting for YouTube processing...")),
);

final processed = await _waitForProcessing(youtubeId, accessToken);

if (processed) {
final uploadedTime = DateFormat('HH:mm').format(DateTime.now());

await FirebaseFirestore.instance.collection('matches_thirdeye').doc(
docId).update({
'status': 'uploaded',
'youtubeId': youtubeId,
'youtubeUrl': youtubeUrl,
'uploadedAt': uploadedTime,
});

setState(() {
uploadingIds.remove(docId);
});

if (mounted) {
showDialog(
context: context,
barrierDismissible: false,
builder: (context) =>
Dialog(
backgroundColor: Colors.white,
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(16)),
child: SizedBox(
height: 180,
child: Column(
mainAxisAlignment: MainAxisAlignment.center,
children: const [
Icon(Icons.check_circle, color: Colors.green,
size: 64),
SizedBox(height: 18),
Text(
'Uploaded Successfully!',
style: TextStyle(
fontWeight: FontWeight.bold,
fontSize: 20,
color: Colors.black87,
),
),
],
),
),
),
);
await Future.delayed(const Duration(seconds: 3));
if (mounted) {
Navigator.of(context, rootNavigator: true).pop();
}
}
} else {
setState(() {
uploadingIds.remove(docId);
});
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(content: Text(
"YouTube processing delayed, please check later.")),
);
}
} else {
setState(() {
uploadingIds.remove(docId);
});
ScaffoldMessenger.of(context).showSnackBar(
SnackBar(content: Text("Upload failed: ${uploadRes.body}")),
);
}
} catch (e) {
setState(() {
uploadingIds.remove(docId);
});
ScaffoldMessenger.of(context).showSnackBar(
SnackBar(content: Text("Upload error: $e")),
);
}
}
}