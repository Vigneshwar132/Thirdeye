import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'upload_page.dart';
import 'report_page.dart';
import 'login_page.dart';
import 'your_uploads_page.dart'; // <-- you must create this file

class HomePage extends StatefulWidget {
  final String userId;
  const HomePage({required this.userId});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String userName = '';
  String userPhotoUrl = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _fetchUserProfile();
  }

  Future<void> _fetchUserProfile() async {
    final userDoc = await FirebaseFirestore.instance.collection('users_thirdeye').doc(widget.userId).get();
    final data = userDoc.data();
    if (data != null) {
      final displayName = data['displayName'] ?? '';
      userName = displayName.trim().split(' ').first;
      userPhotoUrl = data['photoUrl'] ?? '';
      setState(() {});
    }
  }

  void _navigateToUpload() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => UploadPage(userId: widget.userId)),
    );
  }
  void _navigateToReports() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ReportPage(userId: widget.userId)),
    );
  }
  void _navigateToYourUploads() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => YourUploadsPage(userId: widget.userId)),
    );
  }
  Future<void> _signOut() async {
    final googleSignIn = GoogleSignIn();
    try {
      await googleSignIn.signOut();
      try {
        await googleSignIn.disconnect();
      } catch (_) {}
    } catch (_) {}
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => LoginPage()),
            (route) => false,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    const lightBlue = Color(0xFFE3F0FF);

    final uploadPressed = ValueNotifier<bool>(false);
    final yourUploadsPressed = ValueNotifier<bool>(false);
    final reportsPressed = ValueNotifier<bool>(false);

    return Scaffold(
      backgroundColor: lightBlue,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: lightBlue,
              padding: const EdgeInsets.fromLTRB(22, 28, 10, 20),
              child: Row(
                children: [
                  if (userPhotoUrl.isNotEmpty)
                    CircleAvatar(radius: 24, backgroundImage: NetworkImage(userPhotoUrl))
                  else
                    const CircleAvatar(radius: 24, child: Icon(Icons.person, size: 32)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Hi, $userName',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 19,
                        color: Colors.black,
                        letterSpacing: 0.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.logout, color: Colors.black, size: 26),
                    onPressed: _signOut,
                    tooltip: 'Sign out',
                  ),
                ],
              ),
            ),
            Container(height: 1, color: Colors.blue),
            const SizedBox(height: 120),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
                child: Column(
                  children: [
                    _FancyButton(
                      label: 'Upload',
                      notifier: uploadPressed,
                      onTap: () => _navigateToUpload(),
                      disabled: _busy,
                    ),
                    const SizedBox(height: 19),
                    _FancyButton(
                      label: 'Your Uploads',
                      notifier: yourUploadsPressed,
                      onTap: () => _navigateToYourUploads(),
                      disabled: false,
                    ),
                    const SizedBox(height: 19),
                    _FancyButton(
                      label: 'Your Reports',
                      notifier: reportsPressed,
                      onTap: () => _navigateToReports(),
                      disabled: false,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FancyButton extends StatelessWidget {
  final String label;
  final ValueNotifier<bool> notifier;
  final VoidCallback onTap;
  final bool disabled;
  const _FancyButton(
      {required this.label,
        required this.notifier,
        required this.onTap,
        required this.disabled});

  @override
  Widget build(BuildContext context) {
    const lightBlue = Color(0xFFE3F0FF);

    return ValueListenableBuilder<bool>(
      valueListenable: notifier,
      builder: (context, pressed, _) {
        final color = disabled
            ? Colors.grey[300]
            : pressed
            ? Colors.blue
            : Colors.transparent;
        final textColor = pressed ? Colors.white : Colors.black;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: double.infinity,
          height: 52,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.blue, width: 2),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              splashColor: Colors.blue.withOpacity(0.16),
              onTap: disabled ? null : onTap,
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
