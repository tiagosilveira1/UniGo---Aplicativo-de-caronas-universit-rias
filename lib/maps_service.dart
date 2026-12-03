import 'dart:convert';
import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

/// Passe a chave com: flutter run --dart-define=MAPS_API_KEY=SUA_CHAVE
const mapsApiKey = String.fromEnvironment('MAPS_API_KEY');

/// Mackenzie, campus Higienópolis (R. da Consolação, 930).
const kMackenzie = LatLng(-23.5481, -46.6504);
const kSaoPaulo = LatLng(-23.5505, -46.6333);

/// Campus de destino de uma carona. [nome] é o valor salvo no campo "destino" do Firestore.
class Campus {
  const Campus(this.nome, this.local, this.ponto);
  final String nome, local;
  final LatLng ponto;
  String get rotulo => '$nome ($local)';
}

/// Destinos aceitos nas caronas, com as coordenadas do campus principal de cada faculdade (Google Maps).
const campi = [
  Campus('Mackenzie', 'Higienópolis', kMackenzie),
  Campus('USP', 'Butantã', LatLng(-23.5597, -46.7242)),
  Campus('Mauá', 'São Caetano do Sul', LatLng(-23.6481, -46.5733)),
  Campus('Unifesp', 'Vila Clementino', LatLng(-23.5981, -46.6442)),
  Campus('FIAP', 'Paulista', LatLng(-23.5641, -46.6524)),
  Campus('Unesp', 'Barra Funda', LatLng(-23.5242, -46.6665)),
  Campus('FEI', 'São Bernardo do Campo', LatLng(-23.7242, -46.5794)),
];

/// Campus pelo nome salvo na carona. Caronas antigas, sem destino, vão para o Mackenzie.
Campus campusPorNome(String? nome) => campi.firstWhere((c) => c.nome == nome, orElse: () => campi.first);

class RouteInfo {
  RouteInfo(this.points, this.meters, this.seconds);
  final List<LatLng> points;
  final int meters, seconds;
  String get resumo => '${(meters / 1000).toStringAsFixed(1)} km · ${(seconds / 60).round()} min';
}

class Stop {
  Stop(this.nome, this.ponto);
  final String nome;
  final LatLng ponto;
}

class MeetPoint {
  MeetPoint(this.point, this.walkMeters);
  final LatLng point;
  final double walkMeters;
}

class PickupChoice {
  PickupChoice(this.meeting, this.walkMeters);
  final LatLng meeting;
  final double walkMeters;
}

/// Distância em metros entre dois pontos (Haversine).
double distM(LatLng a, LatLng b) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(b.latitude - a.latitude), dLng = rad(b.longitude - a.longitude);
  final h = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(a.latitude)) * math.cos(rad(b.latitude)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(h));
}

List<LatLng> decodePolyline(String s) {
  final out = <LatLng>[];
  int i = 0, lat = 0, lng = 0;
  while (i < s.length) {
    int shift = 0, result = 0, b;
    do {
      b = s.codeUnitAt(i++) - 63;
      result |= (b & 0x1f) << shift;
      shift += 5;
    } while (b >= 0x20);
    lat += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
    shift = 0;
    result = 0;
    do {
      b = s.codeUnitAt(i++) - 63;
      result |= (b & 0x1f) << shift;
      shift += 5;
    } while (b >= 0x20);
    lng += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
    out.add(LatLng(lat / 1e5, lng / 1e5));
  }
  return out;
}

