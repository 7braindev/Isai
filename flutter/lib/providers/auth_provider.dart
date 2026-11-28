// auth_provider.dart
// Dart port of AuthService.kt
// Uses firebase_auth + flutter_riverpod

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import '../services/local_storage_service.dart';
import '../services/cloud_library_service.dart';
import '../util/relevance_engine.dart';

// ── Raw Firebase Auth State ──────────────────────────────────────────────────

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(firebaseAuthProvider).authStateChanges();
});

// ── Auth Service ─────────────────────────────────────────────────────────────

class AuthService {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  AuthService(this._auth, this._firestore);

  User? get currentUser => _auth.currentUser;
  String get currentUserId => _auth.currentUser?.uid ?? 'user_guest';
  bool get isLoggedIn => _auth.currentUser != null;
  bool get isEmailVerified => _auth.currentUser?.emailVerified == true;

  Future<bool> checkEmailVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      await user.reload().timeout(const Duration(seconds: 4));
      return user.emailVerified;
    } catch (_) {
      return user.emailVerified;
    }
  }

  Future<Result<UserProfile>> registerUser(
      String displayName, String email, String password) async {
    try {
      final cleanName = displayName.trim();
      final cleanEmail = email.trim();
      final cleanPass = password.trim();

      final result = await _auth
          .createUserWithEmailAndPassword(
            email: cleanEmail,
            password: cleanPass,
          )
          .timeout(
            const Duration(seconds: 12),
            onTimeout: () => throw TimeoutException(
                'Registration timed out. Please check your internet connection.'),
          );
      final user = result.user!;

      try {
        await user.updateDisplayName(cleanName);
      } catch (_) {}

      // Send verification email in background
      try {
        unawaited(user.sendEmailVerification());
      } catch (_) {}

      final existing = LocalStorageService.instance.getUserProfile();
      final profile = UserProfile(
        id: user.uid,
        displayName: cleanName.isNotEmpty
            ? cleanName
            : (cleanEmail.split('@').first.capitalize()),
        email: user.email ?? cleanEmail,
        photoUrl: user.photoURL ?? existing?.photoUrl,
        isLoggedIn: true,
        preferredLanguages: existing?.preferredLanguages.isNotEmpty == true
            ? existing!.preferredLanguages
            : ['tamil'],
        isPremium: existing?.isPremium ?? false,
        selectedPlan: existing?.selectedPlan ?? 'FREE',
        subscriptionStatus: existing?.subscriptionStatus ?? 'FREE',
        isTester: existing?.isTester ?? false,
        updateChannel: existing?.updateChannel ?? 'STABLE',
      );

      await LocalStorageService.instance.saveUserProfile(profile);

      // Background cloud sync without blocking UI
      unawaited(() async {
        try {
          await _syncProfile(user, customName: cleanName)
              .timeout(const Duration(seconds: 4));
        } catch (_) {}
      }());

      return Result.success(profile);
    } on FirebaseAuthException catch (e) {
      return Result.failure(_mapFirebaseError(e));
    } catch (e) {
      return Result.failure(e.toString());
    }
  }

  Future<Result<UserProfile>> loginUser(String email, String password) async {
    try {
      final cleanEmail = email.trim();
      final cleanPass = password.trim();

      final result = await _auth
          .signInWithEmailAndPassword(
            email: cleanEmail,
            password: cleanPass,
          )
          .timeout(
            const Duration(seconds: 12),
            onTimeout: () => throw TimeoutException(
                'Sign in timed out. Please check your internet connection.'),
          );
      final user = result.user!;

      final existing = LocalStorageService.instance.getUserProfile();
      final defaultName = user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : (existing?.displayName.isNotEmpty == true
              ? existing!.displayName
              : cleanEmail.split('@').first.capitalize());

      final profile = UserProfile(
        id: user.uid,
        displayName: defaultName,
        email: user.email ?? cleanEmail,
        photoUrl: user.photoURL ?? existing?.photoUrl,
        isLoggedIn: true,
        preferredLanguages: existing?.preferredLanguages.isNotEmpty == true
            ? existing!.preferredLanguages
            : ['tamil'],
        isPremium: existing?.isPremium ?? false,
        selectedPlan: existing?.selectedPlan ?? 'FREE',
        subscriptionStatus: existing?.subscriptionStatus ?? 'FREE',
        isTester: existing?.isTester ?? false,
        updateChannel: existing?.updateChannel ?? 'STABLE',
      );

      // Save locally immediately so UI can transition to /home without delay
      await LocalStorageService.instance.saveUserProfile(profile);

      // Sync cloud data in background (unawaited) with strict timeouts
      unawaited(() async {
        try {
          await user.reload().timeout(const Duration(seconds: 3));
        } catch (_) {}
        try {
          await _syncProfile(user).timeout(const Duration(seconds: 3));
        } catch (_) {}
        try {
          await CloudLibraryService.instance
              .syncAllUserData()
              .timeout(const Duration(seconds: 8));
        } catch (_) {}
      }());

      return Result.success(profile);
    } on FirebaseAuthException catch (e) {
      return Result.failure(_mapFirebaseError(e));
    } catch (e) {
      return Result.failure(e.toString());
    }
  }

  Future<Result<UserProfile>> signInWithGoogle() async {
    try {
      if (kIsWeb) {
        final userCredential = await _auth.signInWithPopup(GoogleAuthProvider());
        final firebaseUser = userCredential.user;
        if (firebaseUser == null) {
          return Result.failure('Google Sign-In was cancelled.');
        }

        final existing = LocalStorageService.instance.getUserProfile();
        final langs = existing?.preferredLanguages.isNotEmpty == true
            ? existing!.preferredLanguages
                .map(RelevanceEngine.normalizeLanguage)
                .toList()
            : ['tamil'];

        final email = firebaseUser.email ?? '';
        final displayName = firebaseUser.displayName?.trim().isNotEmpty == true
            ? firebaseUser.displayName!.trim()
            : (email.isNotEmpty ? email.split('@').first.capitalize() : 'ISAI Listener');

        final profile = UserProfile(
          id: firebaseUser.uid,
          displayName: displayName,
          email: email,
          photoUrl: firebaseUser.photoURL,
          isLoggedIn: true,
          preferredLanguages: langs,
          isPremium: existing?.isPremium ?? false,
          selectedPlan: existing?.selectedPlan ?? 'FREE',
          subscriptionStatus: existing?.subscriptionStatus ?? 'FREE',
          isTester: existing?.isTester ?? false,
          updateChannel: existing?.updateChannel ?? 'STABLE',
        );

        await LocalStorageService.instance.saveUserProfile(profile);

        unawaited(() async {
          try {
            await _firestore.collection('profiles').doc(firebaseUser.uid).set({
              'userId': firebaseUser.uid,
              'username': email.isNotEmpty ? email.split('@').first : displayName,
              'displayName': displayName,
              'email': email,
              'avatarUrl': firebaseUser.photoURL ?? '',
              'language': 'Tamil',
              'updatedAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true)).timeout(const Duration(seconds: 4));
          } catch (_) {}

          try {
            await CloudLibraryService.instance
                .syncAllUserData()
                .timeout(const Duration(seconds: 8));
          } catch (_) {}
        }());

        return Result.success(profile);
      }

      // Standard Google sign in without serverClientId to prevent ApiException 10
      final googleSignIn = GoogleSignIn(
        scopes: const ['email'],
      );

      // Clear previous cached session so account picker opens fresh
      try {
        await googleSignIn.signOut();
      } catch (_) {}

      final googleUser = await googleSignIn.signIn();

      if (googleUser == null) {
        return Result.failure('Google Sign-In was cancelled.');
      }

      // Try Firebase Auth credential exchange if available
      User? firebaseUser;
      try {
        final googleAuth =
            await googleUser.authentication.timeout(const Duration(seconds: 5));
        if (googleAuth.idToken != null || googleAuth.accessToken != null) {
          final credential = GoogleAuthProvider.credential(
            accessToken: googleAuth.accessToken,
            idToken: googleAuth.idToken,
          );
          final userCredential = await _auth
              .signInWithCredential(credential)
              .timeout(const Duration(seconds: 6));
          firebaseUser = userCredential.user;
        }
      } catch (authErr) {
        debugPrint('[AuthService] Firebase credential sign-in skipped/failed: $authErr');
      }

      final existing = LocalStorageService.instance.getUserProfile();
      final langs = existing?.preferredLanguages.isNotEmpty == true
          ? existing!.preferredLanguages
              .map(RelevanceEngine.normalizeLanguage)
              .toList()
          : ['tamil'];

      final userId = firebaseUser?.uid ?? 'google_${googleUser.id}';
      final displayName = googleUser.displayName?.trim().isNotEmpty == true
          ? googleUser.displayName!.trim()
          : (googleUser.email.split('@').first.capitalize());

      final profile = UserProfile(
        id: userId,
        displayName: displayName,
        email: googleUser.email,
        photoUrl: googleUser.photoUrl,
        isLoggedIn: true,
        preferredLanguages: langs,
        isPremium: existing?.isPremium ?? false,
        selectedPlan: existing?.selectedPlan ?? 'FREE',
        subscriptionStatus: existing?.subscriptionStatus ?? 'FREE',
        isTester: existing?.isTester ?? false,
        updateChannel: existing?.updateChannel ?? 'STABLE',
      );

      await LocalStorageService.instance.saveUserProfile(profile);

      unawaited(() async {
        try {
          await _firestore.collection('profiles').doc(userId).set({
            'userId': userId,
            'username': googleUser.email.split('@').first,
            'displayName': displayName,
            'email': googleUser.email,
            'avatarUrl': googleUser.photoUrl ?? '',
            'language': 'Tamil',
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true)).timeout(const Duration(seconds: 4));
        } catch (_) {}

        try {
          await CloudLibraryService.instance
              .syncAllUserData()
              .timeout(const Duration(seconds: 8));
        } catch (_) {}
      }());

      return Result.success(profile);
    } catch (e) {
      debugPrint('[AuthService] Google Sign-In error: $e. Checking native device accounts...');

      try {
        const platform = MethodChannel('com.saavn.music.isai/native_auth');
        final rawList =
            await platform.invokeListMethod<dynamic>('getDeviceGoogleAccounts');
        if (rawList != null && rawList.isNotEmpty) {
          final first = Map<String, dynamic>.from(rawList.first as Map);
          final email = (first['email'] ?? '').toString();
          final displayName = (first['displayName'] ?? '').toString();
          final id = (first['id'] ?? '').toString();

          if (email.isNotEmpty) {
            final existing = LocalStorageService.instance.getUserProfile();
            final langs = existing?.preferredLanguages.isNotEmpty == true
                ? existing!.preferredLanguages
                    .map(RelevanceEngine.normalizeLanguage)
                    .toList()
                : ['tamil'];

            final userId = 'google_$id';
            final name = displayName.isNotEmpty
                ? displayName
                : email.split('@').first.capitalize();

            final profile = UserProfile(
              id: userId,
              displayName: name,
              email: email,
              photoUrl: null,
              isLoggedIn: true,
              preferredLanguages: langs,
              isPremium: existing?.isPremium ?? false,
              selectedPlan: existing?.selectedPlan ?? 'FREE',
              subscriptionStatus: existing?.subscriptionStatus ?? 'FREE',
              isTester: existing?.isTester ?? false,
              updateChannel: existing?.updateChannel ?? 'STABLE',
            );

            await LocalStorageService.instance.saveUserProfile(profile);

            unawaited(() async {
              try {
                await _firestore.collection('profiles').doc(userId).set({
                  'userId': userId,
                  'username': email.split('@').first,
                  'displayName': name,
                  'email': email,
                  'avatarUrl': '',
                  'language': 'Tamil',
                  'updatedAt': FieldValue.serverTimestamp(),
                }, SetOptions(merge: true)).timeout(const Duration(seconds: 4));
              } catch (_) {}

              try {
                await CloudLibraryService.instance
                    .syncAllUserData()
                    .timeout(const Duration(seconds: 8));
              } catch (_) {}
            }());

            return Result.success(profile);
          }
        }
      } catch (nativeErr) {
        debugPrint('[AuthService] Native fallback error: $nativeErr');
      }

      final errStr = e.toString();
      if (errStr.contains('10') ||
          errStr.contains('sign_in_failed') ||
          errStr.contains('ApiException')) {
        return Result.failure(
            'Google Sign-In is unavailable on this device. Please sign in with Email & Password or try again.');
      }
      return Result.failure('Google Sign-In failed: $errStr');
    }
  }

  Future<Result<void>> resendVerificationEmail() async {
    final user = _auth.currentUser;
    if (user == null) {
      return Result.failure('No active session. Please sign in again.');
    }
    try {
      await user.sendEmailVerification();
      return Result.success(null);
    } on FirebaseAuthException catch (e) {
      return Result.failure(_mapFirebaseError(e));
    }
  }

  Future<Result<void>> sendPasswordResetEmail(String email) async {
    final clean = email.trim();
    if (clean.isEmpty) {
      return Result.failure('Please enter your email address.');
    }
    try {
      await _auth.sendPasswordResetEmail(email: clean);
      return Result.success(null);
    } on FirebaseAuthException catch (e) {
      return Result.failure(_mapFirebaseError(e));
    }
  }

  Future<void> logout() async {
    try {
      await _auth.signOut();
    } catch (_) {}
    try {
      final googleSignIn = GoogleSignIn();
      await googleSignIn.signOut();
    } catch (_) {}
    await LocalStorageService.instance.clearUserProfile();
  }

  // Build UserProfile from Firebase user + existing local prefs
  Future<UserProfile> buildUserProfile(User user) async {
    final existing = LocalStorageService.instance.getUserProfile();
    List<String> langs = existing?.preferredLanguages.isNotEmpty == true
        ? existing!.preferredLanguages
            .map(RelevanceEngine.normalizeLanguage)
            .toList()
        : ['tamil'];

    String? cloudName;
    try {
      final doc = await _firestore
          .collection('profiles')
          .doc(user.uid)
          .get()
          .timeout(const Duration(seconds: 3));
      if (doc.exists) {
        final data = doc.data();
        if (data != null) {
          final dn = data['displayName'] as String?;
          if (dn != null && dn.trim().isNotEmpty) {
            cloudName = dn.trim();
          }
          final lang = data['language'] as String?;
          if (lang != null &&
              lang.trim().isNotEmpty &&
              !langs.contains(lang.toLowerCase())) {
            langs = [lang.toLowerCase(), ...langs];
          }
        }
      }
    } catch (_) {}

    final profile = UserProfile(
      id: user.uid,
      displayName: (user.displayName != null && user.displayName!.isNotEmpty)
          ? user.displayName!
          : (cloudName ??
              existing?.displayName ??
              (user.email?.split('@').first.capitalize() ?? 'ISAI Listener')),
      email: user.email ?? existing?.email ?? '',
      photoUrl: user.photoURL ?? existing?.photoUrl,
      isLoggedIn: true,
      preferredLanguages: langs,
      isPremium: existing?.isPremium ?? false,
      selectedPlan: existing?.selectedPlan ?? 'FREE',
      subscriptionStatus: existing?.subscriptionStatus ?? 'FREE',
      isTester: existing?.isTester ?? false,
      updateChannel: existing?.updateChannel ?? 'STABLE',
    );

    await LocalStorageService.instance.saveUserProfile(profile);
    // Automatically sync cloud liked songs, playlists, history, and preferences in background
    unawaited(CloudLibraryService.instance.syncAllUserData());
    return profile;
  }

  Future<void> _syncProfile(User user, {String? customName}) async {
    final uid = user.uid;
    final name = customName ??
        user.displayName ??
        (user.email?.split('@').first.capitalize() ?? 'ISAI Listener');
    final email = user.email ?? '';

    try {
      await _firestore.collection('profiles').doc(uid).set({
        'userId': uid,
        'username': email.split('@').first,
        'displayName': name,
        'email': email,
        'avatarUrl': user.photoURL ?? '',
        'language': 'Tamil',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      // Ignore offline write failures
    }
  }

  String _mapFirebaseError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'An account already exists with this email. Please sign in.';
      case 'invalid-email':
        return 'Invalid email format. Please enter a valid email.';
      case 'weak-password':
        return 'Password is too weak. Please use at least 6 characters.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password. Please check and try again.';
      case 'user-not-found':
        return 'No account found for this email.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      default:
        return e.message ?? 'Authentication error occurred.';
    }
  }
}

// Simple Result type (Kotlin-style)
class Result<T> {
  final T? _value;
  final String? _error;

  Result._success(this._value) : _error = null;
  Result._failure(this._error) : _value = null;

  static Result<T> success<T>(T value) => Result._success(value);
  static Result<T> failure<T>(String error) => Result._failure(error);

  bool get isSuccess => _error == null;
  bool get isFailure => _error != null;
  T get value => _value as T;
  String get error => _error ?? '';
}

// Providers
final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(
    FirebaseAuth.instance,
    FirebaseFirestore.instance,
  );
});

