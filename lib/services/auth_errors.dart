import 'package:firebase_auth/firebase_auth.dart';

String authErrorMessage(FirebaseAuthException e) {
  switch (e.code) {
    case 'invalid-email':
      return 'Invalid email format';
    case 'user-disabled':
      return 'This account has been disabled';
    case 'user-not-found':
      return 'No account found with this email';
    case 'wrong-password':
      return 'Incorrect password';
    case 'email-already-in-use':
      return 'This email is already registered';
    case 'weak-password':
      return 'Password is too weak';
    case 'network-request-failed':
      return 'No internet connection';
    case 'requires-recent-login':
      return 'For your security, sign out and sign in again, then delete '
          'your account. Your flags are already removed from the map.';
    default:
      return 'Authentication failed: ${e.message}';
  }
}
