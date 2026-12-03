import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'core.dart';
import 'map_screens.dart';
import 'maps_service.dart';
import 'rides_screens.dart';
import 'social_screens.dart';

const _status = {'pendente': 'Aguardando', 'aceita': 'Aceita', 'recusada': 'Recusada', 'cancelada': 'Cancelada'};
typedef Doc = QueryDocumentSnapshot<Map<String, dynamic>>;

class MyRidesScreen extends StatelessWidget {
  const MyRidesScreen({super.key});

  Widget _list(Stream<Snap> s, Widget Function(Doc) b, String vazio) => StreamBuilder<Snap>(
        stream: s,
        builder: (c, snap) {
          if (snap.hasError) return const Text('Não foi possível carregar.');
          if (!snap.hasData) return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
          final d = snap.data!.docs;
          if (d.isEmpty) return Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(vazio));
          return Column(children: d.map(b).toList());
        },
      );

  LatLng _ll(Map<String, dynamic> m, String a, String b) => LatLng((m[a] as num).toDouble(), (m[b] as num).toDouble());

  Future<void> _rotaMotorista(BuildContext c, String rideId, Map<String, dynamic> ride) => run(c, () async {
        final acc = await Api.acceptedFor(rideId);
        final paradas = [
          for (final d in acc.docs)
            if (d.data()['pontoLat'] != null) Stop('${d.data()['passageiroNome'] ?? ''}', _ll(d.data(), 'pontoLat', 'pontoLng')),
        ];
        if (!c.mounted) return;
        Navigator.push(c, MaterialPageRoute(builder: (_) => RideMapScreen(titulo: 'Rota da carona', origem: _ll(ride, 'origemLat', 'origemLng'), destino: campusPorNome(ride['destino'] as String?), paradas: paradas)));
      });

  Future<void> _rotaPassageiro(BuildContext c, Map<String, dynamic> req) => run(c, () async {
        final ride = (await Api.db.collection('rides').doc(req['rideId']).get()).data();
        if (ride == null || ride['origemLat'] == null) throw 'Esta carona não tem rota no mapa.';
        if (!c.mounted) return;
        Navigator.push(c, MaterialPageRoute(builder: (_) => RideMapScreen(titulo: 'Sua carona', origem: _ll(ride, 'origemLat', 'origemLng'), destino: campusPorNome(ride['destino'] as String?), paradas: [Stop('Seu ponto de encontro', _ll(req, 'pontoLat', 'pontoLng'))])));
      });

  bool _jaOcorreu(Map<String, dynamic> m) {
    final i = inicioCarona(m['data'] as String?, '${m['saida']}');
    return i == null || i.isBefore(DateTime.now());
  }

  void _perfil(BuildContext c, String id, String nome) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => UserProfileScreen(userId: id, nome: nome)));

  Widget _chip(String st) => Chip(label: Text(_status[st] ?? st), visualDensity: VisualDensity.compact);

  void _rate(BuildContext c, String reqId, String paraId, String nome, bool motorista) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => RateScreen(reqId: reqId, paraId: paraId, paraNome: nome, paraMotorista: motorista)));

  void _chat(BuildContext c, String reqId, String outroId, String nome) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => ChatScreen(reqId: reqId, outroId: outroId, outroNome: nome)));

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Minhas caronas'),
            centerTitle: true,
            bottom: const TabBar(tabs: [Tab(text: 'Como passageiro'), Tab(text: 'Como motorista')]),
          ),
          body: TabBarView(children: [
            ListView(padding: const EdgeInsets.all(16), children: [
              _list(Api.myRequests(), (d) {
                final m = d.data(), st = m['status'] as String;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => _perfil(context, m['motoristaId'], '${m['motoristaNome']}'),
                            child: Text('Carona com ${m['motoristaNome']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                        _chip(st),
                        UserActions(userId: m['motoristaId'], nome: '${m['motoristaNome']}', reqId: d.id),
                      ]),
                      Text('${m['origem']} → ${m['destino'] ?? destinoPadrao} · saída ${quandoTxt(m['data'] as String?, '${m['saida']}')}'),
                      Wrap(spacing: 8, children: [
                        if (st == 'pendente' || st == 'aceita')
                          TextButton(onPressed: () => run(context, () => Api.cancel(d.id, m['rideId'])), child: const Text('Cancelar')),
                        if (st == 'aceita' && m['pontoLat'] != null)
                          TextButton(onPressed: () => _rotaPassageiro(context, m), child: const Text('Ver no mapa')),
                        if (st == 'aceita')
                          TextButton(onPressed: () => _chat(context, d.id, m['motoristaId'], '${m['motoristaNome']}'), child: const Text('Conversar')),
                        if (st == 'aceita' && m['avaliouMotorista'] != true && _jaOcorreu(m))
                          FilledButton.tonal(style: smallBtn, onPressed: () => _rate(context, d.id, m['motoristaId'], m['motoristaNome'], true), child: const Text('Avaliar motorista'))
                        else if (st == 'aceita' && m['avaliouMotorista'] != true)
                          const Text('Avaliação liberada após a carona.', style: TextStyle(fontSize: 12)),
                      ]),
                    ]),
                  ),
                );
              }, 'Você ainda não pediu nenhuma carona. Veja as opções na aba Caronas.'),
            ]),
            ListView(padding: const EdgeInsets.all(16), children: [
              Wide(FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Ofertar carona'),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OfferRideScreen())),
              )),
              const SizedBox(height: 20),
              Text('Minhas ofertas', style: Theme.of(context).textTheme.titleMedium),
              _list(Api.myRides(), (d) {
                final m = d.data(), aberta = m['status'] == 'aberta';
                return Card(
                  child: Column(children: [
                    ListTile(
                      title: Text('${m['origem']} → ${m['destino'] ?? destinoPadrao} · ${quandoTxt(m['data'] as String?, '${m['saida']}')}'),
                      subtitle: Text('${m['vagasDisponiveis']}/${m['vagas']} vagas · ${brl(m['valor'])} · ${aberta ? 'Aberta' : 'Encerrada'}'),
                    ),
                    Wrap(spacing: 8, children: [
                      if (m['origemLat'] != null) TextButton.icon(icon: const Icon(Icons.route), label: const Text('Ver rota'), onPressed: () => _rotaMotorista(context, d.id, m)),
                      if (aberta) TextButton(onPressed: () => run(context, () => Api.closeRide(d.id)), child: const Text('Encerrar')),
                    ]),
                  ]),
                );
              }, 'Você ainda não ofertou nenhuma carona.'),
              const SizedBox(height: 20),
              Text('Solicitações recebidas', style: Theme.of(context).textTheme.titleMedium),
              _list(Api.requestsToMe(), (d) {
                final m = d.data(), st = m['status'] as String;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => _perfil(context, m['passageiroId'], '${m['passageiroNome']}'),
                            child: Row(children: [
                              Avatar(m['passageiroNome'] ?? '', r: 18),
                              const SizedBox(width: 10),
                              Expanded(child: Text('${m['passageiroNome']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                            ]),
                          ),
                        ),
                        _chip(st),
                        UserActions(userId: m['passageiroId'], nome: '${m['passageiroNome']}', reqId: d.id),
                      ]),
                      Text('${m['origem']} → ${m['destino'] ?? destinoPadrao} · saída ${quandoTxt(m['data'] as String?, '${m['saida']}')}'),
                      Wrap(spacing: 8, children: [
                        if (st == 'pendente') ...[
                          TextButton(onPressed: () => run(context, () => Api.answer(d.id, m['rideId'], false)), child: const Text('Recusar')),
                          FilledButton(style: smallBtn, onPressed: () => run(context, () => Api.answer(d.id, m['rideId'], true)), child: const Text('Aceitar')),
                        ],
                        if (st == 'aceita')
                          TextButton(onPressed: () => _chat(context, d.id, m['passageiroId'], '${m['passageiroNome']}'), child: const Text('Conversar')),
                        if (st == 'aceita' && m['avaliouPassageiro'] != true && _jaOcorreu(m))
                          FilledButton.tonal(style: smallBtn, onPressed: () => _rate(context, d.id, m['passageiroId'], m['passageiroNome'], false), child: const Text('Avaliar passageiro'))
                        else if (st == 'aceita' && m['avaliouPassageiro'] != true)
                          const Text('Avaliação liberada após a carona.', style: TextStyle(fontSize: 12)),
                      ]),
                    ]),
                  ),
                );
              }, 'Nenhuma solicitação por enquanto.'),
            ]),
          ]),
        ),
      );
}

