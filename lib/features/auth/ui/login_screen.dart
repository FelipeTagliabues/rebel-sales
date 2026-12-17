import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/buttons.dart';
import '../../../core/ui/responsive.dart';
import '../data/session_controller.dart';
import '../domain/auth_gateway.dart';

/// E-mail e senha. Também serve para entrar de novo quando o servidor
/// invalidou a sessão (o vendedor continua dentro; ver [SignedIn.needsReauth]).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _email;
  final _password = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final session = ref.read(sessionProvider).value;
    _email = TextEditingController(
      text: switch (session) {
        SignedOut(:final lastEmail) => lastEmail,
        SignedIn(:final email) => email,
        _ => null,
      },
    );
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .signIn(email: _email.text, password: _password.text);
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reauth = ref.watch(sessionProvider).value is SignedIn;
    final error = _error;

    return Scaffold(
      appBar: reauth ? AppBar(title: const Text('Entrar de novo')) : null,
      body: SafeArea(
        child: ContentWidth(
          child: Form(
            key: _form,
            child: AutofillGroup(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  if (!reauth) ...[
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      'Rebel Sales',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  Text(
                    reauth
                        ? 'A sessão no servidor expirou. Os pedidos continuam '
                              'salvos no aparelho; entre de novo para enviá-los.'
                        : 'Entre com o e-mail e a senha que você recebeu.',
                    textAlign: reauth ? TextAlign.start : TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  TextFormField(
                    controller: _email,
                    decoration: const InputDecoration(labelText: 'E-mail'),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    enableSuggestions: false,
                    autofillHints: const [AutofillHints.email],
                    validator: (value) =>
                        (value ?? '').contains('@') ? null : 'Digite o e-mail',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _password,
                    decoration: InputDecoration(
                      labelText: 'Senha',
                      suffixIcon: IconButton(
                        tooltip: _showPassword
                            ? 'Esconder senha'
                            : 'Mostrar senha',
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                      ),
                    ),
                    obscureText: !_showPassword,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    onFieldSubmitted: (_) => _submit(),
                    validator: (value) =>
                        (value ?? '').isEmpty ? 'Digite a senha' : null,
                  ),
                  if (error != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        error,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(
                    label: 'Entrar',
                    icon: Icons.login,
                    busy: _busy,
                    onPressed: _submit,
                  ),
                  if (!reauth) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'É preciso internet só para entrar. Depois, o app '
                      'funciona sem conexão.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
