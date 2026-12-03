import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'utils.dart';

export 'utils.dart';

const kPrimary = Color(0xFF9A3FF5);
const regioes = ['Zona Leste', 'Zona Norte', 'Zona Sul', 'Zona Oeste', 'Centro'];
/// Destino das caronas criadas antes de existir a escolha de campus.
const destinoPadrao = 'Mackenzie';
const generos = ['Feminino', 'Masculino', 'Outro', 'Prefiro não informar'];

ThemeData buildTheme(Brightness b) {
  final scheme = ColorScheme.fromSeed(seedColor: kPrimary, brightness: b);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: b == Brightness.light ? const Color(0xFFFAF5FF) : null,
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      filled: true,
      fillColor: scheme.surface,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
  );
}

final ButtonStyle smallBtn = FilledButton.styleFrom(minimumSize: const Size(0, 40));
String brl(num v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';
void snack(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

String errMsg(Object e) {
  if (e is String) return e;
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'E-mail ou senha incorretos.';
      case 'email-already-in-use':
        return 'Este e-mail já está cadastrado.';
      case 'weak-password':
        return 'A senha precisa ter pelo menos 6 caracteres.';
      case 'too-many-requests':
        return 'Muitas tentativas. Tente novamente em instantes.';
      case 'network-request-failed':
        return 'Sem conexão. Verifique sua internet.';
    }
  }
  if (e is FirebaseException && e.code == 'permission-denied') return 'Ação não permitida.';
  return 'Algo deu errado. Tente novamente.';
}

Future<void> run(BuildContext c, Future<void> Function() f) async {
  try {
    await f();
  } catch (e) {
    if (c.mounted) snack(c, errMsg(e));
  }
}

class Ride {
  Ride(this.id, Map<String, dynamic> m)
      : motoristaId = m['motoristaId'] ?? '',
        motoristaNome = m['motoristaNome'] ?? '',
        origem = m['origem'] ?? '',
        destino = m['destino'] ?? destinoPadrao,
        data = m['data'] ?? '',
        saida = m['saida'] ?? '',
        genero = m['genero'] ?? '',
        veiculo = m['veiculo'] ?? '',
        hobbies = m['hobbies'] ?? '',
        personalidade = m['personalidade'] ?? '',
        valor = m['valor'] ?? 0,
        vagas = m['vagasDisponiveis'] ?? 0,
        nota = ((m['notaMotorista'] ?? 0) as num).toDouble(),
        totalAv = m['totalAv'] ?? 0,
        origemLatLng = m['origemLat'] == null ? null : LatLng((m['origemLat'] as num).toDouble(), (m['origemLng'] as num).toDouble());
  final LatLng? origemLatLng;
  final String id, motoristaId, motoristaNome, origem, destino, data, saida, genero, veiculo, hobbies, personalidade;
  DateTime? get inicio => inicioCarona(data, saida);
  final num valor;
  final int vagas, totalAv;
  final double nota;
}

typedef Snap = QuerySnapshot<Map<String, dynamic>>;

class Api {
  static final db = FirebaseFirestore.instance;
  static final auth = FirebaseAuth.instance;
  static String get uid => auth.currentUser!.uid;
  static DocumentReference<Map<String, dynamic>> user(String id) => db.collection('users').doc(id);

  // ---------- Autenticação (RF01-RF05) ----------
  static Future<void> register(String nome, String email, String senha, String perfil) async {
    final c = await auth.createUserWithEmailAndPassword(email: email.trim(), password: senha);
    await user(c.user!.uid).set({
      'nome': nome.trim(), 'email': email.trim(), 'perfil': perfil,
      'hobbies': '', 'personalidade': '', 'semestre': '',
      'notaMedia': 0, 'totalAvaliacoes': 0, 'somaNotas': 0, 'criadoEm': FieldValue.serverTimestamp(),
    });
    await c.user!.sendEmailVerification();
    await auth.signOut();
  }

