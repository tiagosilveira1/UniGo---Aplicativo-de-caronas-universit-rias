import 'package:flutter/material.dart';

import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'core.dart';
import 'map_screens.dart';
import 'maps_service.dart';
import 'social_screens.dart';

class RidesScreen extends StatefulWidget {
  const RidesScreen({super.key});
  @override
  State<RidesScreen> createState() => _RidesState();
}

/// Faixas de horário usadas no filtro, pela ordem em que aparecem nos chips.
const _faixasHorario = {
  'Manhã (até 12h)': ['00:00', '11:59'],
  'Tarde (12h–18h)': ['12:00', '17:59'],
  'Noite (após 18h)': ['18:00', '23:59'],
};

const _dias = ['Qualquer', 'Hoje', 'Amanhã'];
const _generosFiltro = ['Todos', 'Feminino', 'Masculino', 'Outro'];

class _RidesState extends State<RidesScreen> {
  String _destino = 'Todos'; // campus de destino; começa no campus do e-mail do usuário
  String _reg = 'Todas'; // localização — filtro mais citado no questionário (44,7%)
  String _faixa = 'Todas'; // horário — filtro mais citado no questionário (49,1%)
  double _notaMin = 0; // avaliação do motorista — 2º mais citado (48,7%)
  String _dia = 'Qualquer'; // Qualquer, Hoje, Amanhã ou uma data escolhida (yyyy-MM-dd)
  String _genero = 'Todos'; // gênero do motorista (Diagrama 4)
  bool _best = false, _mesmosInteresses = false, _mesmaPers = false;
  String _meusHobbies = '', _minhaPers = '';

  @override
  void initState() {
    super.initState();
    _destino = faculdadeDoEmail(Api.auth.currentUser?.email ?? '') ?? 'Todos';
    Api.user(Api.uid).get().then((s) {
      if (!mounted) return;
      final d = s.data() ?? {};
      setState(() {
        _meusHobbies = d['hobbies'] ?? '';
        _minhaPers = d['personalidade'] ?? '';
      });
    }).catchError((_) {});
  }

  bool get _diaEscolhido => !_dias.contains(_dia);

  int get _ativos => [
        _faixa != 'Todas',
        _notaMin > 0,
        _dia != 'Qualquer',
        _genero != 'Todos',
        _mesmosInteresses,
        _mesmaPers,
        _best,
      ].where((b) => b).length;

  void _resetar() {
    _faixa = 'Todas';
    _notaMin = 0;
    _dia = 'Qualquer';
    _genero = 'Todos';
    _mesmosInteresses = _mesmaPers = _best = false;
  }

  void _limpar() => setState(_resetar);

  bool _noDia(Ride r) {
    if (_dia == 'Qualquer') return true;
    final hoje = DateTime.now();
    final alvo = _dia == 'Hoje' ? ymd(hoje) : (_dia == 'Amanhã' ? ymd(hoje.add(const Duration(days: 1))) : _dia);
    return r.data == alvo;
  }

  /// Esconde caronas que já saíram (com 15 min de tolerância). Caronas antigas, sem data, continuam visíveis.
  bool _futura(Ride r) {
    final i = r.inicio;
    return i == null || i.isAfter(DateTime.now().subtract(const Duration(minutes: 15)));
  }

  void _abrirFiltros() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          void upd(VoidCallback f) {
            setState(f);
            setS(() {});
          }

