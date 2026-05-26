import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/telemetry_service.dart';
import '../theme/app_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final professionController = TextEditingController();
  bool isCreateMode = true;
  bool isLoading = false;

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    professionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();
    final name = nameController.text.trim();
    final profession = professionController.text.trim();

    if (email.isEmpty || password.length < 6) {
      _showMessage('Enter an email and a password with 6+ characters');
      return;
    }
    if (isCreateMode && (name.isEmpty || profession.isEmpty)) {
      _showMessage('Add your name and profession');
      return;
    }

    setState(() => isLoading = true);
    try {
      final auth = FirebaseAuth.instance;
      if (isCreateMode) {
        final credential = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        await credential.user?.updateDisplayName(name);
        await TelemetryService.instance.upsertProfile(
          profession: profession,
          displayName: name,
        );
      } else {
        await auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        await TelemetryService.instance.upsertProfile(
          profession: profession.isEmpty ? 'Professional' : profession,
        );
      }
    } on FirebaseAuthException catch (e) {
      _showMessage(e.message ?? 'Authentication failed');
    } catch (e) {
      _showMessage('Login failed: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = emailController.text.trim();
    if (email.isEmpty) {
      _showMessage('Enter your email first');
      return;
    }

    setState(() => isLoading = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      _showMessage('Password reset email sent');
    } on FirebaseAuthException catch (e) {
      _showMessage(e.message ?? 'Could not send reset email');
    } catch (e) {
      _showMessage('Could not send reset email: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 28),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppTheme.inkColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.bookmarks_outlined,
                  color: AppTheme.secondaryColor,
                ),
              ),
              const SizedBox(height: 22),
              Text('LinkNest', style: Theme.of(context).textTheme.displayLarge),
              const SizedBox(height: 8),
              Text(
                'Save first, understand later. Links stay local; usage analytics help improve the product.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 28),
              if (isCreateMode)
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  textInputAction: TextInputAction.next,
                ),
              if (isCreateMode) const SizedBox(height: 14),
              TextField(
                controller: emailController,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: passwordController,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
                obscureText: true,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: professionController,
                decoration: const InputDecoration(
                  labelText: 'Profession',
                  hintText: 'Product manager, engineer, analyst',
                  prefixIcon: Icon(Icons.work_outline),
                ),
                textInputAction: TextInputAction.done,
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isLoading ? null : _submit,
                  icon: isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : Icon(isCreateMode
                          ? Icons.person_add_alt
                          : Icons.login_outlined),
                  label: Text(isCreateMode ? 'Create Account' : 'Sign In'),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: isLoading
                      ? null
                      : () => setState(() => isCreateMode = !isCreateMode),
                  child: Text(isCreateMode
                      ? 'I already have an account'
                      : 'Create a new account'),
                ),
              ),
              if (!isCreateMode)
                Center(
                  child: TextButton.icon(
                    onPressed: isLoading ? null : _resetPassword,
                    icon: const Icon(Icons.mark_email_unread_outlined),
                    label: const Text('Forgot password?'),
                  ),
                ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceTint,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.privacy_tip_outlined,
                        color: AppTheme.primaryColor),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Cloud tracking stores login, sessions, and event counts only. Saved links and extracted content remain on this phone.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
