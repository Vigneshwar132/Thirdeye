import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'home_page.dart';
import 'login_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const ThirdEyeApp());
}

class ThirdEyeApp extends StatelessWidget {
  const ThirdEyeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Third Eye',
      theme: ThemeData(
        primarySwatch: Colors.deepPurple,
        colorScheme: ColorScheme.fromSwatch().copyWith(secondary: Colors.amber),
        scaffoldBackgroundColor: const Color(0xFFFAF6F0),
      ),
      home: AuthGate(), // <<<<<<
    );
  }
}

// Splash/auth gate widget
class AuthGate extends StatefulWidget {
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
bool _checking = true;
GoogleSignInAccount? _user;

@override
void initState() {
super.initState();
_checkSignIn();
}

Future<void> _checkSignIn() async {
final googleSignIn = GoogleSignIn();
final user = await googleSignIn.signInSilently();
setState(() {
_user = user;
_checking = false;
});
}

@override
Widget build(BuildContext context) {
if (_checking) {
return const Scaffold(
body: Center(child: CircularProgressIndicator()),
);
}
if (_user != null) {
// go directly to HomePage
return HomePage(userId: _user!.id);
} else {
// show login as before
return LoginPage();
}
}
}