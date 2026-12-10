part of 'auth_service.dart';

extension AuthServiceProfile on AuthService {
  Future<void> _saveNewGoogleUser(GoogleSignInAccount googleUser) async {
    await saveUserData(
        UserModel(
          uid: _currentUser!.uid,
          email: _currentUser!.email!,
          username: googleUser.displayName ?? 'User',
          location: '',
          profileImageUrl: googleUser.photoUrl ?? '',
          emailVerified: _currentUser!.emailVerified,
          flags: [],
          createdAt: Timestamp.now(),
          firebaseUser: _currentUser,
        ),
        '',
        googleUser.photoUrl ?? '',
        createdAt: Timestamp.now());
  }

  Future<bool> saveUserData(
      UserModel user, String location, String profileImageUrl,
      {required Timestamp createdAt}) async {
    try {
      await _firestore.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'email': user.email,
        'username': user.username,
        'location': location,
        'profileImageUrl': profileImageUrl,
        'emailVerified': user.emailVerified,
        'flags': user.flags,
        'createdAt': createdAt,
        'firebaseUser': user.firebaseUser?.uid ?? user.uid,
      });
      // Keep the cached profile in step with what was just saved, so the
      // greeting shows the new username without restarting the app.
      if (user.uid == _currentUser?.uid) {
        await _fetchUserData();
      }
      return true;
    } catch (e) {
      debugPrint('Error saving user data: $e');
      return false;
    }
  }

  /// False when Firebase refused, usually because the sign-in is too old.
  Future<bool> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return true;
    try {
      await _firestore.collection('users').doc(user.uid).delete();
      await user.delete();
    } catch (e) {
      debugPrint('Error deleting user account: $e');
      return false;
    }
    _currentUser = null;
    _isSignedIn = false;
    _userData = null;
    _notify();
    return true;
  }

  void updateUserLocation(String newLocation) {
    final userId = currentUser?.uid;
    if (userId != null) {
      FirebaseFirestore.instance.collection('users').doc(userId).update({
        'location': newLocation,
      }).then((_) {
        _fetchUserData();
      }).catchError((error) {
        debugPrint("Failed to update location: $error");
      });
    }
  }
}

extension AuthServicePassword on AuthService {
  /// Null when sent, otherwise the message to show.
  Future<String?> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
      return null;
    } on FirebaseAuthException catch (e) {
      return authErrorMessage(e);
    }
  }
}