          Widget titulo(String t) => Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 6),
                child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
              );

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                titulo('Data'),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final d in _dias)
                    ChoiceChip(label: Text(d == 'Qualquer' ? 'Qualquer data' : d), selected: _dia == d, onSelected: (_) => upd(() => _dia = d)),
                  ChoiceChip(
                    label: Text(_diaEscolhido ? fmtData(_dia) : 'Escolher data…'),
                    selected: _diaEscolhido,
                    onSelected: (_) async {
                      final hoje = DateTime.now();
                      final p = await showDatePicker(context: ctx, initialDate: hoje, firstDate: hoje, lastDate: hoje.add(const Duration(days: 60)));
                      if (p != null) upd(() => _dia = ymd(p));
                    },
                  ),
                ]),
                titulo('Horário de saída'),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final f in ['Todas', ..._faixasHorario.keys])
                    ChoiceChip(label: Text(f), selected: _faixa == f, onSelected: (_) => upd(() => _faixa = f)),
                ]),
                titulo('Avaliação do motorista'),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final n in [0.0, 4.0, 4.5])
                    ChoiceChip(
                      label: Text(n == 0 ? 'Qualquer nota' : '${n == n.roundToDouble() ? n.toInt() : n}+ ★'),
                      selected: _notaMin == n,
                      onSelected: (_) => upd(() => _notaMin = n),
                    ),
                ]),
                titulo('Gênero do motorista'),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final g in _generosFiltro) ChoiceChip(label: Text(g), selected: _genero == g, onSelected: (_) => upd(() => _genero = g)),
                ]),
                titulo('Afinidade'),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  FilterChip(label: const Text('Interesses em comum'), selected: _mesmosInteresses, onSelected: (v) => upd(() => _mesmosInteresses = v)),
                  FilterChip(label: const Text('Personalidade parecida'), selected: _mesmaPers, onSelected: (v) => upd(() => _mesmaPers = v)),
                ]),
                if ((_mesmosInteresses && _meusHobbies.trim().isEmpty) || (_mesmaPers && _minhaPers.trim().isEmpty))
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text('Preencha seus interesses e sua personalidade em Ajustes > Sobre você para usar estes filtros.', style: TextStyle(fontSize: 12)),
                  ),
                titulo('Ordenação'),
                FilterChip(label: const Text('Melhor avaliação primeiro'), selected: _best, onSelected: (v) => upd(() => _best = v)),
                const SizedBox(height: 20),
                Row(children: [
                  TextButton(onPressed: () => upd(_resetar), child: const Text('Limpar filtros')),
                  const Spacer(),
                  FilledButton(style: smallBtn, onPressed: () => Navigator.pop(ctx), child: const Text('Ver caronas')),
                ]),
              ]),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Caronas disponíveis'), centerTitle: true),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: DropdownButtonFormField<String>(
              initialValue: _destino,
              decoration: const InputDecoration(labelText: 'Destino', isDense: true),
              items: [
                const DropdownMenuItem(value: 'Todos', child: Text('Todos os campi')),
                for (final c in campi) DropdownMenuItem(value: c.nome, child: Text(c.rotulo)),
              ],
              onChanged: (v) => setState(() => _destino = v!),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Wrap(spacing: 8, runSpacing: 4, children: [
              for (final r in ['Todas', ...regioes])
                ChoiceChip(label: Text(r), selected: _reg == r, onSelected: (_) => setState(() => _reg = r)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.tune),
                label: Text(_ativos == 0 ? 'Filtros' : 'Filtros ($_ativos)'),
                onPressed: _abrirFiltros,
              ),
              if (_ativos > 0) TextButton(onPressed: _limpar, child: const Text('Limpar')),
            ]),
          ),
          Expanded(
            child: StreamBuilder<Set<String>>(
              stream: Api.blockedIds(),
              builder: (c, bs) => StreamBuilder<List<Ride>>(
                stream: Api.openRides(),
                builder: (c, s) {
                  if (s.hasError) return const Center(child: Text('Não foi possível carregar as caronas.'));
                  if (!s.hasData) return const Center(child: CircularProgressIndicator());
                  final faixa = _faixasHorario[_faixa];
                  final l = s.data!.where((r) =>
                      r.vagas > 0 &&
                      r.motoristaId != Api.uid &&
                      !(bs.data ?? const <String>{}).contains(r.motoristaId) &&
                      _futura(r) &&
                      (_destino == 'Todos' || r.destino == _destino) &&
                      (_reg == 'Todas' || r.origem == _reg) &&
                      _noDia(r) &&
                      (faixa == null || (r.saida.compareTo(faixa[0]) >= 0 && r.saida.compareTo(faixa[1]) <= 0)) &&
                      r.nota >= _notaMin &&
                      (_genero == 'Todos' || r.genero == _genero) &&
                      (!_mesmosInteresses || temEmComum(_meusHobbies, r.hobbies)) &&
                      (!_mesmaPers || temEmComum(_minhaPers, r.personalidade))).toList()
                    ..sort((a, b) => _best ? b.nota.compareTo(a.nota) : '${a.data} ${a.saida}'.compareTo('${b.data} ${b.saida}'));
                  if (l.isEmpty) {
                    return const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('Nenhuma carona com esses filtros. Tente outra combinação ou ofereça uma na aba Minhas caronas.', textAlign: TextAlign.center)));
                  }
                  return ListView.builder(padding: const EdgeInsets.all(16), itemCount: l.length, itemBuilder: (c, i) => _RideCard(l[i]));
                },
              ),
            ),
          ),
        ]),
      );
}

