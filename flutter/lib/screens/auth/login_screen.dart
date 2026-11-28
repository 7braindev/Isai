// login_screen.dart
// ISAI - Full Authentication & Account Management Screen
// Full 1:1 parity with Android app (LoginScreen.kt)
// Integrated with Firebase Auth, Cloud Firestore, and Google Sign-In

import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';

enum FlutterAuthMode {
  signIn,
  register,
  forgotPassword,
  verifyEmail,
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  FlutterAuthMode _authMode = FlutterAuthMode.signIn;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isLoading = false;
  String? _statusMessage;
  String? _errorMessage;

  int _resendCooldown = 0;
  Timer? _cooldownTimer;

  static const _primaryGradient = AppTheme.primaryGradient;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _startCooldownTimer() {
    setState(() => _resendCooldown = 30);
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldown > 1) {
        setState(() => _resendCooldown -= 1);
      } else {
        setState(() => _resendCooldown = 0);
        timer.cancel();
      }
    });
  }

  void _onSuccess(String displayName) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '✨ Welcome to ISAI, $displayName!',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );

    // Open the app directly
    context.go('/home');
  }

  Future<void> _handleSignIn() async {
    final email = _emailController.text.trim();
    final pass = _passwordController.text.trim();

    if (email.isEmpty || pass.isEmpty) {
      setState(() => _errorMessage = 'Please enter both email and password.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final res = await authService.loginUser(email, pass);

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (res.isSuccess) {
        final profile = res.value;
        ref.read(userProfileProvider.notifier).setUserProfile(profile);
        _onSuccess(profile.displayName);
      } else {
        setState(() => _errorMessage = res.error);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Login failed: ${e.toString()}';
      });
    } finally {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleRegister() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final pass = _passwordController.text.trim();
    final confirmPass = _confirmPasswordController.text.trim();

    if (name.isEmpty || email.isEmpty || pass.isEmpty || confirmPass.isEmpty) {
      setState(() => _errorMessage = 'Please fill in all fields.');
      return;
    }

    if (pass.length < 6) {
      setState(() => _errorMessage = 'Password must be at least 6 characters.');
      return;
    }

    if (pass != confirmPass) {
      setState(() => _errorMessage = 'Passwords do not match.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final res = await authService.registerUser(name, email, pass);

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (res.isSuccess) {
        final profile = res.value;
        ref.read(userProfileProvider.notifier).setUserProfile(profile);
        setState(() {
          _authMode = FlutterAuthMode.verifyEmail;
          _statusMessage = 'Verification link sent to $email';
        });
        _startCooldownTimer();
      } else {
        setState(() => _errorMessage = res.error);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Registration failed: ${e.toString()}';
      });
    } finally {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final res = await authService.signInWithGoogle();

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (res.isSuccess) {
        final profile = res.value;
        ref.read(userProfileProvider.notifier).setUserProfile(profile);
        _onSuccess(profile.displayName);
      } else {
        if (!res.error.toLowerCase().contains('cancel')) {
          setState(() => _errorMessage = res.error);
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Google Sign-In failed: ${e.toString()}';
      });
    } finally {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleForgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _errorMessage = 'Please enter your account email.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final res = await authService.sendPasswordResetEmail(email);

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (res.isSuccess) {
        setState(() {
          _statusMessage = 'Password reset link sent to $email';
        });
      } else {
        setState(() => _errorMessage = res.error);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Password reset failed: ${e.toString()}';
      });
    } finally {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleCheckEmailVerified() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final verified = await authService.checkEmailVerified();

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (verified) {
        final user = authService.currentUser;
        if (user != null) {
          final profile = await authService.buildUserProfile(user);
          ref.read(userProfileProvider.notifier).setUserProfile(profile);
        }
        _onSuccess(_nameController.text.isNotEmpty
            ? _nameController.text
            : 'ISAI Listener');
      } else {
        setState(() {
          _errorMessage =
              'Email not verified yet. Please click the link in your email and retry.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Verification check failed: ${e.toString()}';
      });
    } finally {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleResendVerification() async {
    if (_resendCooldown > 0) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final res = await authService.resendVerificationEmail();

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (res.isSuccess) {
        setState(() {
          _statusMessage =
              'Verification email sent again. Please check inbox/spam.';
        });
        _startCooldownTimer();
      } else {
        setState(() => _errorMessage = res.error);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Resend failed: ${e.toString()}';
      });
    } finally {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.mainBackground,
      body: Stack(
        children: [
          // ── Ambient Background Lighting ──────────────────────────────────
          Positioned(
            top: -60,
            left: -60,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.primaryPurple.withValues(alpha: 0.14),
              ),
            ),
          ),
          Positioned(
            bottom: -60,
            right: -60,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.secondaryNeonPink.withValues(alpha: 0.12),
              ),
            ),
          ),

          // ── Top Navigation Bar (Back Button only if opened from inside the app) ──
          if (context.canPop())
            SafeArea(
              child: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12, top: 8),
                  child: IconButton(
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: AppTheme.secondaryText,
                      size: 20,
                    ),
                    onPressed: () => context.pop(),
                  ),
                ),
              ),
            ),

          // ── Scrollable Body Content ──────────────────────────────────────
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 10),

                      // 1. ISAI Music Brand Header
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          gradient: _primaryGradient,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.3),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.primaryPurple.withValues(alpha: 0.4),
                              blurRadius: 20,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Image.asset(
                              'assets/images/logo_trans.png',
                              width: 50,
                              height: 50,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 36,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Brand Title
                      RichText(
                        text: const TextSpan(
                          children: [
                            TextSpan(
                              text: 'ISAI ',
                              style: TextStyle(
                                color: AppTheme.primaryText,
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                              ),
                            ),
                            TextSpan(
                              text: 'Music',
                              style: TextStyle(
                                color: AppTheme.secondaryNeonPink,
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Dynamic Subtitle
                      Text(
                        _getSubtitleText(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppTheme.secondaryText,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 22),

                      // 2. Glassmorphic Auth Card
                      ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                          child: Container(
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: AppTheme.cardBackground.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: AppTheme.borderAndDivider,
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.4),
                                  blurRadius: 28,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Alerts
                                if (_statusMessage != null) ...[
                                  _buildAlertBanner(
                                    message: _statusMessage!,
                                    icon: Icons.check_circle_rounded,
                                    bgColor: const Color(0xFF10B981).withValues(alpha: 0.15),
                                    borderColor: const Color(0xFF10B981).withValues(alpha: 0.4),
                                    textColor: const Color(0xFF34D399),
                                  ),
                                  const SizedBox(height: 16),
                                ],

                                if (_errorMessage != null) ...[
                                  _buildAlertBanner(
                                    message: _errorMessage!,
                                    icon: Icons.warning_rounded,
                                    bgColor: const Color(0xFFEF4444).withValues(alpha: 0.15),
                                    borderColor: const Color(0xFFEF4444).withValues(alpha: 0.4),
                                    textColor: const Color(0xFFF87171),
                                  ),
                                  const SizedBox(height: 16),
                                ],

                                // Segmented Tab Switcher (Sign In vs Create Account)
                                if (_authMode == FlutterAuthMode.signIn ||
                                    _authMode == FlutterAuthMode.register) ...[
                                  _buildTabSwitcher(),
                                  const SizedBox(height: 20),
                                ],

                                // Active Form View
                                if (_authMode == FlutterAuthMode.signIn)
                                  _buildSignInForm(),
                                if (_authMode == FlutterAuthMode.register)
                                  _buildRegisterForm(),
                                if (_authMode == FlutterAuthMode.forgotPassword)
                                  _buildForgotPasswordForm(),
                                if (_authMode == FlutterAuthMode.verifyEmail)
                                  _buildVerifyEmailForm(),

                                // Continue as Guest
                                if (_authMode != FlutterAuthMode.verifyEmail) ...[
                                  const SizedBox(height: 18),
                                  GestureDetector(
                                    onTap: () => _onSuccess('Guest Listener'),
                                    child: const Text(
                                      'Want to explore first? Continue as Guest →',
                                      style: TextStyle(
                                        color: Color(0xFF94A3B8),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),

                      // 3. Footer Branding
                      const Text(
                        'Protected by Firebase Security • High-Fidelity Audio',
                        style: TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 11,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // P O W E R E D   B Y   J E E V A
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 4,
                            height: 4,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFF00F0FF),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ShaderMask(
                            shaderCallback: (bounds) => const LinearGradient(
                              colors: [
                                Color(0xFF00F0FF),
                                Color(0xFF7000FF),
                                Color(0xFFFF007A),
                              ],
                            ).createShader(bounds),
                            child: const Text(
                              'P O W E R E D   B Y   J E E V A',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 3.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 4,
                            height: 4,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFFFF007A),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getSubtitleText() {
    switch (_authMode) {
      case FlutterAuthMode.signIn:
        return 'Welcome back! Ready for unlimited music?';
      case FlutterAuthMode.register:
        return 'Create your account to sync favorites & playlists';
      case FlutterAuthMode.forgotPassword:
        return 'Enter your email to receive a password reset link';
      case FlutterAuthMode.verifyEmail:
        return 'Verify your email address to continue';
    }
  }

  Widget _buildTabSwitcher() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _authMode = FlutterAuthMode.signIn;
                  _errorMessage = null;
                  _statusMessage = null;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  gradient: _authMode == FlutterAuthMode.signIn
                      ? _primaryGradient
                      : null,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    'Sign In',
                    style: TextStyle(
                      color: _authMode == FlutterAuthMode.signIn
                          ? Colors.white
                          : const Color(0xFF94A3B8),
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _authMode = FlutterAuthMode.register;
                  _errorMessage = null;
                  _statusMessage = null;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  gradient: _authMode == FlutterAuthMode.register
                      ? _primaryGradient
                      : null,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    'Create Account',
                    style: TextStyle(
                      color: _authMode == FlutterAuthMode.register
                          ? Colors.white
                          : const Color(0xFF94A3B8),
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignInForm() {
    return Column(
      children: [
        _buildTextField(
          controller: _emailController,
          label: 'Email Address',
          icon: Icons.mail_outline_rounded,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 14),
        _buildTextField(
          controller: _passwordController,
          label: 'Password',
          icon: Icons.lock_outline_rounded,
          isPassword: true,
          isPasswordVisible: _isPasswordVisible,
          onToggleVisibility: () =>
              setState(() => _isPasswordVisible = !_isPasswordVisible),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _authMode = FlutterAuthMode.forgotPassword;
                  _errorMessage = null;
                  _statusMessage = null;
                });
              },
              child: const Text(
                'Forgot password?',
                style: TextStyle(
                  color: Color(0xFF06B6D4),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Sign In Button
        _buildGradientButton(
          label: 'Sign In',
          onPressed: _handleSignIn,
        ),
        const SizedBox(height: 16),

        _buildOrDivider(),
        const SizedBox(height: 16),

        // Google Sign-In Button
        _buildGoogleButton(),
      ],
    );
  }

  Widget _buildRegisterForm() {
    return Column(
      children: [
        _buildTextField(
          controller: _nameController,
          label: 'Your Name',
          icon: Icons.person_outline_rounded,
        ),
        const SizedBox(height: 12),
        _buildTextField(
          controller: _emailController,
          label: 'Email Address',
          icon: Icons.mail_outline_rounded,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 12),
        _buildTextField(
          controller: _passwordController,
          label: 'Password (min 6 chars)',
          icon: Icons.lock_outline_rounded,
          isPassword: true,
          isPasswordVisible: _isPasswordVisible,
          onToggleVisibility: () =>
              setState(() => _isPasswordVisible = !_isPasswordVisible),
        ),
        const SizedBox(height: 12),
        _buildTextField(
          controller: _confirmPasswordController,
          label: 'Confirm Password',
          icon: Icons.lock_outline_rounded,
          isPassword: true,
          isPasswordVisible: _isConfirmPasswordVisible,
          onToggleVisibility: () => setState(
              () => _isConfirmPasswordVisible = !_isConfirmPasswordVisible),
        ),
        const SizedBox(height: 20),

        // Create Account Button
        _buildGradientButton(
          label: 'Create Account',
          onPressed: _handleRegister,
        ),
        const SizedBox(height: 16),

        _buildOrDivider(),
        const SizedBox(height: 16),

        // Google Sign-In Button
        _buildGoogleButton(),
      ],
    );
  }

  Widget _buildForgotPasswordForm() {
    return Column(
      children: [
        _buildTextField(
          controller: _emailController,
          label: 'Account Email',
          icon: Icons.mail_outline_rounded,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 20),
        _buildGradientButton(
          label: 'Send Reset Link',
          onPressed: _handleForgotPassword,
        ),
        const SizedBox(height: 14),
        TextButton(
          onPressed: () {
            setState(() {
              _authMode = FlutterAuthMode.signIn;
              _errorMessage = null;
              _statusMessage = null;
            });
          },
          child: const Text(
            '← Back to Sign In',
            style: TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVerifyEmailForm() {
    return Column(
      children: [
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF06B6D4).withValues(alpha: 0.15),
          ),
          child: const Center(
            child: Icon(
              Icons.mail_outline_rounded,
              color: Color(0xFF06B6D4),
              size: 28,
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Check Your Inbox',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'We sent a verification link to ${_emailController.text}. Please click it to verify your account.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF94A3B8),
            fontSize: 12.5,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 20),

        // Verified Button
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: _isLoading ? null : _handleCheckEmailVerified,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(Colors.white),
                    ),
                  )
                : const Text(
                    'I Have Verified My Email',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
          ),
        ),
        const SizedBox(height: 10),

        // Resend Button
        SizedBox(
          width: double.infinity,
          height: 44,
          child: OutlinedButton(
            onPressed: (_resendCooldown == 0 && !_isLoading)
                ? _handleResendVerification
                : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF06B6D4),
              side: BorderSide(
                color: _resendCooldown > 0
                    ? Colors.white.withValues(alpha: 0.1)
                    : const Color(0xFF06B6D4).withValues(alpha: 0.5),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(
              _resendCooldown > 0
                  ? 'Resend in ${_resendCooldown}s'
                  : 'Resend Verification Email',
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
        ),
        const SizedBox(height: 10),

        TextButton(
          onPressed: () {
            setState(() {
              _authMode = FlutterAuthMode.signIn;
              _errorMessage = null;
              _statusMessage = null;
            });
          },
          child: const Text(
            'Back to Sign In',
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool isPassword = false,
    bool isPasswordVisible = false,
    VoidCallback? onToggleVisibility,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: isPassword && !isPasswordVisible,
      keyboardType: keyboardType,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
        prefixIcon: Icon(icon, color: const Color(0xFF64748B), size: 20),
        suffixIcon: isPassword
            ? IconButton(
                icon: Icon(
                  isPasswordVisible
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: const Color(0xFF64748B),
                  size: 20,
                ),
                onPressed: onToggleVisibility,
              )
            : null,
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.03),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF06B6D4), width: 1.2),
        ),
      ),
    );
  }

  Widget _buildGradientButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: Container(
        decoration: BoxDecoration(
          gradient: _primaryGradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8B5CF6).withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: _isLoading ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(Colors.white),
                  ),
                )
              : Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildOrDivider() {
    return Row(
      children: [
        Expanded(
          child: Divider(
            color: Colors.white.withValues(alpha: 0.1),
            thickness: 1,
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'OR',
            style: TextStyle(
              color: Color(0xFF64748B),
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
        ),
        Expanded(
          child: Divider(
            color: Colors.white.withValues(alpha: 0.1),
            thickness: 1,
          ),
        ),
      ],
    );
  }

  Widget _buildGoogleButton() {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        onPressed: _isLoading ? null : _handleGoogleSignIn,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white.withValues(alpha: 0.04),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.12),
            width: 1.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
              child: const Center(
                child: Text(
                  'G',
                  style: TextStyle(
                    color: Color(0xFF4285F4),
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Continue with Google',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertBanner({
    required String message,
    required IconData icon,
    required Color bgColor,
    required Color borderColor,
    required Color textColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(icon, color: textColor, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: textColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
