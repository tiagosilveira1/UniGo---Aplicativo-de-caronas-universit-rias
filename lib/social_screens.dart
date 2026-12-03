import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'core.dart';

const motivosDenuncia = [
  'Comportamento inadequado',
  'Assédio',
  'Direção perigosa',
  'Perfil falso',
  'Não compareceu / cancelou em cima da hora',
  'Outro',
];

String _quando(Timestamp? t) {
  if (t == null) return 'agora';
  final d = t.toDate();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
}

// ---------- Denunciar (RF19) ----------
Future<void> denunciar(BuildContext c, String contraId, String nome, {String? reqId}) async {
  var motivo = motivosDenuncia.first;
  final desc = TextEditingController();
  final ok = await showDialog<bool>(
    context: c,
    builder: (_) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text('Denunciar $nome'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              initialValue: motivo,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Motivo'),
              items: [for (final m in motivosDenuncia) DropdownMenuItem(value: m, child: Text(m))],
              onChanged: (v) => set(() => motivo = v!),
            ),
            const SizedBox(height: 12),
            TextField(controller: desc, maxLines: 3, decoration: const InputDecoration(labelText: 'Detalhes (opcional)')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(style: smallBtn, onPressed: () => Navigator.pop(ctx, true), child: const Text('Enviar denúncia')),
        ],
      ),
    ),
  );
  if (ok != true || !c.mounted) return;
  await run(c, () async {
    await Api.report(contraId: contraId, contraNome: nome, motivo: motivo, descricao: desc.text, reqId: reqId);
    if (c.mounted) snack(c, 'Denúncia enviada para análise. Obrigado.');
  });
}

// ---------- Bloquear (RF20) ----------
Future<bool> bloquear(BuildContext c, String id, String nome) async {
  final ok = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text('Bloquear $nome?'),
      content: const Text('Vocês não poderão mais trocar mensagens nem pedir carona um ao outro. '
          'Solicitações em andamento entre vocês serão canceladas. Você pode desbloquear depois em Ajustes.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(style: smallBtn, onPressed: () => Navigator.pop(ctx, true), child: const Text('Bloquear')),
      ],
    ),
  );
  if (ok != true || !c.mounted) return false;
  var feito = false;
  await run(c, () async {
    await Api.block(id, nome);
    feito = true;
    if (c.mounted) snack(c, '$nome foi bloqueado.');
  });
  return feito;
}

/// Menu com "Denunciar" e "Bloquear" para usar em barras de título e cartões.
class UserActions extends StatelessWidget {
  const UserActions({super.key, required this.userId, required this.nome, this.reqId, this.onBlocked});
  final String userId, nome;
  final String? reqId;
  final VoidCallback? onBlocked;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: 'Mais opções',
        onSelected: (v) async {
          if (v == 'report') {
            await denunciar(context, userId, nome, reqId: reqId);
          } else if (await bloquear(context, userId, nome)) {
            onBlocked?.call();
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'report', child: Text('Denunciar')),
          PopupMenuItem(value: 'block', child: Text('Bloquear')),
        ],
      );
}

// ---------- Chat em tempo real (RF18) ----------
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.reqId, required this.outroId, required this.outroNome});
  final String reqId, outroId, outroNome;
  @override
  State<ChatScreen> createState() => _ChatState();
}

