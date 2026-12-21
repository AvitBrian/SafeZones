import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';
import 'auth_errors.dart';

part 'auth_service_profile.dart';

/// Follows Firebase's sign-in state, so signing in, out or deleting the
/// account switches the app's first page by itself.
class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late final StreamSubscription<User?> _userChanges;

  bool _isLoading = false;
  late bool _known;
  bool _showSignIn = true;
  String? _errorMessage;
  User? _currentUser;
  UserModel? _userData;

  bool get isLoading => _isLoading;

  bool get isSignedIn => _currentUser != null;

  /// False on the website until Firebase has restored the saved session.
  bool get known => _known;

  bool get showSignIn => _showSignIn;

  String? get errorMessage => _errorMessage;

  User? get currentUser => _currentUser;

  UserModel? get userData => _userData;

  AuthService() {
    _currentUser = _auth.currentUser;
    _known = !kIsWeb || _currentUser != null;
    _userChanges = _auth.authStateChanges().listen(_onUserChanged);
  }

  Future<void> _onUserChanged(User? user) async {
    _currentUser = user;
    _known = true;
    _userData = null;
    notifyListeners();
    await _fetchUserData();
  }

  @override
  void dispose() {
    _userChanges.cancel();
    super.dispose();
  }

  Future<void> _fetchUserData() async {
    if (_currentUser == null) return;

    final doc = await _firestore
        .collection('users')
        .doc(_currentUser!.uid)
        .get();
    if (doc.exists) {
      _userData = UserModel.fromMap(doc.data()!, firebaseUser: _currentUser);
      notifyListeners();
    }
  }

  Future<User?> signInWithEmail(String email, String password) async {
    try {
      _setLoading(true);
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return userCredential.user;
    } on FirebaseAuthException catch (e) {
      _setError(authErrorMessage(e));
      return null;
    } finally {
      _setLoading(false);
    }
  }

  Future<User?> signInWithGoogle() async {
    try {
      _setLoading(true);
      final UserCredential userCredential;
      if (kIsWeb) {
        // Browsers use Firebase's own Google pop-up.
        userCredential = await _auth.signInWithPopup(GoogleAuthProvider());
      } else {
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
        if (googleUser == null) return null;

        final GoogleSignInAuthentication googleAuth =
            await googleUser.authentication;

        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );
        userCredential = await _auth.signInWithCredential(credential);
      }
      final user = userCredential.user!;
      final saved = await _firestore.collection('users').doc(user.uid).get();
      if (!saved.exists) {
        await saveUserData(
          UserModel(
            uid: user.uid,
            email: user.email!,
            username: user.displayName ?? 'User',
            location: '',
            profileImageUrl: user.photoURL ?? '',
            emailVerified: user.emailVerified,
            flags: [],
            createdAt: Timestamp.now(),
            firebaseUser: user,
          ),
        );
      }
      return user;
    } on FirebaseAuthException catch (e) {
      _setError(authErrorMessage(e));
      return null;
    } finally {
      _setLoading(false);
    }
  }

  /// Saves the profile and sends the verification email. False when either
  /// the account or the profile could not be created.
  Future<bool> signUpWithEmail(
    String email,
    String password, {
    required String username,
    required String location,
  }) async {
    try {
      _setLoading(true);
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = userCredential.user!;
      final saved = await saveUserData(
        UserModel(
          uid: user.uid,
          email: user.email ?? '',
          username: username,
          location: location,
          profileImageUrl: user.photoURL ?? '',
          emailVerified: user.emailVerified,
          flags: [],
          createdAt: Timestamp.now(),
          firebaseUser: user,
        ),
      );
      if (saved) await user.sendEmailVerification();
      return saved;
    } on FirebaseAuthException catch (e) {
      _setError(authErrorMessage(e));
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
    if (!kIsWeb) await _googleSignIn.signOut();
  }

  void toggleAuthState() {
    _showSignIn = !_showSignIn;
    notifyListeners();
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String? message) {
    _errorMessage = message;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
