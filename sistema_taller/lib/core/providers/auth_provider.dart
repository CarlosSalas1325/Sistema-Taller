import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide Column, Table;
import 'dart:convert';
import '../database/app_database.dart';
import '../providers/database_provider.dart';

class AuthState {
  final User? currentUser;
  final bool isLoading;
  final String? errorMessage;

  const AuthState({
    this.currentUser,
    this.isLoading = false,
    this.errorMessage,
  });

  bool get isAuthenticated => currentUser != null;
  bool get isAdmin => currentUser?.role == 'admin';

  AuthState copyWith({
    User? currentUser,
    bool? isLoading,
    String? errorMessage,
    bool clearUser = false,
    bool clearError = false,
  }) {
    return AuthState(
      currentUser: clearUser ? null : currentUser ?? this.currentUser,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final AppDatabase _db;

  AuthNotifier(this._db) : super(const AuthState());

  Future<bool> login(String username, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final hash = _hashPassword(password);
      final user = await (_db.select(_db.users)
            ..where((u) =>
                u.username.equals(username) &
                u.passwordHash.equals(hash) &
                u.isActive.equals(true)))
          .getSingleOrNull();

      if (user == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Usuario o contraseña incorrectos',
        );
        return false;
      }

      state = state.copyWith(
        isLoading: false,
        currentUser: user,
        clearError: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al iniciar sesión',
      );
      return false;
    }
  }

  void logout() {
    state = const AuthState();
  }

  static String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    return sha256.convert(bytes).toString();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final db = ref.watch(databaseProvider);
  return AuthNotifier(db);
});
