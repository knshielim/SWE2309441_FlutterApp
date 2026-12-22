import 'package:flutter/material.dart';
import '../utils/validators.dart';
import 'package:easy_localization/easy_localization.dart';
import '../theme/app_theme.dart';
import '../services/auth_service.dart';
import '../services/session_monitor.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;
  DateTime? _signedOutAt; // set when the last sign-out was not done with Log out

  @override
  void initState() {
    super.initState();
    SessionMonitor.unexpectedSignOutTime().then((at) {
      if (mounted && at != null) setState(() => _signedOutAt = at);
    });
    // The record may be saved a moment after this page opens
    SessionMonitor.unexpected.addListener(_onUnexpected);
  }

  void _onUnexpected() {
    if (mounted) setState(() => _signedOutAt = SessionMonitor.unexpected.value);
  }

  // Shows this phone's sign-in history, to find out why the app went back to sign-in.
  Future<void> _showHistory() async {
    final items = await SessionMonitor.history();
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('signin_history'.tr()),
        content: SizedBox(
          width: double.maxFinite,
          child: items.isEmpty
              ? Text('signin_history_empty'.tr())
              : ListView(
                  shrinkWrap: true,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text('signin_history_note'.tr(),
                          style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                    ),
                    for (final (t, e) in items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text('${DateFormat('d MMM HH:mm:ss').format(t)}  $e',
                            style: const TextStyle(fontSize: 12.5)),
                      ),
                  ],
                ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text('ok'.tr()))],
      ),
    );
  }
  final _formKey = GlobalKey<FormState>();

  // Signs in with email and password.
  Future<void> _login() async {
    if (!(_formKey.currentState?.validate() ?? true)) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      await AuthService.login(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );
      // Back to the root; AuthWrapper now sees the signed-in user and opens the app.
      await SessionMonitor.clearUnexpected();
      if (mounted) Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
    } on Exception catch (e) {
      setState(
        () => _errorMessage = e.toString().replaceAll('Exception: ', ''),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Opens a dialog to send a password reset email.
  Future<void> _resetPassword() async {
    final emailController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('reset_password'.tr()),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: 'email'.tr(),
              hintText: 'enter_email_hint'.tr(),
              prefixIcon: const Icon(
                Icons.email_outlined,
                color: AppColors.textGrey,
              ),
            ),
            autocorrect: false,
            validator: Validators.email,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          ElevatedButton(
            onPressed: () async {
              if (formKey.currentState!.validate()) {
                // Taken before the await: the dialog's context is gone once it closes
                final messenger = ScaffoldMessenger.of(context);
                final navigator = Navigator.of(dialogContext);
                try {
                  await AuthService.resetPassword(
                    email: emailController.text.trim(),
                  );
                  navigator.pop();
                  messenger.showSnackBar(
                    SnackBar(content: Text('password_reset_sent'.tr())),
                  );
                } catch (e) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('error: ${e.toString()}')),
                  );
                }
              }
            },
            child: Text('send'.tr()),
          ),
        ],
      ),
    );
  }

  // Signs in with a Google account.
  Future<void> _signInWithGoogle() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      await AuthService.signInWithGoogle();
      // Back to the root; AuthWrapper now sees the signed-in user and opens the app.
      await SessionMonitor.clearUnexpected();
      if (mounted) Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
    } on Exception catch (e) {
      setState(
        () => _errorMessage = e.toString().replaceAll('Exception: ', ''),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    SessionMonitor.unexpected.removeListener(_onUnexpected);
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Teal paw pattern background (top section)
          Container(
            height: MediaQuery.of(context).size.height * 0.38,
            decoration: const BoxDecoration(
              color: AppColors.primaryTeal,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(40),
                bottomRight: Radius.circular(40),
              ),
            ),
            child: Stack(
              children: [
                // Paw print pattern overlay
                Opacity(
                  opacity: 0.15,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 5,
                          childAspectRatio: 1,
                        ),
                    itemCount: 50,
                    itemBuilder: (_, a) =>
                        const Icon(Icons.pets, color: Colors.white, size: 28),
                  ),
                ),
                // Logo centred
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.darkTeal.withValues(alpha: 0.3),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Image.asset(
                            'assets/images/logo.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'HavaPaw',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                      Text(
                        'smart_pet_collar_app'.tr(),
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white70,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Login form
          SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).size.height * 0.32,
                left: 24,
                right: 24,
                bottom: 24,
              ),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.cardWhite,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.slateDark.withValues(alpha: 0.08),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'login'.tr(),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.slateDark,
                        ),
                      ),
                      Text(
                        'welcome_back'.tr(),
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textGrey,
                        ),
                      ),
                      if (_signedOutAt != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.lightTeal,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.info_outline, color: AppColors.primaryTeal, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  (SessionMonitor.reinstalledThisStart ? 'signed_out_reinstalled' : 'signed_out_unexpectedly').tr(namedArgs: {
                                    'time': DateFormat('d MMM, HH:mm').format(_signedOutAt!),
                                  }),
                                  style: const TextStyle(fontSize: 13, color: AppColors.slateDark),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'email'.tr(),
                          hintText: 'enter_email_hint'.tr(),
                          prefixIcon: const Icon(
                            Icons.email_outlined,
                            color: AppColors.textGrey,
                          ),
                        ),
                        autocorrect: false,
                        validator: Validators.email,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'password'.tr(),
                          hintText: 'enter_password_hint'.tr(),
                          prefixIcon: const Icon(
                            Icons.lock_outline,
                            color: AppColors.textGrey,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: AppColors.textGrey,
                            ),
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                          ),
                        ),
                        validator: Validators.loginPassword,
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _resetPassword,
                          child: Text(
                            'forgot_password'.tr(),
                            style: const TextStyle(
                              color: AppColors.primaryTeal,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.alertRed.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline,
                                color: AppColors.alertRed,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: const TextStyle(
                                    color: AppColors.alertRed,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: _isLoading ? null : _login,
                        child: _isLoading
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : Text('login'.tr()),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          const Expanded(child: Divider()),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              'or_login_with'.tr(),
                              style: TextStyle(
                                color: AppColors.textGrey,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const Expanded(child: Divider()),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          icon: const Text(
                            'G',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Colors.red,
                              fontSize: 18,
                            ),
                          ),
                          label: Text(
                            'google'.tr(),
                            style: const TextStyle(color: AppColors.slateDark),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            side: const BorderSide(color: AppColors.divider),
                          ),
                          onPressed: _isLoading ? null : _signInWithGoogle,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "dont_have_account".tr(),
                            style: const TextStyle(
                              color: AppColors.textGrey,
                              fontSize: 14,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const RegisterScreen(),
                              ),
                            ),
                            child: Text(
                              'register_now'.tr(),
                              style: const TextStyle(
                                color: AppColors.primaryTeal,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          onPressed: _showHistory,
                          child: Text(
                            'signin_history_button'.tr(),
                            style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
                          ),
                        ),
                      ),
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
}
