import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'core.dart';
import 'maps_service.dart';

LatLngBounds _boundsOf(List<LatLng> l) {
  var minLat = l.first.latitude, maxLat = minLat, minLng = l.first.longitude, maxLng = minLng;
  for (final p in l) {
    minLat = math.min(minLat, p.latitude);
    maxLat = math.max(maxLat, p.latitude);
    minLng = math.min(minLng, p.longitude);
    maxLng = math.max(maxLng, p.longitude);
  }
  return LatLngBounds(southwest: LatLng(minLat, minLng), northeast: LatLng(maxLat, maxLng));
}

Future<void> _fit(GoogleMapController? c, List<LatLng> pts) async {
  if (c == null || pts.length < 2) return;
  await Future.delayed(const Duration(milliseconds: 350));
  try {
    await c.animateCamera(CameraUpdate.newLatLngBounds(_boundsOf(pts), 64));
  } catch (_) {}
}

BitmapDescriptor _hue(double h) => BitmapDescriptor.defaultMarkerWithHue(h);

/// Escolher um ponto tocando no mapa (ponto de partida do motorista).
class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({super.key, required this.titulo, this.inicial});
  final String titulo;
  final LatLng? inicial;
  @override
  State<MapPickerScreen> createState() => _PickerState();
}

class _PickerState extends State<MapPickerScreen> {
  LatLng? _p;
  GoogleMapController? _c;

  @override
  void initState() {
    super.initState();
    _p = widget.inicial;
  }

  Future<void> _minhaPos() async {
    final p = await posicaoAtual();
    if (!mounted) return;
    if (p == null) return snack(context, 'Não foi possível obter sua localização. Toque no mapa para escolher o ponto.');
    setState(() => _p = p);
    _c?.animateCamera(CameraUpdate.newLatLngZoom(p, 15));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.titulo), centerTitle: true),
        body: Stack(children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(target: _p ?? kSaoPaulo, zoom: _p == null ? 11 : 15),
            onMapCreated: (c) => _c = c,
            onTap: (p) => setState(() => _p = p),
            markers: {if (_p != null) Marker(markerId: const MarkerId('p'), position: _p!)},
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
          ),
          Positioned(
            left: 16, right: 16, bottom: 16,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Wide(FilledButton.tonal(onPressed: _minhaPos, child: const Text('Usar minha localização'))),
              const SizedBox(height: 8),
              Wide(FilledButton(onPressed: _p == null ? null : () => Navigator.pop(context, _p), child: const Text('Confirmar ponto'))),
            ]),
          ),
        ]),
      );
}

/// O passageiro vê a rota do motorista e confirma o ponto de encontro sugerido (RF13, RF16).
class PickupScreen extends StatefulWidget {
  const PickupScreen(this.ride, {super.key});
  final Ride ride;
  @override
  State<PickupScreen> createState() => _PickupState();
}