/// Rota de carro pela Routes API do Google (substitui a Directions API legada).
Future<RouteInfo> computeRoute(LatLng origem, LatLng destino, {List<LatLng> via = const []}) async {
  if (mapsApiKey.isEmpty) throw 'Chave do Google Maps não configurada. Rode com --dart-define=MAPS_API_KEY=SUA_CHAVE.';
  Map<String, dynamic> wp(LatLng p) => {'location': {'latLng': {'latitude': p.latitude, 'longitude': p.longitude}}};
  final res = await http.post(
    Uri.parse('https://routes.googleapis.com/directions/v2:computeRoutes'),
    headers: {
      'Content-Type': 'application/json',
      'X-Goog-Api-Key': mapsApiKey,
      'X-Goog-FieldMask': 'routes.distanceMeters,routes.duration,routes.polyline.encodedPolyline',
    },
    body: jsonEncode({
      'origin': wp(origem),
      'destination': wp(destino),
      if (via.isNotEmpty) 'intermediates': via.map(wp).toList(),
      'travelMode': 'DRIVE',
      'languageCode': 'pt-BR',
      'units': 'METRIC',
    }),
  );
  if (res.statusCode != 200) throw 'Não foi possível calcular a rota agora.';
  final routes = (jsonDecode(res.body)['routes'] as List?) ?? [];
  if (routes.isEmpty) throw 'Nenhuma rota encontrada para esses pontos.';
  final r = routes.first as Map<String, dynamic>;
  final secs = double.tryParse((r['duration'] as String? ?? '0s').replaceAll('s', ''))?.round() ?? 0;
  return RouteInfo(decodePolyline(r['polyline']['encodedPolyline'] as String), (r['distanceMeters'] ?? 0) as int, secs);
}

/// Ponto de encontro sugerido: o ponto da rota do motorista mais próximo do passageiro (RF16).
MeetPoint suggestMeetingPoint(LatLng passageiro, List<LatLng> rota) {
  var best = rota.first;
  var d = double.infinity;
  for (final p in rota) {
    final x = distM(passageiro, p);
    if (x < d) { d = x; best = p; }
  }
  return MeetPoint(best, d);
}

/// Ordem de coleta dos passageiros com a menor distância total: origem → coletas → destino (RF15).
/// Dijkstra sobre o grafo de estados (posição atual, conjunto de passageiros já coletados).
/// Devolve os índices de [coletas] na ordem em que devem ser visitados.
List<int> ordemColeta(LatLng origem, List<LatLng> coletas, LatLng destino) {
  final n = coletas.length;
  if (n <= 1) return List.generate(n, (i) => i);
  final pts = [origem, ...coletas]; // 0 = origem, 1..n = coletas
  final full = (1 << n) - 1;
  int key(int pos, int mask) => mask * (n + 1) + pos;
  final dist = <int, double>{0: 0};
  final prev = <int, int>{};
  final done = <int>{};
  final open = <int>[0];
  var best = double.infinity;
  var bestKey = -1;
  while (open.isNotEmpty) {
    open.sort((a, b) => dist[a]!.compareTo(dist[b]!));
    final u = open.removeAt(0);
    if (!done.add(u)) continue;
    final pos = u % (n + 1), mask = u ~/ (n + 1);
    if (mask == full) {
      final total = dist[u]! + distM(pts[pos], destino);
      if (total < best) { best = total; bestKey = u; }
      continue;
    }
    for (var j = 0; j < n; j++) {
      if ((mask & (1 << j)) != 0) continue;
      final v = key(j + 1, mask | (1 << j));
      final nd = dist[u]! + distM(pts[pos], pts[j + 1]);
      if (nd < (dist[v] ?? double.infinity)) {
        dist[v] = nd;
        prev[v] = u;
        open.add(v);
      }
    }
  }
  final ordem = <int>[];
  for (var k = bestKey; k != 0; k = prev[k]!) {
    ordem.add(k % (n + 1) - 1);
  }
  return ordem.reversed.toList();
}

/// Localização atual, ou null se o GPS estiver desligado ou a permissão negada.
Future<LatLng?> posicaoAtual() async {
  if (!await Geolocator.isLocationServiceEnabled()) return null;
  var p = await Geolocator.checkPermission();
  if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
  if (p == LocationPermission.denied || p == LocationPermission.deniedForever) return null;
  final pos = await Geolocator.getCurrentPosition();
  return LatLng(pos.latitude, pos.longitude);
}
