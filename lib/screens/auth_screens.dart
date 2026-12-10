import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/session.dart';
import '../ui/common.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: _Brand()));
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // El logo tiene partes transparentes pensadas para fondo claro: en modo oscuro va sobre una tarjeta blanca.
        Container(
          padding: dark ? const EdgeInsets.all(14) : EdgeInsets.zero,
          decoration: dark ? BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)) : null,
          child: Image.asset('assets/images/logo.webp', height: 130, semanticLabel: 'Dexi'),
        ),
        const SizedBox(height: 8),
        Text('Gestión para clínicas dentales', style: TextStyle(color: scheme.onSurfaceVariant)),
      ],
    );
  }
}

class OfflineScreen extends StatelessWidget {
  const OfflineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    return Scaffold(
      body: Center(
        child: EmptyState(
          icon: Icons.wifi_off,
          message: session.notice ?? 'Sin conexión con el servidor.',
          action: Column(
            children: [
              FilledButton.icon(onPressed: session.restore, icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
              TextButton(onPressed: session.logout, child: const Text('Cerrar sesión')),
            ],
          ),
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  ApiException? _error;

  // Bloqueo por intentos fallidos: el servidor dice cuántos segundos faltan.
  int _secondsLeft = 0;
  String? _lockReason;
  String _lockedEmail = '';
  Timer? _ticker;

  @override
  void dispose() {
    _ticker?.cancel();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// El botón se desactiva mientras dura el bloqueo. Si se bloqueó la cuenta (no
  /// la conexión), escribir otro correo lo vuelve a habilitar: el servidor igual decide.
  bool get _blocked => _secondsLeft > 0 && (_lockReason == 'ip' || _email.text.trim().toLowerCase() == _lockedEmail);

  void _startLock(ApiException e) {
    _ticker?.cancel();
    _secondsLeft = e.retryAfter ?? 60;
    _lockReason = e.reason;
    _lockedEmail = _email.text.trim().toLowerCase();
    // Si la app estuvo en segundo plano y el contador quedó atrasado, el
    // servidor igual decide: respondería otra vez 429 con lo que falta.
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() {
        _secondsLeft--;
        if (_secondsLeft <= 0) {
          timer.cancel();
          _error = null;
        }
      });
    });
  }

  String _clock(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

  Future<void> _submit() async {
    if (_blocked || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<Session>().login(_email.text.trim(), _password.text, _deviceName());
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          if (e.isLoginLocked) _startLock(e);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _deviceName() => switch (defaultTargetPlatform) {
    TargetPlatform.android => 'Android',
    TargetPlatform.iOS => 'iPhone',
    _ => kIsWeb ? 'Navegador' : 'Escritorio',
  };

  @override
  Widget build(BuildContext context) {
    final notice = context.watch<Session>().notice;
    final general = _error != null && _error!.fieldErrors.isEmpty ? _error!.message : notice;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Brand(),
                      const SizedBox(height: 32),
                      if (general != null) ...[
                        Card(
                          color: Theme.of(context).colorScheme.errorContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(general, style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer)),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        onChanged: (_) {
                          if (_secondsLeft > 0) setState(() {});
                        },
                        decoration: InputDecoration(
                          labelText: 'Correo',
                          prefixIcon: const Icon(Icons.mail_outline),
                          errorText: _error?.field('email'),
                        ),
                        validator: (v) => (v == null || !v.contains('@')) ? 'Escribe tu correo.' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _password,
                        obscureText: _obscure,
                        autofillHints: const [AutofillHints.password],
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Contraseña',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: _obscure ? 'Mostrar' : 'Ocultar',
                            icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                        validator: (v) => (v == null || v.isEmpty) ? 'Escribe tu contraseña.' : null,
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _busy || _blocked ? null : _submit,
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        child: _busy
                            ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                            : _blocked
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.lock_clock_outlined, size: 20),
                                      const SizedBox(width: 8),
                                      Text('Podrás intentar en ${_clock(_secondsLeft)}'),
                                    ],
                                  )
                                : const Text('Ingresar'),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '¿Olvidaste tu contraseña? Pídele al administrador de tu clínica que la restablezca.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CompanyPickerScreen extends StatefulWidget {
  const CompanyPickerScreen({super.key});

  @override
  State<CompanyPickerScreen> createState() => _CompanyPickerScreenState();
}

class _CompanyPickerScreenState extends State<CompanyPickerScreen> {
  int? _busy;

  Future<void> _choose(int id) async {
    setState(() => _busy = id);
    try {
      await context.read<Session>().chooseCompany(id);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final companies = session.profile?.companies ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Elige tu clínica'),
        actions: [TextButton(onPressed: session.logout, child: const Text('Salir'))],
      ),
      body: companies.isEmpty
          ? const EmptyState(icon: Icons.domain_disabled, message: 'Tu usuario no está activo en ninguna clínica. Habla con el administrador.')
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Text(
                    'Trabajas en varias clínicas. ¿Con cuál entras ahora? Podrás cambiarla desde el menú.',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ),
                for (final c in companies)
                  ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.local_hospital_outlined)),
                    title: Text(c.name),
                    trailing: _busy == c.id
                        ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.chevron_right),
                    onTap: _busy == null ? () => _choose(c.id) : null,
                  ),
              ],
            ),
    );
  }
}