  static Future<void> login(String email, String senha) async {
    final c = await auth.signInWithEmailAndPassword(email: email.trim(), password: senha);
    if (!(c.user?.emailVerified ?? false)) {
      await auth.signOut();
      throw 'Confirme seu e-mail institucional pelo link que enviamos no cadastro.';
    }
  }

  static Future<void> changePassword(String atual, String nova) async {
    final u = auth.currentUser!;
    await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: u.email!, password: atual));
    await u.updatePassword(nova);
  }

  // ---------- Perfil (RF05) ----------
  static Future<void> saveProfile(Map<String, dynamic> d) async {
    await user(uid).update(d);
    final rs = await db.collection('rides').where('motoristaId', isEqualTo: uid).where('status', isEqualTo: 'aberta').get();
    final b = db.batch();
    for (final r in rs.docs) {
      b.update(r.reference, {
        if (d.containsKey('nome')) 'motoristaNome': d['nome'],
        if (d.containsKey('hobbies')) 'hobbies': d['hobbies'],
        if (d.containsKey('personalidade')) 'personalidade': d['personalidade'],
        if (d.containsKey('genero')) 'genero': d['genero'],
      });
    }
    await b.commit();
  }

  // ---------- Caronas (RF09, RF10) ----------
  static Stream<List<Ride>> openRides() => db
      .collection('rides')
      .where('status', isEqualTo: 'aberta')
      .snapshots()
      .map((s) => s.docs.map((d) => Ride(d.id, d.data())).toList());

  static Stream<Snap> myRides() => db.collection('rides').where('motoristaId', isEqualTo: uid).snapshots();

  static Future<void> offerRide({required String origem, required String destino, required DateTime data, required String saida, required num valor, required int vagas, required String veiculo, LatLng? origemPonto}) async {
    final u = (await user(uid).get()).data() ?? {};
    if (u['perfil'] == 'passageiro') throw 'Seu perfil de uso é só Passageiro. Altere em Ajustes > Conta para ofertar caronas.';
    await db.collection('rides').add({
      'motoristaId': uid, 'motoristaNome': u['nome'] ?? '', 'origem': origem, 'destino': destino,
      'data': ymd(data), 'saida': saida, 'genero': u['genero'] ?? '', 'valor': valor, 'vagas': vagas, 'vagasDisponiveis': vagas, 'veiculo': veiculo,
      'hobbies': u['hobbies'] ?? '', 'personalidade': u['personalidade'] ?? '',
      'notaMotorista': u['notaMedia'] ?? 0, 'totalAv': u['totalAvaliacoes'] ?? 0,
      if (origemPonto != null) 'origemLat': origemPonto.latitude,
      if (origemPonto != null) 'origemLng': origemPonto.longitude,
      'status': 'aberta', 'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> closeRide(String id) => db.collection('rides').doc(id).update({'status': 'encerrada'});

  // ---------- Solicitações (RF06, RF07, RF12) ----------
  static Stream<Snap> myRequests() => db.collection('requests').where('passageiroId', isEqualTo: uid).snapshots();
  static Stream<Snap> requestsToMe() => db.collection('requests').where('motoristaId', isEqualTo: uid).snapshots();
  static Future<Snap> acceptedFor(String rideId) =>
      db.collection('requests').where('motoristaId', isEqualTo: uid).where('rideId', isEqualTo: rideId).where('status', isEqualTo: 'aceita').get();

  static Future<void> requestRide(Ride r, {LatLng? ponto}) async {
    if (r.motoristaId == uid) throw 'Você não pode pedir carona na sua própria oferta.';
    final dup = await db.collection('requests').where('passageiroId', isEqualTo: uid).where('rideId', isEqualTo: r.id).get();
    if (dup.docs.any((d) => d['status'] == 'pendente' || d['status'] == 'aceita')) throw 'Você já solicitou esta carona.';
    final u = (await user(uid).get()).data() ?? {};
    if (u['perfil'] == 'motorista') throw 'Seu perfil de uso é só Motorista. Altere em Ajustes > Conta para pedir caronas.';
    final ref = await db.collection('requests').add({
      'rideId': r.id, 'passageiroId': uid, 'passageiroNome': u['nome'] ?? '',
      'motoristaId': r.motoristaId, 'motoristaNome': r.motoristaNome,
      'origem': r.origem, 'destino': r.destino, 'data': r.data, 'saida': r.saida, 'status': 'pendente',
      if (ponto != null) 'pontoLat': ponto.latitude,
      if (ponto != null) 'pontoLng': ponto.longitude,
      'avaliouMotorista': false, 'avaliouPassageiro': false, 'criadoEm': FieldValue.serverTimestamp(),
    });
    await notify(r.motoristaId, 'Nova solicitação de carona', '${u['nome'] ?? 'Um passageiro'} pediu carona para ${quandoTxt(r.data, r.saida)}.', reqId: ref.id);
  }

  static Future<void> answer(String reqId, String rideId, bool aceitar) => db.runTransaction((t) async {
        final rr = db.collection('requests').doc(reqId), rd = db.collection('rides').doc(rideId);
        final req = await t.get(rr);
        final quando = quandoTxt(req.data()?['data'] as String?, '${req['saida']}');
        if (aceitar) {
          final v = (await t.get(rd))['vagasDisponiveis'] as int;
          if (v < 1) throw 'Sem vagas disponíveis.';
          t.update(rd, {'vagasDisponiveis': v - 1});
        }
        t.update(rr, {'status': aceitar ? 'aceita' : 'recusada'});
        t.set(db.collection('notifications').doc(), _notif(
          req['passageiroId'],
          aceitar ? 'Carona aceita' : 'Carona recusada',
          '${req['motoristaNome']} ${aceitar ? 'aceitou' : 'recusou'} seu pedido para $quando.',
          reqId: reqId,
        ));
      });

  static Future<void> cancel(String reqId, String rideId, {bool notificar = true}) => db.runTransaction((t) async {
        final rr = db.collection('requests').doc(reqId), rd = db.collection('rides').doc(rideId);
        final req = await t.get(rr), ride = await t.get(rd);
        final quando = quandoTxt(req.data()?['data'] as String?, '${req['saida']}');
        // devolve a vaga; "vagaDevolvidaPor" deixa as regras conferirem que o pedido era aceito
        if (req['status'] == 'aceita') {
          t.update(rd, {'vagasDisponiveis': (ride['vagasDisponiveis'] as int) + 1, 'vagaDevolvidaPor': reqId});
        }
        t.update(rr, {'status': 'cancelada'});
        if (notificar) {
          final souPassageiro = req['passageiroId'] == uid;
          t.set(db.collection('notifications').doc(), _notif(
            souPassageiro ? req['motoristaId'] : req['passageiroId'],
            'Carona cancelada',
            '${souPassageiro ? req['passageiroNome'] : req['motoristaNome']} cancelou a carona de $quando.',
            reqId: reqId,
          ));
        }
      });

  // ---------- Avaliação de 1 a 5 (RF11) ----------
  static Future<void> rate({required String reqId, required String paraId, required int nota, required bool paraMotorista, String comentario = ''}) async {
    final ref = user(paraId);
    // Uma avaliação por pessoa por pedido: o id é "{pedidoId}_{quemAvalia}" (ver firestore.rules).
    final avRef = db.collection('ratings').doc('${reqId}_$uid');
    await db.runTransaction((t) async {
      final s = (await t.get(ref)).data() ?? {};
      // a reputação guarda a soma das notas; as regras conferem soma, total e média
      final n = ((s['totalAvaliacoes'] ?? 0) as num).toInt() + 1;
      final soma = ((s['somaNotas'] ?? 0) as num).toInt() + nota;
      t.set(avRef, {
        'pedidoId': reqId, 'deId': uid, 'paraId': paraId, 'nota': nota,
        'comentario': comentario.trim(), 'criadoEm': FieldValue.serverTimestamp(),
      });
      t.update(ref, {'somaNotas': soma, 'totalAvaliacoes': n, 'notaMedia': soma / n, 'ultimaAvaliacaoId': avRef.id});
      t.update(db.collection('requests').doc(reqId), {(paraMotorista ? 'avaliouMotorista' : 'avaliouPassageiro'): true});
      t.set(db.collection('notifications').doc(), _notif(paraId, 'Você recebeu uma avaliação', 'Nota $nota de 5.', reqId: reqId));
    });
    if (paraMotorista) {
      final u = (await ref.get()).data()!;
      final rs = await db.collection('rides').where('motoristaId', isEqualTo: paraId).where('status', isEqualTo: 'aberta').get();
      final b = db.batch();
      for (final d in rs.docs) {
        b.update(d.reference, {'notaMotorista': u['notaMedia'], 'totalAv': u['totalAvaliacoes']});
      }
      await b.commit();
    }
  }

  // ---------- Notificações (RF17) ----------
  static Map<String, dynamic> _notif(String paraId, String titulo, String corpo, {String? reqId}) => {
        'paraId': paraId, 'deId': uid, 'titulo': titulo, 'corpo': corpo,
        if (reqId != null) 'reqId': reqId,
        'lida': false, 'criadoEm': FieldValue.serverTimestamp(),
      };

  /// Falha de notificação nunca deve derrubar a ação principal.
  static Future<void> notify(String paraId, String titulo, String corpo, {String? reqId}) async {
    try {
      await db.collection('notifications').add(_notif(paraId, titulo, corpo, reqId: reqId));
    } catch (_) {}
  }

  static Stream<Snap> myNotifications() => db.collection('notifications').where('paraId', isEqualTo: uid).snapshots();
  static Future<void> markRead(String id) => db.collection('notifications').doc(id).update({'lida': true});
  static Future<void> markAllRead(Iterable<String> ids) async {
    final b = db.batch();
    for (final id in ids) {
      b.update(db.collection('notifications').doc(id), {'lida': true});
    }
    await b.commit();
  }

  // ---------- Chat (RF18) ----------
  static Stream<Snap> messages(String reqId) =>
      db.collection('requests').doc(reqId).collection('messages').orderBy('criadoEm').snapshots();

  static Future<void> sendMessage(String reqId, String outroId, String texto) async {
    final t = texto.trim();
    if (t.isEmpty) return;
    await db.collection('requests').doc(reqId).collection('messages').add({
      'deId': uid, 'texto': t, 'criadoEm': FieldValue.serverTimestamp(),
    });
    final nome = (await user(uid).get()).data()?['nome'] ?? '';
    await notify(outroId, 'Nova mensagem de $nome', t.length > 80 ? '${t.substring(0, 80)}…' : t, reqId: reqId);
  }

  // ---------- Denúncia (RF19) ----------
  static Future<void> report({required String contraId, String contraNome = '', required String motivo, String descricao = '', String? reqId}) async {
    final deNome = (await user(uid).get()).data()?['nome'] ?? '';
    await db.collection('reports').add({
      'deId': uid, 'deNome': deNome, 'contraId': contraId, 'contraNome': contraNome,
      'motivo': motivo, 'descricao': descricao.trim(),
      if (reqId != null) 'reqId': reqId,
      'status': 'aberta', 'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  // ---------- Administração das denúncias (RF19) ----------
  // O perfil de administrador é definido no console do Firebase (users/{uid}.admin = true).
  static Stream<Snap> allReports() => db.collection('reports').snapshots();

  static Future<void> setReportStatus(String id, String deId, String status) async {
    await db.collection('reports').doc(id).update({
      'status': status, 'analisadoPor': uid, 'analisadoEm': FieldValue.serverTimestamp(),
    });
    if (status == 'resolvida' && deId != uid) {
      await notify(deId, 'Denúncia analisada', 'Sua denúncia foi analisada pela moderação. Obrigado por ajudar a manter o UniGo seguro.');
    }
  }

  // ---------- Foto de perfil (RF05) ----------
  // Imagem pequena (até 320 px) guardada em Base64 no próprio documento do usuário.
  static Future<void> setPhoto(String? b64) => user(uid).update({'foto': b64 ?? FieldValue.delete()});

  // ---------- Bloqueio (RF20) ----------
  static Stream<Snap> myBlocks() => db.collection('blocks').where('blockerId', isEqualTo: uid).snapshots();
  static Stream<Set<String>> blockedIds() => myBlocks().map((s) => {for (final d in s.docs) d['blockedId'] as String});

  static Future<void> block(String outroId, String nome) async {
    if (outroId == uid) throw 'Você não pode bloquear a si mesmo.';
    await db.collection('blocks').doc('${uid}_$outroId').set({
      'blockerId': uid, 'blockedId': outroId, 'blockedNome': nome, 'criadoEm': FieldValue.serverTimestamp(),
    });
    // cancela solicitações ativas entre os dois, sem avisar a outra pessoa
    final a = await db.collection('requests').where('passageiroId', isEqualTo: uid).where('motoristaId', isEqualTo: outroId).get();
    final b = await db.collection('requests').where('passageiroId', isEqualTo: outroId).where('motoristaId', isEqualTo: uid).get();
    for (final d in [...a.docs, ...b.docs]) {
      final st = d['status'];
      if (st == 'pendente' || st == 'aceita') await cancel(d.id, d['rideId'], notificar: false);
    }
  }

  static Future<void> unblock(String outroId) => db.collection('blocks').doc('${uid}_$outroId').delete();
}

// ---------- Widgets compartilhados ----------
class Field extends StatelessWidget {
  const Field(this.c, this.label, {super.key, this.obscure = false, this.type, this.validator});
  final TextEditingController c;
  final String label;
  final bool obscure;
  final TextInputType? type;
  final String? Function(String?)? validator;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(controller: c, obscureText: obscure, keyboardType: type, validator: validator, decoration: InputDecoration(labelText: label)),
      );
}

class Wide extends StatelessWidget {
  const Wide(this.child, {super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => SizedBox(width: double.infinity, child: child);
}

class Avatar extends StatelessWidget {
  const Avatar(this.nome, {super.key, this.r = 26, this.foto});
  final String nome;
  final double r;
  final String? foto; // Base64 da foto de perfil (RF05), se houver

  ImageProvider? get _img {
    if (foto == null || foto!.isEmpty) return null;
    try {
      return MemoryImage(base64Decode(foto!));
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final img = _img;
    return CircleAvatar(
      radius: r,
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      backgroundImage: img,
      child: img == null ? Text(nome.isEmpty ? '?' : nome[0].toUpperCase(), style: TextStyle(fontSize: r * .8, fontWeight: FontWeight.w700)) : null,
    );
  }
}

class Nota extends StatelessWidget {
  const Nota(this.nota, {super.key, this.total});
  final double nota;
  final int? total;
  @override
  Widget build(BuildContext context) => Text.rich(TextSpan(children: [
        TextSpan(text: '★ ', style: TextStyle(color: Colors.amber.shade700)),
        TextSpan(text: nota == 0 ? 'Novo' : nota.toStringAsFixed(1), style: const TextStyle(fontWeight: FontWeight.w700)),
        if (total != null && total! > 0) TextSpan(text: '  ($total avaliações)'),
      ]));
}

class InfoRow extends StatelessWidget {
  const InfoRow(this.k, this.v, {super.key});
  final String k, v;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: '$k: ', style: const TextStyle(fontWeight: FontWeight.w700)),
          TextSpan(text: v.isEmpty ? '—' : v),
        ])),
      );
}
