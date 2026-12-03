import 'package:flutter/material.dart';

import 'core.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginState();
}

class _LoginState extends State<LoginScreen> {
  final _f = GlobalKey<FormState>();
  final _em = TextEditingController(), _pw = TextEditingController();
  bool _busy = false;
  String? _err;

  Future<void> _entrar() async {
    if (!_f.currentState!.validate()) return;
    setState(() { _busy = true; _err = null; });
    try {
      await Api.login(_em.text, _pw.text);
    } catch (e) {
      if (mounted) setState(() => _err = errMsg(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _esqueci() async {
    if (!emailInstitucional(_em.text)) return snack(context, 'Informe seu e-mail institucional para receber o link.');
    await run(context, () async {
      await Api.auth.sendPasswordResetEmail(email: _em.text.trim());
      if (mounted) snack(context, 'Enviamos o link de redefinição para o seu e-mail.');
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Form(
                  key: _f,
                  child: Column(children: [
                    const Icon(Icons.directions_car_filled, size: 64, color: Color(0xFFEF4444)),
                    const SizedBox(height: 8),
                    const Text('UniGo', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 28),
                    Field(_em, 'E-mail institucional', type: TextInputType.emailAddress,
                        validator: (v) => emailInstitucional(v ?? '') ? null : msgEmailInstitucional),
                    Field(_pw, 'Senha', obscure: true, validator: (v) => (v ?? '').isEmpty ? 'Informe a senha.' : null),
                    if (_err != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_err!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
                    TextButton(onPressed: _esqueci, child: const Text('Esqueceu a senha?')),
                    const SizedBox(height: 12),
                    Wide(FilledButton(
                      style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      onPressed: _busy ? null : _entrar,
                      child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('ENTRAR'),
                    )),
                    TextButton(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
                      child: const Text('Criar conta'),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterState();
}

class _RegisterState extends State<RegisterScreen> {
  final _f = GlobalKey<FormState>();
  final _nome = TextEditingController(), _em = TextEditingController(), _pw = TextEditingController();
  String _perfil = 'ambos';
  bool _busy = false;
  String? _err;

  Future<void> _criar() async {
    if (!_f.currentState!.validate()) return;
    final m = ScaffoldMessenger.of(context), nav = Navigator.of(context);
    setState(() { _busy = true; _err = null; });
    try {
      await Api.register(_nome.text, _em.text, _pw.text, _perfil);
      nav.pop();
      m.showSnackBar(const SnackBar(content: Text('Conta criada. Confirme seu e-mail institucional pelo link que enviamos e depois entre.')));
    } catch (e) {
      if (mounted) setState(() { _err = errMsg(e); _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Criar conta'), centerTitle: true),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _f,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Field(_nome, 'Nome', validator: (v) => (v ?? '').trim().isEmpty ? 'Informe seu nome.' : null),
              Field(_em, 'E-mail institucional', type: TextInputType.emailAddress,
                  validator: (v) => emailInstitucional(v ?? '') ? null : msgEmailInstitucional),
              Field(_pw, 'Senha', obscure: true, validator: (v) => (v ?? '').length < 6 ? 'A senha precisa ter pelo menos 6 caracteres.' : null),
              const Text('Como você vai usar o UniGo?', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'motorista', label: Text('Motorista')),
                  ButtonSegment(value: 'passageiro', label: Text('Passageiro')),
                  ButtonSegment(value: 'ambos', label: Text('Ambos')),
                ],
                selected: {_perfil},
                onSelectionChanged: (s) => setState(() => _perfil = s.first),
              ),
              if (_err != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_err!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
              const SizedBox(height: 24),
              Wide(FilledButton(onPressed: _busy ? null : _criar, child: const Text('Criar conta'))),
            ]),
          ),
        ),
      );
}