class _ChatState extends State<ChatScreen> {
  final _t = TextEditingController();

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final txt = _t.text.trim();
    if (txt.isEmpty) return;
    _t.clear();
    await run(context, () => Api.sendMessage(widget.reqId, widget.outroId, txt));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.outroNome),
        centerTitle: true,
        actions: [
          UserActions(
            userId: widget.outroId,
            nome: widget.outroNome,
            reqId: widget.reqId,
            onBlocked: () => Navigator.pop(context),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: StreamBuilder<Snap>(
            stream: Api.messages(widget.reqId),
            builder: (c, s) {
              if (s.hasError) return const Center(child: Text('Não foi possível carregar a conversa.'));
              if (!s.hasData) return const Center(child: CircularProgressIndicator());
              final docs = s.data!.docs;
              if (docs.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('Nenhuma mensagem ainda. Combine o ponto de encontro e o horário.', textAlign: TextAlign.center),
                  ),
                );
              }
              return ListView.builder(
                reverse: true,
                padding: const EdgeInsets.all(12),
                itemCount: docs.length,
                itemBuilder: (c, i) {
                  final m = docs[docs.length - 1 - i].data();
                  final minha = m['deId'] == Api.uid;
                  return Align(
                    alignment: minha ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(c).size.width * .75),
                      decoration: BoxDecoration(
                        color: minha ? scheme.primaryContainer : scheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text('${m['texto'] ?? ''}'),
                    ),
                  );
                },
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _t,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 1000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Mensagem', counterText: ''),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(tooltip: 'Enviar', onPressed: _enviar, icon: const Icon(Icons.send)),
            ]),
          ),
        ),
      ]),
    );
  }
}

// ---------- Notificações (RF17) ----------
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  int _ms(Map<String, dynamic> m) =>
      (m['criadoEm'] as Timestamp?)?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch;

  @override
  Widget build(BuildContext context) => StreamBuilder<Snap>(
        stream: Api.myNotifications(),
        builder: (c, s) {
          final docs = [...?s.data?.docs]..sort((a, b) => _ms(b.data()).compareTo(_ms(a.data())));
          final naoLidas = [for (final d in docs) if (d.data()['lida'] != true) d.id];
          Widget body;
          if (s.hasError) {
            body = const Center(child: Text('Não foi possível carregar os avisos.'));
          } else if (!s.hasData) {
            body = const Center(child: CircularProgressIndicator());
          } else if (docs.isEmpty) {
            body = const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('Nenhum aviso por enquanto. Novidades sobre suas caronas aparecem aqui.', textAlign: TextAlign.center),
              ),
            );
          } else {
            body = ListView.separated(
              itemCount: docs.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (c, i) {
                final m = docs[i].data(), nova = m['lida'] != true;
                return ListTile(
                  leading: Icon(nova ? Icons.notifications_active : Icons.notifications_none, color: nova ? kPrimary : null),
                  title: Text('${m['titulo'] ?? ''}', style: TextStyle(fontWeight: nova ? FontWeight.w800 : FontWeight.w500)),
                  subtitle: Text('${m['corpo'] ?? ''}\n${_quando(m['criadoEm'] as Timestamp?)}'),
                  isThreeLine: true,
                  onTap: nova ? () => run(c, () => Api.markRead(docs[i].id)) : null,
                );
              },
            );
          }
          return Scaffold(
            appBar: AppBar(
              title: const Text('Avisos'),
              centerTitle: true,
              actions: [
                if (naoLidas.isNotEmpty)
                  TextButton(onPressed: () => run(c, () => Api.markAllRead(naoLidas)), child: const Text('Marcar todas')),
              ],
            ),
            body: body,
          );
        },
      );
}

// ---------- Usuários bloqueados (RF20) ----------
class BlockedUsersScreen extends StatelessWidget {
  const BlockedUsersScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Usuários bloqueados'), centerTitle: true),
        body: StreamBuilder<Snap>(
          stream: Api.myBlocks(),
          builder: (c, s) {
            if (s.hasError) return const Center(child: Text('Não foi possível carregar a lista.'));
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            final docs = s.data!.docs;
            if (docs.isEmpty) {
              return const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('Você não bloqueou ninguém.')));
            }
            return ListView(children: [
              for (final d in docs)
                ListTile(
                  leading: Avatar('${d.data()['blockedNome'] ?? ''}', r: 20),
                  title: Text('${d.data()['blockedNome'] ?? 'Usuário'}'),
                  trailing: TextButton(
                    onPressed: () => run(c, () => Api.unblock(d.data()['blockedId'] as String)),
                    child: const Text('Desbloquear'),
                  ),
                ),
            ]);
          },
        ),
      );
}