class _PickupState extends State<PickupScreen> {
  GoogleMapController? _c;
  RouteInfo? _route;
  LatLng? _me;
  MeetPoint? _meet;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await computeRoute(widget.ride.origemLatLng!, campusPorNome(widget.ride.destino).ponto);
      final me = await posicaoAtual();
      if (!mounted) return;
      setState(() {
        _route = r;
        _me = me;
        _meet = me == null ? null : suggestMeetingPoint(me, r.points);
      });
      _fit(_c, r.points);
    } catch (e) {
      if (mounted) setState(() => _err = errMsg(e));
    }
  }

  void _tap(LatLng p) {
    final r = _route;
    if (r == null) return;
    setState(() {
      _me = p;
      _meet = suggestMeetingPoint(p, r.points);
    });
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.ride.origemLatLng!;
    final destino = campusPorNome(widget.ride.destino);
    String msg;
    if (_err != null) {
      msg = _err!;
    } else if (_route == null) {
      msg = 'Calculando a rota…';
    } else if (_meet == null) {
      msg = 'Toque no mapa para marcar onde você está. Vamos sugerir o ponto da rota mais próximo de você.';
    } else {
      msg = 'Ponto de encontro sugerido a ${_meet!.walkMeters.round()} m de você. Trajeto até ${destino.nome}: ${_route!.resumo}.';
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Ponto de encontro'), centerTitle: true),
      body: Column(children: [
        Expanded(
          child: GoogleMap(
            initialCameraPosition: CameraPosition(target: o, zoom: 12),
            onMapCreated: (c) { _c = c; if (_route != null) _fit(c, _route!.points); },
            onTap: _tap,
            zoomControlsEnabled: false,
            myLocationButtonEnabled: false,
            polylines: {if (_route != null) Polyline(polylineId: const PolylineId('r'), points: _route!.points, width: 5, color: kPrimary)},
            markers: {
              Marker(markerId: const MarkerId('o'), position: o, icon: _hue(BitmapDescriptor.hueViolet), infoWindow: const InfoWindow(title: 'Saída do motorista')),
              Marker(markerId: const MarkerId('d'), position: destino.ponto, infoWindow: InfoWindow(title: destino.rotulo)),
              if (_me != null) Marker(markerId: const MarkerId('me'), position: _me!, icon: _hue(BitmapDescriptor.hueAzure), infoWindow: const InfoWindow(title: 'Você')),
              if (_meet != null) Marker(markerId: const MarkerId('m'), position: _meet!.point, icon: _hue(BitmapDescriptor.hueGreen), infoWindow: const InfoWindow(title: 'Ponto de encontro')),
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(msg),
            const SizedBox(height: 12),
            Wide(FilledButton(
              onPressed: _meet == null ? null : () => Navigator.pop(context, PickupChoice(_meet!.point, _meet!.walkMeters)),
              child: const Text('Confirmar ponto de encontro'),
            )),
          ]),
        ),
      ]),
    );
  }
}

/// Rota da carona com os passageiros na ordem otimizada por Dijkstra (RF13, RF14, RF15).
class RideMapScreen extends StatefulWidget {
  const RideMapScreen({super.key, required this.titulo, required this.origem, required this.destino, required this.paradas});
  final String titulo;
  final LatLng origem;
  final Campus destino;
  final List<Stop> paradas;
  @override
  State<RideMapScreen> createState() => _RideMapState();
}

class _RideMapState extends State<RideMapScreen> {
  GoogleMapController? _c;
  RouteInfo? _route;
  List<Stop> _ordem = [];
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final idx = ordemColeta(widget.origem, widget.paradas.map((s) => s.ponto).toList(), widget.destino.ponto);
      final ordem = [for (final i in idx) widget.paradas[i]];
      final r = await computeRoute(widget.origem, widget.destino.ponto, via: ordem.map((s) => s.ponto).toList());
      if (!mounted) return;
      setState(() { _ordem = ordem; _route = r; });
      _fit(_c, r.points);
    } catch (e) {
      if (mounted) setState(() => _err = errMsg(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.titulo), centerTitle: true),
        body: Column(children: [
          Expanded(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(target: widget.origem, zoom: 12),
              onMapCreated: (c) { _c = c; if (_route != null) _fit(c, _route!.points); },
              zoomControlsEnabled: false,
              myLocationButtonEnabled: false,
              polylines: {if (_route != null) Polyline(polylineId: const PolylineId('r'), points: _route!.points, width: 5, color: kPrimary)},
              markers: {
                Marker(markerId: const MarkerId('o'), position: widget.origem, icon: _hue(BitmapDescriptor.hueViolet), infoWindow: const InfoWindow(title: 'Saída')),
                Marker(markerId: const MarkerId('d'), position: widget.destino.ponto, infoWindow: InfoWindow(title: widget.destino.rotulo)),
                for (var i = 0; i < _ordem.length; i++)
                  Marker(markerId: MarkerId('s$i'), position: _ordem[i].ponto, icon: _hue(BitmapDescriptor.hueGreen), infoWindow: InfoWindow(title: '${i + 1}. ${_ordem[i].nome}')),
              },
            ),
          ),
          SizedBox(
            height: 200,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text(_err ?? (_route == null ? 'Calculando a rota…' : 'Trajeto total: ${_route!.resumo}'), style: const TextStyle(fontWeight: FontWeight.w700)),
              if (_ordem.length > 1) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Ordem de coleta pela menor distância total.')),
              if (_ordem.isEmpty && _err == null) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Nenhum passageiro com ponto de encontro definido ainda.')),
              for (var i = 0; i < _ordem.length; i++)
                ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: CircleAvatar(radius: 14, child: Text('${i + 1}')), title: Text(_ordem[i].nome)),
            ]),
          ),
        ]),
      );
}
