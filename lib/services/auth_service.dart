import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';
import 'auth_errors.dart';

part 'auth_service_profile.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isLoading = false;
  bool _isSignedIn = false;
  bool _showSignIn = true;
  String? _errorMessage;
  User? _currentUser;
  UserModel? _userData;

  bool get isLoading => _isLoading;

  bool get isSignedIn => _isSignedIn;

  bool get showSignIn => _showSignIn;

  String? get errorMessage => _errorMessage;

  User? get currentUser => _currentUser;

  UserModel? get userData => _userData;

  AuthService() {
    _checkCurrentUser();
  }

  Future<void> _checkCurrentUser() async {
    _currentUser = _auth.currentUser;
    if (_currentUser != null) {
      _isSignedIn = true;
      await _fetchUserData();
      notifyListeners();
    }
  }

  Future<void> _fetchUserData() async {
    if (_currentUser == null) return;

    final doc = await _firestore
        .collection('users')
        .doc(_currentUser!.uid)
        .get();
    if (doc.exists) {
      _userData = UserModel.fromMap(doc.data()!);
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
      _currentUser = userCredential.user;
      _isSignedIn = true;
      await _fetchUserData();
      return _currentUser;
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
      _currentUser = userCredential.user;
      _isSignedIn = true;

      if (userCredential.additionalUserInfo!.isNewUser) {
        await _saveNewGoogleUser();
      } else {
        final userDoc = await _firestore
            .collection('users')
            .doc(_currentUser!.uid)
            .get();
        if (userDoc.exists) {
          _userData = UserModel.fromMap(
            userDoc.data()!,
            firebaseUser: _currentUser,
          );
        } else {
          await _saveNewGoogleUser();
        }
      }

      await _fetchUserData();
      return _currentUser;
    } on FirebaseAuthException catch (e) {
      _setError(authErrorMessage(e));
      return null;
    } finally {
      _setLoading(false);
    }
  }

  Future<UserModel?> signUpWithEmail(String email, String password) async {
    try {
      _setLoading(true);

      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      _currentUser = userCredential.user;
      _isSignedIn = true;

      if (_currentUser != null) {
        UserModel userModel = UserModel(
          uid: _currentUser!.uid,
          email: _currentUser!.email ?? '',
          username: _currentUser!.displayName ?? 'User',
          location: '',
          profileImageUrl: _currentUser!.photoURL ?? '',
          emailVerified: _currentUser!.emailVerified,
          flags: [],
          createdAt: Timestamp.now(),
          firebaseUser: _currentUser,
        );

        final success = await saveUserData(
          userModel,
          userModel.location,
          userModel.profileImageUrl,
          createdAt: userModel.createdAt,
        );
        return success ? userModel : null;
      }
      return null;
    } on FirebaseAuthException catch (e) {
      _setError(authErrorMessage(e));
      return null;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
    if (!kIsWeb) await _googleSignIn.signOut();
    _currentUser = null;
    _isSignedIn = false;
    _userData = null;
    notifyListeners();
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

  /// Lets the part file notify listeners.
  void _notify() => notifyListeners();

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
