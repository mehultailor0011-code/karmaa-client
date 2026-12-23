import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ClientProfile {
  const ClientProfile({required this.id, required this.name});

  final String id;
  final String name;
}

class AuthController extends ChangeNotifier {
  AuthController(this._client) {
    _authSubscription = _client.auth.onAuthStateChange.listen(
      _handleAuthChange,
    );
    final session = _client.auth.currentSession;
    if (session != null) {
      _phase = _AuthPhase.checking;
      unawaited(_validateClient(session.user.id));
    }
  }

  final SupabaseClient _client;
  late final StreamSubscription<AuthState> _authSubscription;
  _AuthPhase _phase = _AuthPhase.signedOut;
  ClientProfile? _profile;
  String? _errorMessage;
  String? _validatingUserId;
  Future<void>? _validationFuture;
  bool _signInPending = false;
  bool _signOutPending = false;

  bool get isChecking => _phase == _AuthPhase.checking;
  bool get isSignedIn => _phase == _AuthPhase.signedIn;
  ClientProfile? get profile => _profile;
  String? get errorMessage => _errorMessage;

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    _signInPending = true;
    _phase = _AuthPhase.checking;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null) {
        await _rejectSession('Login nahi ho saka. Dobara koshish karein.');
        return;
      }
      await _validateClient(user.id);
    } on AuthException catch (error) {
      if (error.code == 'invalid_credentials') {
        _phase = _AuthPhase.signedOut;
        _profile = null;
        _errorMessage = 'Email ya password galat hai';
        notifyListeners();
      } else {
        await _rejectSession('Login nahi ho saka. Dobara koshish karein.');
      }
    } catch (_) {
      await _rejectSession('Login nahi ho saka. Dobara koshish karein.');
    } finally {
      _signInPending = false;
      notifyListeners();
    }
  }

  Future<bool> signOut() async {
    _signOutPending = true;
    try {
      await _client.auth.signOut();
      _phase = _AuthPhase.signedOut;
      _profile = null;
      _errorMessage = null;
      return true;
    } catch (_) {
      _errorMessage = 'Logout nahi ho saka. Dobara koshish karein.';
      return false;
    } finally {
      _signOutPending = false;
      notifyListeners();
    }
  }

  void _handleAuthChange(AuthState state) {
    if (_signInPending || _signOutPending) return;

    final session = state.session;
    if (session == null) {
      _phase = _AuthPhase.signedOut;
      _profile = null;
      _errorMessage = null;
      notifyListeners();
    } else {
      unawaited(_validateClient(session.user.id));
    }
  }

  Future<void> _validateClient(String userId) {
    if (_phase == _AuthPhase.signedIn && _profile?.id == userId) {
      return Future<void>.value();
    }
    if (_validatingUserId == userId && _validationFuture != null) {
      return _validationFuture!;
    }

    _validatingUserId = userId;
    final future = _loadActiveClient(userId);
    _validationFuture = future;
    return future.whenComplete(() {
      if (_validatingUserId == userId) {
        _validatingUserId = null;
        _validationFuture = null;
      }
    });
  }

  Future<void> _loadActiveClient(String userId) async {
    _phase = _AuthPhase.checking;
    notifyListeners();

    try {
      final row = await _client
          .from('client_users')
          .select('name,status')
          .eq('id', userId)
          .maybeSingle();

      if (row == null || row['status'] != 'active') {
        await _rejectSession('Access nahi hai');
        return;
      }

      final rawName = row['name'];
      _profile = ClientProfile(
        id: userId,
        name: rawName is String && rawName.trim().isNotEmpty
            ? rawName.trim()
            : 'Client',
      );
      _phase = _AuthPhase.signedIn;
      _errorMessage = null;
      notifyListeners();
    } catch (_) {
      await _rejectSession('Login nahi ho saka. Dobara koshish karein.');
    }
  }

  Future<void> _rejectSession(String message) async {
    _phase = _AuthPhase.signedOut;
    _profile = null;
    _errorMessage = message;
    _signOutPending = true;
    notifyListeners();
    try {
      await _client.auth.signOut();
    } catch (error) {
      _errorMessage = '$message. Session sign-out nahi ho saka.';
    } finally {
      _signOutPending = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    unawaited(_authSubscription.cancel());
    super.dispose();
  }
}

enum _AuthPhase { checking, signedOut, signedIn }