class RateScreen extends StatefulWidget {
  const RateScreen({super.key, required this.reqId, required this.paraId, required this.paraNome, required this.paraMotorista});
  final String reqId, paraId, paraNome;
  final bool paraMotorista;
  @override
  State<RateScreen> createState() => _RateState();
}

class _RateState extends State<RateScreen> {
  int _nota = 0;
  final _cm = TextEditingController();
  bool _busy = false;

  Future<void> _enviar() async {
    final nav = Navigator.of(context), m = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await Api.rate(reqId: widget.reqId, paraId: widget.paraId, nota: _nota, paraMotorista: widget.paraMotorista, comentario: _cm.text);
      nav.pop();
      m.showSnackBar(const SnackBar(content: Text('Avaliação enviada. Obrigado!')));
    } catch (e) {
      if (mounted) { setState(() => _busy = false); snack(context, errMsg(e)); }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Avaliar carona'), centerTitle: true),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Avatar(widget.paraNome, r: 44),
            const SizedBox(height: 12),
            Text('Como foi a carona com ${widget.paraNome}?', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: '$i estrela${i > 1 ? 's' : ''}',
                  iconSize: 44,
                  color: Colors.amber.shade700,
                  icon: Icon(i <= _nota ? Icons.star : Icons.star_border),
                  onPressed: () => setState(() => _nota = i),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(controller: _cm, maxLines: 3, decoration: const InputDecoration(labelText: 'Comentário (opcional)')),
            const SizedBox(height: 24),
            Wide(FilledButton(onPressed: (_nota == 0 || _busy) ? null : _enviar, child: const Text('Enviar avaliação'))),
          ]),
        ),
      );
}