class _RideCard extends StatelessWidget {
  const _RideCard(this.r);
  final Ride r;
  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RideDetailScreen(r))),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Avatar(r.motoristaNome),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.motoristaNome, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Nota(r.nota),
                  const SizedBox(height: 4),
                  Text('Saída: ${quandoTxt(r.data, r.saida)}'),
                  Text('Origem: ${r.origem}'),
                  Text('Destino: ${campusPorNome(r.destino).rotulo}'),
                ]),
              ),
              Text(brl(r.valor), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );
}

class RideDetailScreen extends StatefulWidget {
  const RideDetailScreen(this.r, {super.key});
  final Ride r;
  @override
  State<RideDetailScreen> createState() => _RideDetailState();
}

class _RideDetailState extends State<RideDetailScreen> {
  bool _busy = false;
  PickupChoice? _pick;

  Future<void> _pedir() async {
    if (widget.r.origemLatLng != null && _pick == null) {
      return snack(context, 'Escolha o ponto de encontro no mapa antes de solicitar.');
    }
    setState(() => _busy = true);
    try {
      await Api.requestRide(widget.r, ponto: _pick?.meeting);
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const RequestSuccessScreen()));
    } catch (e) {
      if (mounted) { setState(() => _busy = false); snack(context, errMsg(e)); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Perfil do motorista'),
        centerTitle: true,
        actions: [UserActions(userId: r.motoristaId, nome: r.motoristaNome, onBlocked: () => Navigator.pop(context))],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          const SizedBox(height: 8),
          Avatar(r.motoristaNome, r: 52),
          const SizedBox(height: 14),
          Text(r.motoristaNome, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          Nota(r.nota, total: r.totalAv),
          const SizedBox(height: 20),
          Align(alignment: Alignment.centerLeft, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            InfoRow('Saída', quandoTxt(r.data, r.saida)), InfoRow('Origem', r.origem), InfoRow('Destino', campusPorNome(r.destino).rotulo),
            InfoRow('Valor', brl(r.valor)), InfoRow('Veículo', r.veiculo), InfoRow('Vagas', '${r.vagas}'),
            InfoRow('Hobbies', r.hobbies), InfoRow('Personalidade', r.personalidade),
          ])),
          const SizedBox(height: 24),
          if (r.origemLatLng != null) ...[
            Wide(OutlinedButton.icon(
              icon: const Icon(Icons.map_outlined),
              label: Text(_pick == null ? 'Ver rota e escolher ponto de encontro' : 'Ponto de encontro a ${_pick!.walkMeters.round()} m de você'),
              onPressed: () async {
                final c = await Navigator.push<PickupChoice>(context, MaterialPageRoute(builder: (_) => PickupScreen(r)));
                if (c != null) setState(() => _pick = c);
              },
            )),
            const SizedBox(height: 12),
          ],
          Wide(FilledButton(onPressed: _busy ? null : _pedir, child: const Text('Selecionar carona'))),
        ]),
      ),
    );
  }
}

class RequestSuccessScreen extends StatelessWidget {
  const RequestSuccessScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(automaticallyImplyLeading: false, title: const Text('Carona solicitada com sucesso!'), centerTitle: true),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.check_circle, size: 120, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            const Text('O motorista vai analisar seu pedido. Acompanhe em Minhas caronas.', textAlign: TextAlign.center),
            const SizedBox(height: 32),
            Wide(FilledButton(onPressed: () => Navigator.popUntil(context, (r) => r.isFirst), child: const Text('Voltar'))),
          ]),
        ),
      );
}

class OfferRideScreen extends StatefulWidget {
  const OfferRideScreen({super.key});
  @override
  State<OfferRideScreen> createState() => _OfferState();
}