// ---------- Perfil de outro usuário (RF08) ----------
class UserProfileScreen extends StatelessWidget {
  const UserProfileScreen({super.key, required this.userId, required this.nome});
  final String userId, nome;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Perfil'),
          centerTitle: true,
          actions: [if (userId != Api.uid) UserActions(userId: userId, nome: nome)],
        ),
        body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          future: Api.user(userId).get(),
          builder: (c, s) {
            if (s.hasError) return const Center(child: Text('Não foi possível carregar o perfil.'));
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            final d = s.data!.data() ?? {};
            final n = '${d['nome'] ?? nome}';
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                Avatar(n, r: 52, foto: d['foto'] as String?),
                const SizedBox(height: 14),
                Text(n, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                Nota(((d['notaMedia'] ?? 0) as num).toDouble(), total: ((d['totalAvaliacoes'] ?? 0) as num).toInt()),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    InfoRow('Semestre', '${d['semestre'] ?? ''}'),
                    InfoRow('Gênero', '${d['genero'] ?? ''}'),
                    InfoRow('Hobbies', '${d['hobbies'] ?? ''}'),
                    InfoRow('Personalidade', '${d['personalidade'] ?? ''}'),
                    InfoRow('Perfil de uso', '${d['perfil'] ?? ''}'),
                  ]),
                ),
              ]),
            );
          },
        ),
      );
}

// ---------- Análise administrativa das denúncias (RF19) ----------
class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});
  @override
  State<AdminReportsScreen> createState() => _AdminReportsState();
}

class _AdminReportsState extends State<AdminReportsScreen> {
  String _f = 'aberta';

  int _ms(Map<String, dynamic> m) =>
      (m['criadoEm'] as Timestamp?)?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Denúncias'), centerTitle: true),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'aberta', label: Text('Abertas')),
                ButtonSegment(value: 'em_analise', label: Text('Em análise')),
                ButtonSegment(value: 'resolvida', label: Text('Resolvidas')),
              ],
              selected: {_f},
              onSelectionChanged: (v) => setState(() => _f = v.first),
            ),
          ),
          Expanded(
            child: StreamBuilder<Snap>(
              stream: Api.allReports(),
              builder: (c, s) {
                if (s.hasError) return const Center(child: Text('Não foi possível carregar as denúncias.'));
                if (!s.hasData) return const Center(child: CircularProgressIndicator());
                final docs = s.data!.docs.where((d) => d.data()['status'] == _f).toList()
                  ..sort((a, b) => _ms(b.data()).compareTo(_ms(a.data())));
                if (docs.isEmpty) return const Center(child: Text('Nenhuma denúncia nesta fila.'));
                return ListView(padding: const EdgeInsets.all(12), children: [
                  for (final d in docs) _card(c, d.id, d.data()),
                ]);
              },
            ),
          ),
        ]),
      );

  Widget _card(BuildContext c, String id, Map<String, dynamic> m) {
    final st = m['status'] as String? ?? 'aberta';
    final contraId = '${m['contraId']}', deId = '${m['deId']}';
    final contra = '${m['contraNome'] ?? ''}'.isEmpty ? contraId : '${m['contraNome']}';
    final de = '${m['deNome'] ?? ''}'.isEmpty ? deId : '${m['deNome']}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Contra: $contra', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('Motivo: ${m['motivo'] ?? ''}'),
          if ('${m['descricao'] ?? ''}'.isNotEmpty) Text('Detalhes: ${m['descricao']}'),
          Text('Denunciante: $de · ${_quando(m['criadoEm'] as Timestamp?)}', style: const TextStyle(fontSize: 12)),
          Wrap(spacing: 8, children: [
            TextButton(
              onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => UserProfileScreen(userId: contraId, nome: contra))),
              child: const Text('Ver perfil'),
            ),
            if (st == 'aberta') TextButton(onPressed: () => run(c, () => Api.setReportStatus(id, deId, 'em_analise')), child: const Text('Em análise')),
            if (st != 'resolvida') FilledButton(style: smallBtn, onPressed: () => run(c, () => Api.setReportStatus(id, deId, 'resolvida')), child: const Text('Resolver')),
            if (st == 'resolvida') TextButton(onPressed: () => run(c, () => Api.setReportStatus(id, deId, 'aberta')), child: const Text('Reabrir')),
          ]),
        ]),
      ),
    );
  }
}
