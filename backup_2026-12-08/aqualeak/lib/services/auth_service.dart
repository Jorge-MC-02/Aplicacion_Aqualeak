import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  static const _keyIsRegistered = 'aqualeak_is_registered';
  static const _keyIsLoggedIn = 'aqualeak_is_logged_in';
  static const _keyUsersList = 'aqualeak_users_list';
  static const _keyFirstUser = 'aqualeak_first_user';
  static const _keyActiveEmail = 'aqualeak_active_email';
  static const _keyName = 'aqualeak_user_name';
  static const _keyEmail = 'aqualeak_user_email';
  static const _keyPassword = 'aqualeak_user_password';
  static const _keyMaxAllowedFlow = 'aqualeak_max_allowed_flow';

  Future<List> _readUsers(SharedPreferences prefs) async {
    final rawList = prefs.getString(_keyUsersList);
    if (rawList != null && rawList.isNotEmpty) {
      return jsonDecode(rawList) as List;
    }

    final legacyEmail = (prefs.getString(_keyEmail) ?? '').trim().toLowerCase();
    final legacyPassword = prefs.getString(_keyPassword) ?? '';
    if (legacyEmail.isNotEmpty && legacyPassword.isNotEmpty) {
      final legacyName = (prefs.getString(_keyName) ?? 'Operador').trim();
      final migrated = [
        {
          'name': legacyName.isEmpty ? 'Operador' : legacyName,
          'email': legacyEmail,
          'password': legacyPassword,
        }
      ];
      await prefs.setString(_keyUsersList, jsonEncode(migrated));
      await prefs.setString(_keyFirstUser, jsonEncode(migrated.first));
      return migrated;
    }

    return [];
  }

  Future _getFirstUser(SharedPreferences prefs) async {
    final rawFirst = prefs.getString(_keyFirstUser);
    if (rawFirst != null && rawFirst.isNotEmpty) {
      return jsonDecode(rawFirst) as Map;
    }

    final users = await _readUsers(prefs);
    if (users.isNotEmpty) {
      final first = users.first as Map;
      await prefs.setString(_keyFirstUser, jsonEncode(first));
      return first;
    }

    return null;
  }

  Future<bool> hasPrimaryUser() async {
    final prefs = await SharedPreferences.getInstance();
    final first = await _getFirstUser(prefs);
    return first != null;
  }

  Future<String> getPrimaryUserLabel() async {
    final prefs = await SharedPreferences.getInstance();
    final first = await _getFirstUser(prefs);
    if (first == null) return '';
    final name = (first['name'] ?? '').toString().trim();
    final email = (first['email'] ?? '').toString().trim();
    if (name.isNotEmpty && email.isNotEmpty) return '$name ($email)';
    return email.isNotEmpty ? email : name;
  }

  Future<bool> verifyPrimaryPassword(String password) async {
    final prefs = await SharedPreferences.getInstance();
    final first = await _getFirstUser(prefs);
    if (first == null) return true;
    final primaryPassword = (first['password'] ?? '').toString();
    return password == primaryPassword;
  }

  Future<bool> isUserRegistered() async {
    final prefs = await SharedPreferences.getInstance();
    final users = await _readUsers(prefs);
    return users.isNotEmpty || (prefs.getBool(_keyIsRegistered) ?? false);
  }

  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsLoggedIn) ?? false;
  }

  Future<String> getUserName() async {
    final prefs = await SharedPreferences.getInstance();
    final users = await _readUsers(prefs);
    final activeEmail =
        (prefs.getString(_keyActiveEmail) ?? '').trim().toLowerCase();

    if (activeEmail.isNotEmpty) {
      for (final item in users) {
        final user = item as Map;
        if ((user['email'] ?? '').toString().toLowerCase() == activeEmail) {
          final name = (user['name'] ?? '').toString().trim();
          if (name.isNotEmpty) return name;
        }
      }
    }

    return prefs.getString(_keyName) ?? 'Operador';
  }

  Future<String> getSavedEmail() async {
    final prefs = await SharedPreferences.getInstance();
    final activeEmail =
        (prefs.getString(_keyActiveEmail) ?? '').trim().toLowerCase();
    if (activeEmail.isNotEmpty) return activeEmail;
    return prefs.getString(_keyEmail) ?? '';
  }

  Future<bool> registerUser({
    required String name,
    required String email,
    required String password,
    String? adminPassword,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final firstUser = await _getFirstUser(prefs);

    if (firstUser != null) {
      final primaryPassword = (firstUser['password'] ?? '').toString();
      if (adminPassword == null || adminPassword != primaryPassword) {
        return false;
      }
    }

    final cleanName = name.trim().isEmpty ? 'Operador' : name.trim();
    final cleanEmail = email.trim().toLowerCase();

    final users = await _readUsers(prefs);
    final existingIndex = users.indexWhere((item) {
      final u = item as Map;
      return (u['email'] ?? '').toString().toLowerCase() == cleanEmail;
    });

    final newEntry = {
      'name': cleanName,
      'email': cleanEmail,
      'password': password,
    };

    if (firstUser == null) {
      await prefs.setString(_keyFirstUser, jsonEncode(newEntry));
    }

    if (existingIndex >= 0) {
      users[existingIndex] = newEntry;
    } else {
      users.add(newEntry);
    }

    await prefs.setString(_keyUsersList, jsonEncode(users));
    await prefs.setString(_keyActiveEmail, cleanEmail);
    await prefs.setString(_keyName, cleanName);
    await prefs.setString(_keyEmail, cleanEmail);
    await prefs.setString(_keyPassword, password);
    await prefs.setBool(_keyIsRegistered, true);
    await prefs.setBool(_keyIsLoggedIn, true);
    return true;
  }

  Future<double> getMaxAllowedFlow() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_keyMaxAllowedFlow) ?? 15.0;
  }

  Future<void> setMaxAllowedFlow(double flowLpm) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_keyMaxAllowedFlow, flowLpm);
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return false;

    final users = await _readUsers(prefs);
    for (final item in users) {
      final user = item as Map;
      final savedEmail = (user['email'] ?? '').toString().toLowerCase();
      final savedPassword = (user['password'] ?? '').toString();
      if (savedEmail == cleanEmail && savedPassword == password) {
        final savedName = (user['name'] ?? 'Operador').toString().trim();
        await prefs.setString(_keyActiveEmail, savedEmail);
        await prefs.setString(_keyName, savedName);
        await prefs.setString(_keyEmail, savedEmail);
        await prefs.setString(_keyPassword, savedPassword);
        await prefs.setBool(_keyIsLoggedIn, true);
        return true;
      }
    }

    return false;
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsLoggedIn, false);
  }
}