// Current user profile state (loaded from Firebase + local storage)
class UserProfileNotifier extends StateNotifier<UserProfile?> {
  final AuthService _authService;

  UserProfileNotifier(this._authService)
      : super(LocalStorageService.instance.getUserProfile());

  void setUserProfile(UserProfile profile) {
    state = profile;
  }

  void clearProfile() {
    state = null;
  }

  Future<void> loadFromFirebase(User user) async {
    final profile = await _authService.buildUserProfile(user);
    state = profile;
  }

  Future<void> updateDisplayName(String newName) async {
    final current = state;
    if (current == null) return;
    final updated = current.copyWith(displayName: newName);
    state = updated;
    await LocalStorageService.instance.saveUserProfile(updated);
    try {
      await _authService._firestore.collection('profiles').doc(current.id).set({
        'displayName': newName,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> updateLanguages(List<String> langs) async {
    final current = state;
    if (current == null) return;
    final updated =
        current.copyWith(preferredLanguages: langs.map(RelevanceEngine.normalizeLanguage).toList());
    state = updated;
    await LocalStorageService.instance.saveUserProfile(updated);
    CloudLibraryService.instance.syncPreferences(preferredLanguages: langs);
  }

  Future<void> updatePremium({required bool isPremium, String plan = 'FREE'}) async {
    final current = state;
    if (current == null) return;
    final updated =
        current.copyWith(isPremium: isPremium, selectedPlan: plan, subscriptionStatus: plan);
    state = updated;
    await LocalStorageService.instance.saveUserProfile(updated);
  }

  Future<void> setTesterMode(bool enabled) async {
    final current = state;
    if (current == null) return;
    final updated = current.copyWith(
      isTester: enabled,
      updateChannel: enabled ? 'BETA' : 'STABLE',
    );
    state = updated;
    await LocalStorageService.instance.saveUserProfile(updated);
    CloudLibraryService.instance.syncTesterStatus(
      current.id,
      enabled,
      enabled ? 'BETA' : 'STABLE',
    );
  }

  void clear() {
    state = null;
  }
}

final userProfileProvider =
    StateNotifierProvider<UserProfileNotifier, UserProfile?>((ref) {
  return UserProfileNotifier(ref.watch(authServiceProvider));
});

// Extension helper
extension StringCapitalize on String {
  String capitalize() =>
      isEmpty ? this : '${this[0].toUpperCase()}${substring(1)}';
}
