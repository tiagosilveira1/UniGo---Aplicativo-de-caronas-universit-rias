import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:unigo/maps_service.dart';
import 'package:unigo/utils.dart';

/// Soma da distância origem → coletas (na ordem dada) → destino.
double _total(LatLng o, List<LatLng> c, List<int> ordem, LatLng d) {
  var pos = o, soma = 0.0;
  for (final i in ordem) {
    soma += distM(pos, c[i]);
    pos = c[i];
  }
  return soma + distM(pos, d);
}

/// Força bruta: menor distância total entre todas as permutações.
double _melhorForcaBruta(LatLng o, List<LatLng> c, LatLng d) {
  var melhor = double.infinity;
  void perm(List<int> atual, Set<int> usados) {
    if (atual.length == c.length) {
      melhor = math.min(melhor, _total(o, c, atual, d));
      return;
    }
    for (var i = 0; i < c.length; i++) {
      if (usados.contains(i)) continue;
      perm([...atual, i], {...usados, i});
    }
  }

  perm([], {});
  return melhor;
}

void main() {
  group('distM (Haversine)', () {
    test('pontos iguais têm distância zero', () {
      expect(distM(kMackenzie, kMackenzie), 0);
    });

    test('1 grau de latitude vale cerca de 111 km', () {
      expect(distM(const LatLng(0, 0), const LatLng(1, 0)), closeTo(111195, 300));
    });

    test('é simétrica', () {
      expect(distM(kMackenzie, kSaoPaulo), closeTo(distM(kSaoPaulo, kMackenzie), 1e-6));
    });
  });

  group('decodePolyline', () {
    test('exemplo da documentação do Google', () {
      final p = decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@');
      expect(p.length, 3);
      expect(p[0].latitude, closeTo(38.5, 1e-5));
      expect(p[0].longitude, closeTo(-120.2, 1e-5));
      expect(p[1].latitude, closeTo(40.7, 1e-5));
      expect(p[1].longitude, closeTo(-120.95, 1e-5));
      expect(p[2].latitude, closeTo(43.252, 1e-5));
      expect(p[2].longitude, closeTo(-126.453, 1e-5));
    });

    test('texto vazio devolve lista vazia', () {
      expect(decodePolyline(''), isEmpty);
    });
  });

  group('suggestMeetingPoint (RF16)', () {
    final rota = [
      const LatLng(-23.50, -46.60),
      const LatLng(-23.51, -46.61),
      const LatLng(-23.52, -46.62),
    ];

    test('escolhe o ponto da rota mais próximo do passageiro', () {
      final m = suggestMeetingPoint(const LatLng(-23.5101, -46.6101), rota);
      expect(m.point, rota[1]);
      expect(m.walkMeters, lessThan(30));
    });

    test('se o passageiro está na rota, a caminhada é zero', () {
      final m = suggestMeetingPoint(rota[2], rota);
      expect(m.point, rota[2]);
      expect(m.walkMeters, 0);
    });
  });

  group('ordemColeta (RF15, Dijkstra)', () {
    const origem = LatLng(0, 0), destino = LatLng(0, 0.05);

    test('sem passageiros e com um passageiro', () {
      expect(ordemColeta(origem, [], destino), isEmpty);
      expect(ordemColeta(origem, [const LatLng(0, 0.01)], destino), [0]);
    });

    test('pontos em linha reta são visitados do mais perto ao mais longe', () {
      final c = [const LatLng(0, 0.03), const LatLng(0, 0.01), const LatLng(0, 0.02)];
      expect(ordemColeta(origem, c, destino), [1, 2, 0]);
    });

    test('devolve uma permutação com todos os passageiros', () {
      final c = [const LatLng(0.01, 0.01), const LatLng(-0.01, 0.02), const LatLng(0.02, 0.03), const LatLng(0, 0.04)];
      final ordem = ordemColeta(origem, c, destino);
      expect(ordem.toSet(), {0, 1, 2, 3});
      expect(ordem.length, 4);
    });

    test('bate com a força bruta em casos aleatórios', () {
      final rnd = math.Random(42);
      for (var t = 0; t < 20; t++) {
        LatLng p() => LatLng(-23.5 + rnd.nextDouble() * .1, -46.7 + rnd.nextDouble() * .1);
        final o = p(), d = p();
        final c = [for (var i = 0; i < 2 + rnd.nextInt(4); i++) p()];
        final ordem = ordemColeta(o, c, d);
        expect(_total(o, c, ordem, d), closeTo(_melhorForcaBruta(o, c, d), 1e-6));
      }
    });
  });

  group('campi de destino', () {
    test('toda faculdade aceita no cadastro tem um campus de destino', () {
      for (final f in dominiosInstitucionais.values.toSet()) {
        expect(campi.where((c) => c.nome == f), hasLength(1), reason: f);
      }
    });

    test('carona antiga, sem destino, vai para o Mackenzie', () {
      expect(campusPorNome(null).ponto, kMackenzie);
      expect(campusPorNome('xyz').nome, 'Mackenzie');
      expect(campusPorNome('USP').local, 'Butantã');
    });

    test('todos os campi ficam na Grande São Paulo', () {
      for (final c in campi) {
        expect(distM(kSaoPaulo, c.ponto), lessThan(30000), reason: c.nome);
      }
    });
  });
}
