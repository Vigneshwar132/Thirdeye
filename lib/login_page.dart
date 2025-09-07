import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart'; // Secure storage for tokens
import 'home_page.dart';

final GoogleSignIn _googleSignIn = GoogleSignIn(
  scopes: [
    'email',
    'https://www.googleapis.com/auth/youtube.upload',
    'https://www.googleapis.com/auth/youtube',
  ],
);

final FlutterSecureStorage _secureStorage = FlutterSecureStorage();

class LoginPage extends StatefulWidget {
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _trySilentSignIn();
  }

  // Attempt silent sign-in on app start to refresh tokens
  Future<void> _trySilentSignIn() async {
    setState(() => _busy = true);
    try {
      final account = await _googleSignIn.signInSilently();
      if (account != null) {
        final auth = await account.authentication;
        await _proceedAfterSignIn(account, auth.accessToken);
      }
    } catch (e) {
      // Silent sign-in failed, no action needed now
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _signIn() async {
    setState(() => _busy = true);
    try {
      final account = await _googleSignIn.signIn();
      if (account == null) {
        _showBanner(context, 'Sign in cancelled');
        return;
      }

      final auth = await account.authentication;
      await _proceedAfterSignIn(account, auth.accessToken);
    } catch (e) {
      _showBanner(context, 'Sign in failed: $e');
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _proceedAfterSignIn(GoogleSignInAccount account, String? accessToken) async {
    if (accessToken == null) {
      _showBanner(context, 'Failed to obtain access token');
      setState(() => _busy = false);
      return;
    }

    // Save access token securely (optional)
    await _secureStorage.write(key: 'accessToken', value: accessToken);

    // Fetch user's YouTube channels
    final channels = await _fetchUserChannels(accessToken);
    String? selectedChannelId;
    if (channels.length == 1) {
      selectedChannelId = channels[0]['id'];
    } else if (channels.isNotEmpty) {
      selectedChannelId = await _showChannelSelectionDialog(channels);
    } else {
      _showBanner(context, 'No YouTube channels found');
      setState(() => _busy = false);
      return;
    }

    // Save user info to Firestore
    final userDoc = FirebaseFirestore.instance.collection('users_thirdeye').doc(account.id);
    await userDoc.set({
      'email': account.email,
      'displayName': account.displayName ?? '',
      'photoUrl': account.photoUrl ?? '',
      'youtubeChannelId': selectedChannelId ?? '',
      'accessToken': accessToken,
      'lastLogin': DateTime.now().toIso8601String(),
    }, SetOptions(merge: true));

    Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => HomePage(userId: account.id)));
  }

  // Call this method before any YouTube API call to ensure a valid token
  Future<String?> getValidAccessToken() async {
    String? accessToken = await _secureStorage.read(key: 'accessToken');
    if (accessToken == null) {
      // Try silent sign-in to get fresh token
      final account = await _googleSignIn.signInSilently();
      if (account != null) {
        final auth = await account.authentication;
        accessToken = auth.accessToken;
        if (accessToken != null) {
          await _secureStorage.write(key: 'accessToken', value: accessToken);
        }
      }
    }
    return accessToken;
  }

  Future<List<Map<String, dynamic>>> _fetchUserChannels(String accessToken) async {
    final response = await http.get(
      Uri.parse("https://www.googleapis.com/youtube/v3/channels?part=snippet&mine=true"),
      headers: {
        "Authorization": "Bearer $accessToken",
        "Accept": "application/json",
      },
    );
    if (response.statusCode != 200) {
      debugPrint("YouTube API error: ${response.body}");
      return [];
    }
    final data = json.decode(response.body);
    final items = data['items'];
    if (items == null) return [];
    return List<Map<String, dynamic>>.from(items);
  }

  Future<String?> _showChannelSelectionDialog(List<Map<String, dynamic>> channels) async {
    return showDialog<String>(
      context: context,
      builder: (context) {
        return SimpleDialog(
          title: const Text('Select YouTube Channel'),
          children: channels.map((ch) {
            final snippet = ch['snippet'] ?? {};
            final name = snippet['title'] ?? 'Unnamed';
            return SimpleDialogOption(
              child: Text(name),
              onPressed: () => Navigator.pop(context, ch['id'] as String),
            );
          }).toList(),
        );
      },
    );
  }

  void _showBanner(BuildContext context, String msg) {
    final scaffoldMessenger = ScaffoldMessenger.maybeOf(context);
    if (scaffoldMessenger != null) {
      scaffoldMessenger.showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF6F0),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Hi, welcome to ThirdEye',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 32,
                  color: Colors.black,
                  letterSpacing: 1.2,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _busy ? Colors.blue : Colors.black,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _busy ? null : _signIn,
                  child: _busy
                      ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                      : const Text(
                    'Sign in with Google',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
