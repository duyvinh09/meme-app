import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/services/local_settings_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/user_repository.dart';

class AuthController extends ChangeNotifier {
  final AuthRepository authRepository;
  final UserRepository userRepository;
  final LocalSettingsService localSettingsService;

  AuthController({
    required this.authRepository,
    required this.userRepository,
    required this.localSettingsService,
  });

  User? user;
  bool isLoading = false;
  String? error;
  bool _registering = false;

  StreamSubscription<User?>? _authSub;

  void init() {
    _authSub?.cancel();

    _authSub = authRepository.authStateChanges().listen((firebaseUser) {
      if (_registering) return;
      user = firebaseUser;
      if (user != null) {
        userRepository.updateUserPresence(user!.uid, isOnline: true);
        NotificationService.instance.syncTokenForUser(user!.uid);
        NotificationService.instance
            .scheduleGenZDailyReminders(checkSpentTodayForUid: user!.uid);
        localSettingsService.setActiveUser(user!.uid);
        userRepository.getUserProfile(user!.uid).then((profile) {
          if (profile != null) {
            localSettingsService.syncFromUserProfile(profile);
            NotificationService.instance.scheduleBirthdayReminder(
              dateOfBirth: profile.dateOfBirth,
              name: profile.name,
              language: profile.language,
            );
            NotificationService.instance.checkAndShowBirthdayGreeting(
              user: profile,
              language: profile.language,
            );
          }
        });
      } else {
        localSettingsService.setActiveUser(null);
      }
      notifyListeners();
    });
  }

  Future<bool> login(String email, String password) async {
    try {
      isLoading = true;
      error = null;
      notifyListeners();

      final credential = await authRepository.login(
        email: email.trim(),
        password: password,
      );

      user = credential.user;
      if (user != null) {
        localSettingsService.setActiveUser(user!.uid);
        final profile = await userRepository.getUserProfile(user!.uid);
        if (profile != null) {
          await localSettingsService.syncFromUserProfile(profile);
          NotificationService.instance.scheduleBirthdayReminder(
            dateOfBirth: profile.dateOfBirth,
            name: profile.name,
            language: profile.language,
          );
          NotificationService.instance.checkAndShowBirthdayGreeting(
            user: profile,
            language: profile.language,
          );
        }
      }
      return true;
    } on FirebaseAuthException catch (e) {
      error = _firebaseErrorMessage(e, fallback: 'Đăng nhập thất bại');
      return false;
    } catch (e) {
      debugPrint('login error: $e');
      error = 'Đăng nhập thất bại';
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String name,
    required String username,
    required String email,
    required String password,
    DateTime? dateOfBirth,
  }) async {
    if (isLoading) return false;
    User? newlyRegistered;
    _registering = true;
    try {
      isLoading = true;
      error = null;
      notifyListeners();

      final cleanedName = name.trim();
      final cleanedEmail = email.trim();
      final cleanedUsername = username.trim().toLowerCase();

      if (cleanedName.isEmpty) {
        error = 'Vui lòng nhập tên';
        return false;
      }

      if (AppValidators.username(cleanedUsername) != null) {
        error = 'invalid-username';
        return false;
      }
      await userRepository.checkUsernameSetup();

      final credential = await authRepository.register(
        email: cleanedEmail,
        password: password,
      );

      newlyRegistered = credential.user;
      final registered = newlyRegistered;
      if (registered == null) return false;

      try {
        await registered.updateDisplayName(cleanedName);
      } catch (_) {}

      final now = DateTime.now();

      await userRepository.createUserProfile(
        UserModel(
          uid: registered.uid,
          name: cleanedName,
          username: cleanedUsername,
          email: cleanedEmail,
          avatarUrl: '',
          currency: 'VND',
          language: 'vi',
          themeMode: 'system',
          currentStreak: 0,
          bestStreak: 0,
          createdAt: now,
          lastActiveDate: now,
          isOnline: true,
          lastSeen: now,
          chatBubbleTheme: 'default',
          cameraTheme: 'classic_dark',
          dateOfBirth: dateOfBirth,
        ),
      );
      user = registered;
      localSettingsService.setActiveUser(registered.uid);
      unawaited(NotificationService.instance.syncTokenForUser(registered.uid));

      if (dateOfBirth != null) {
        NotificationService.instance.scheduleBirthdayReminder(
          dateOfBirth: dateOfBirth,
          name: cleanedName,
          language: 'vi',
        );
      }

      return true;
    } on FirebaseAuthException catch (e) {
      debugPrint(
          'FirebaseAuthException during register: ${e.code} - ${e.message}');
      error = _firebaseErrorMessage(e, fallback: 'Đăng ký thất bại');
      return false;
    } on FirebaseException catch (e) {
      if (e.code == 'username-taken' || e.code == 'permission-denied') {
        try {
          await newlyRegistered?.delete();
        } on FirebaseAuthException {
          await authRepository.logout();
        }
        error = e.code == 'username-taken' ? e.code : 'username-unavailable';
        return false;
      }
      if (e.code == 'username-setup-pending') {
        error = e.code;
        return false;
      }
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        error = 'username-network-error';
        return false;
      }
      debugPrint('FirebaseException during register: ${e.code} - ${e.message}');
      error =
          _firebaseErrorMessage(e, fallback: 'Lỗi lưu trữ dữ liệu tài khoản');
      return false;
    } catch (e) {
      debugPrint('register error: $e');
      error = 'Đăng ký thất bại: $e';
      return false;
    } finally {
      _registering = false;
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    try {
      final currentUid = user?.uid;
      if (currentUid != null) {
        await userRepository.updateUserPresence(currentUid, isOnline: false);
        await NotificationService.instance.removeTokenForUser(currentUid);
      }
      await authRepository.logout();
      localSettingsService.setActiveUser(null);
      user = null;
      error = null;
      notifyListeners();
    } catch (e) {
      debugPrint('logout error: $e');
    }
  }

