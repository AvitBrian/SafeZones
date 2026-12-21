part of 'auth_service.dart';

extension AuthServiceProfile on AuthService {
  Future<bool> saveUserData(UserModel user) async {
    try {
      await _firestore.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'email': user.email,
        'username': user.username,
        'location': user.location,
        'profileImageUrl': user.profileImageUrl,
        'emailVerified': user.emailVerified,
        'flags': user.flags,
        'createdAt': user.createdAt,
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

  /// Null when deleted, otherwise the message to show. The daily server job
  /// removes the profile once the account is gone, as the user can no longer
  /// write it then.
  Future<String?> deleteAccount() async {
    try {
      await _currentUser!.delete();
      return null;
    } on FirebaseAuthException catch (e) {
      return authErrorMessage(e);
    } catch (e) {
      debugPrint('Deleting the account failed: $e');
      return "Couldn't delete your account. Check your connection and try again.";
    }
  }

  Future<void> updateUserLocation(String newLocation) async {
    await _firestore.collection('users').doc(_currentUser!.uid).update({
      'location': newLocation,
    });
    await _fetchUserData();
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
    } catch (e) {
      debugPrint('Deleting the account failed: $e');
      return "Couldn't delete your account. Check your connection and try again.";
    }
  }
}
