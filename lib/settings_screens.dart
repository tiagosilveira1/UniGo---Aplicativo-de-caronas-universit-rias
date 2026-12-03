import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'core.dart';
import 'social_screens.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    Widget tile(String t, VoidCallback f, {Color? cor}) => Card(
          child: ListTile(title: Text(t, style: TextStyle(fontWeight: FontWeight.w600, color: cor)), trailing: const Icon(Icons.chevron_right), onTap: f),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Suas informações'), centerTitle: true),
      body: StreamBuilder(
        stream: Api.user(Api.uid).snapshots(),
        builder: (c, s) {
          final admin = s.data?.data()?['admin'] == true;
          return ListView(padding: const EdgeInsets.all(16), children: [
            tile('Conta', () => open(const AccountScreen())),
            tile('Alterar senha', () => open(const ChangePasswordScreen())),
            tile('Sobre você', () => open(const AboutScreen())),
            tile('Usuários bloqueados', () => open(const BlockedUsersScreen())),
            if (admin) tile('Painel administrativo (denúncias)', () => open(const AdminReportsScreen())),
            tile('Sair da conta', () => Api.auth.signOut(), cor: Theme.of(context).colorScheme.error),
          ]);
        },
      ),
    );
  }
}

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Conta'), centerTitle: true),
        body: StreamBuilder(
          stream: Api.user(Api.uid).snapshots(),
          builder: (c, s) {
            final d = s.data?.data() ?? {};
            final perfil = (d['perfil'] ?? 'ambos') as String;
            return ListView(padding: const EdgeInsets.all(24), children: [
              InfoRow('E-mail institucional', Api.auth.currentUser?.email ?? ''),
              const InfoRow('Vínculo', 'E-mail verificado'),
              InfoRow('Sua avaliação', ((d['notaMedia'] ?? 0) as num).toStringAsFixed(1)),
              const SizedBox(height: 16),
              const Text('Perfil de uso', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'motorista', label: Text('Motorista')),
                  ButtonSegment(value: 'passageiro', label: Text('Passageiro')),
                  ButtonSegment(value: 'ambos', label: Text('Ambos')),
                ],
                selected: {perfil},
                onSelectionChanged: (v) => run(context, () => Api.user(Api.uid).update({'perfil': v.first})),
              ),
            ]);
          },
        ),
      );
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  State<ChangePasswordScreen> createState() => _PwState();
}

class _PwState extends State<ChangePasswordScreen> {
  final _a = TextEditingController(), _n = TextEditingController(), _c = TextEditingController();
  String? _err;
  bool _busy = false;

  Future<void> _salvar() async {
    if (_n.text.length < 6) return setState(() => _err = 'A senha precisa ter pelo menos 6 caracteres.');
    if (_n.text != _c.text) return setState(() => _err = 'As senhas não conferem.');
    final nav = Navigator.of(context), m = ScaffoldMessenger.of(context);
    setState(() { _busy = true; _err = null; });
    try {
      await Api.changePassword(_a.text, _n.text);
      nav.pop();
      m.showSnackBar(const SnackBar(content: Text('Senha alterada.')));
    } catch (e) {
      if (mounted) setState(() { _err = errMsg(e); _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Alterar senha'), centerTitle: true),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Field(_a, 'Senha atual', obscure: true),
            Field(_n, 'Nova senha', obscure: true),
            Field(_c, 'Confirmar nova senha', obscure: true),
            if (_err != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_err!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            Wide(FilledButton(onPressed: _busy ? null : _salvar, child: const Text('Salvar senha'))),
          ]),
        ),
      );
}

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});
  @override
  State<AboutScreen> createState() => _AboutState();
}

class _AboutState extends State<AboutScreen> {
  final _nome = TextEditingController(), _hob = TextEditingController(), _pers = TextEditingController(), _sem = TextEditingController();
  String _gen = generos.last;
  String? _foto;
  bool _loaded = false, _busy = false;

  @override
  void initState() {
    super.initState();
    Api.user(Api.uid).get().then((s) {
      final d = s.data() ?? {};
      if (!mounted) return;
      setState(() {
        _nome.text = d['nome'] ?? '';
        _hob.text = d['hobbies'] ?? '';
        _pers.text = d['personalidade'] ?? '';
        _sem.text = d['semestre'] ?? '';
        _gen = generos.contains(d['genero']) ? d['genero'] : generos.last;
        _foto = d['foto'] as String?;
        _loaded = true;
      });
    });
  }

  Future<void> _trocarFoto() => run(context, () async {
        final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 320, maxHeight: 320, imageQuality: 70);
        if (x == null) return;
        final b64 = base64Encode(await x.readAsBytes());
        await Api.setPhoto(b64);
        if (mounted) setState(() => _foto = b64);
      });

  Future<void> _removerFoto() => run(context, () async {
        await Api.setPhoto(null);
        if (mounted) setState(() => _foto = null);
      });

  Future<void> _salvar() async {
    if (_nome.text.trim().isEmpty) return snack(context, 'Informe seu nome.');
    setState(() => _busy = true);
    await run(context, () async {
      await Api.saveProfile({'nome': _nome.text.trim(), 'hobbies': _hob.text.trim(), 'personalidade': _pers.text.trim(), 'semestre': _sem.text.trim(), 'genero': _gen});
      if (mounted) snack(context, 'Perfil salvo.');
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Sobre você'), centerTitle: true),
        body: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(children: [
                  Avatar(_nome.text, r: 48, foto: _foto),
                  Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
                    TextButton.icon(icon: const Icon(Icons.photo_camera_outlined), label: Text(_foto == null ? 'Adicionar foto' : 'Alterar foto'), onPressed: _trocarFoto),
                    if (_foto != null) TextButton(onPressed: _removerFoto, child: const Text('Remover foto')),
                  ]),
                  const SizedBox(height: 8),
                  Field(_nome, 'Nome'),
                  Field(_hob, 'Interesses ou hobbies'),
                  Field(_pers, 'Características / personalidade'),
                  Field(_sem, 'Semestre'),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DropdownButtonFormField<String>(
                      initialValue: _gen,
                      decoration: const InputDecoration(labelText: 'Gênero'),
                      items: [for (final g in generos) DropdownMenuItem(value: g, child: Text(g))],
                      onChanged: (v) => setState(() => _gen = v!),
                    ),
                  ),
                  Wide(FilledButton(onPressed: _busy ? null : _salvar, child: const Text('Salvar'))),
                ]),
              ),
      );
}