  Future<bool> sendResetPassword(String email) async {
    try {
      isLoading = true;
      error = null;
      notifyListeners();

      await authRepository.sendPasswordReset(email.trim());
      return true;
    } on FirebaseAuthException catch (e) {
      error = _firebaseErrorMessage(e,
          fallback: 'Gửi email đặt lại mật khẩu thất bại');
      return false;
    } on FirebaseException catch (e) {
      error = _firebaseErrorMessage(e,
          fallback: 'Gửi email đặt lại mật khẩu thất bại');
      return false;
    } catch (e) {
      debugPrint('sendResetPassword error: $e');
      error = 'Gửi email đặt lại mật khẩu thất bại';
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  String _firebaseErrorMessage(
    dynamic e, {
    required String fallback,
  }) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return 'Email không hợp lệ';
        case 'user-disabled':
          return 'Tài khoản đã bị vô hiệu hoá';
        case 'user-not-found':
          return 'Không tìm thấy tài khoản';
        case 'wrong-password':
          return 'Mật khẩu không đúng';
        case 'invalid-credential':
          return 'Email hoặc mật khẩu không đúng';
        case 'email-already-in-use':
          return 'Email này đã được đăng ký tài khoản';
        case 'weak-password':
          return 'Mật khẩu quá yếu (cần tối thiểu 6 ký tự)';
        case 'operation-not-allowed':
          return 'Phương thức đăng ký Email/Password chưa được kích hoạt trên Firebase Console';
        case 'network-request-failed':
          return 'Lỗi kết nối mạng, vui lòng kiểm tra Internet';
        case 'too-many-requests':
          return 'Bạn thao tác quá nhiều lần, vui lòng thử lại sau';
        default:
          return e.message ?? fallback;
      }
    } else if (e is FirebaseException) {
      switch (e.code) {
        case 'permission-denied':
          return 'Không có quyền truy cập cơ sở dữ liệu (Firestore Rules)';
        case 'unavailable':
          return 'Dịch vụ tạm thời không khả dụng, vui lòng thử lại sau';
        default:
          return e.message ?? fallback;
      }
    }
    return fallback;
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