class _OfferState extends State<OfferRideScreen> {
  String _origem = regioes.first;
  String _destino = faculdadeDoEmail(Api.auth.currentUser?.email ?? '') ?? campi.first.nome;
  DateTime? _data;
  TimeOfDay? _hora;
  int _vagas = 3;
  LatLng? _ponto;
  final _valor = TextEditingController(), _veiculo = TextEditingController();
  bool _busy = false;

  String get _saida => '${_hora!.hour.toString().padLeft(2, '0')}:${_hora!.minute.toString().padLeft(2, '0')}';

  Future<void> _salvar() async {
    final valor = double.tryParse(_valor.text.replaceAll(',', '.'));
    if (_data == null) return snack(context, 'Escolha a data da carona.');
    if (_hora == null) return snack(context, 'Escolha o horário de saída.');
    final inicio = DateTime(_data!.year, _data!.month, _data!.day, _hora!.hour, _hora!.minute);
    if (inicio.isBefore(DateTime.now())) return snack(context, 'A data e o horário de saída precisam ser futuros.');
    if (valor == null || valor < 0) return snack(context, 'Informe o valor da carona.');
    if (_veiculo.text.trim().isEmpty) return snack(context, 'Informe o modelo do veículo.');
    if (_ponto == null) return snack(context, 'Marque o ponto de partida no mapa.');
    final nav = Navigator.of(context), m = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await Api.offerRide(origem: _origem, destino: _destino, data: _data!, saida: _saida, valor: valor, vagas: _vagas, veiculo: _veiculo.text.trim(), origemPonto: _ponto);
      nav.pop();
      m.showSnackBar(const SnackBar(content: Text('Carona ofertada.')));
    } catch (e) {
      if (mounted) { setState(() => _busy = false); snack(context, errMsg(e)); }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ofertar carona'), centerTitle: true),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DropdownButtonFormField<String>(
              initialValue: _origem,
              decoration: const InputDecoration(labelText: 'Origem'),
              items: [for (final r in regioes) DropdownMenuItem(value: r, child: Text(r))],
              onChanged: (v) => setState(() => _origem = v!),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _destino,
              decoration: const InputDecoration(labelText: 'Destino'),
              items: [for (final c in campi) DropdownMenuItem(value: c.nome, child: Text(c.rotulo))],
              onChanged: (v) => setState(() => _destino = v!),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.event),
              label: Text(_data == null ? 'Data da carona' : 'Data: ${fmtData(ymd(_data!))}/${_data!.year}'),
              onPressed: () async {
                final hoje = DateTime.now();
                final d = await showDatePicker(context: context, initialDate: _data ?? hoje, firstDate: hoje, lastDate: hoje.add(const Duration(days: 60)));
                if (d != null) setState(() => _data = d);
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.schedule),
              label: Text(_hora == null ? 'Horário de saída' : 'Saída às $_saida'),
              onPressed: () async {
                final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 7, minute: 30));
                if (t != null) setState(() => _hora = t);
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.place_outlined),
              label: Text(_ponto == null ? 'Ponto de partida no mapa' : 'Ponto de partida definido'),
              onPressed: () async {
                final p = await Navigator.push<LatLng>(context, MaterialPageRoute(builder: (_) => MapPickerScreen(titulo: 'Ponto de partida', inicial: _ponto)));
                if (p != null) setState(() => _ponto = p);
              },
            ),
            const SizedBox(height: 12),
            Field(_valor, 'Valor por passageiro (R\$)', type: const TextInputType.numberWithOptions(decimal: true)),
            DropdownButtonFormField<int>(
              initialValue: _vagas,
              decoration: const InputDecoration(labelText: 'Vagas'),
              items: [for (final n in [1, 2, 3, 4]) DropdownMenuItem(value: n, child: Text('$n'))],
              onChanged: (v) => setState(() => _vagas = v!),
            ),
            const SizedBox(height: 12),
            Field(_veiculo, 'Modelo do veículo'),
            const SizedBox(height: 12),
            Wide(FilledButton(onPressed: _busy ? null : _salvar, child: const Text('Publicar carona'))),
          ]),
        ),
      );
}
