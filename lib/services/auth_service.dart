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
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profile;

  bool _isLoading = false;
  late bool _sessionKnown;
  bool _profileRead = false;
  bool _approved = false;
  bool _showSignIn = true;
  String? _errorMessage;
  User? _currentUser;
  UserModel? _userData;

  bool get isLoading => _isLoading;

  bool get isSignedIn => _currentUser != null;

  /// False on the website until Firebase has restored the saved session, and
  /// while a signed-in account's profile is still being read.
  bool get known => _sessionKnown && (_currentUser == null || _profileRead);

  /// Firebase marks accounts that signed in with Google as confirmed.
  bool get emailConfirmed => _currentUser?.emailVerified ?? false;

  /// Set only by the owner, through the server.
  bool get approved => _approved;

  /// Signed in, with a confirmed email and the owner's approval: the only
  /// state in which the map and its data open.
  bool get canUseMap => isSignedIn && emailConfirmed && _approved;

  bool get showSignIn => _showSignIn;

  String? get errorMessage => _errorMessage;

  User? get currentUser => _currentUser;

  UserModel? get userData => _userData;

  AuthService() {
    _watchProfile(_auth.currentUser);
    _sessionKnown = !kIsWeb || _currentUser != null;
    _userChanges = _auth.authStateChanges().listen(_onUserChanged);
  }

  void _onUserChanged(User? user) {
    if (user?.uid != _currentUser?.uid) _watchProfile(user);
    _currentUser = user;
    _sessionKnown = true;
    notifyListeners();
  }

  /// The profile follows the database, so the app opens by itself the moment
  /// the owner approves the account.
  void _watchProfile(User? user) {
    _profile?.cancel();
    _currentUser = user;
    _userData = null;
    _approved = false;
    _profileRead = false;
    _profile = user == null
        ? null
        : _firestore
              .collection('users')
              .doc(user.uid)
              .snapshots()
              .listen(
                _onProfile,
                onError: (Object e) {
                  debugPrint('Reading the profile failed: $e');
                  _profileRead = true;
                  notifyListeners();
                },
              );
  }

  void _onProfile(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    _userData = data == null
        ? null
        : UserModel.fromMap(data, firebaseUser: _currentUser);
    _approved = data?['approved'] == true;
    _profileRead = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _userChanges.cancel();
    _profile?.cancel();
    super.dispose();
  }

  /// After the user opened the link: reads the account again, and renews
  /// its token, which Firestore's rules read the confirmed email from.
  Future<void> reloadUser() async {
    await _currentUser?.reload();
    await _auth.currentUser?.getIdToken(true);
    _currentUser = _auth.currentUser;
    notifyListeners();
  }

  /// Null when sent, otherwise the message to show.
  Future<String?> sendVerificationAgain() async {
    try {
      await _currentUser!.sendEmailVerification();
      return null;
    } on FirebaseAuthException catch (e) {
      return authErrorMessage(e);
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
