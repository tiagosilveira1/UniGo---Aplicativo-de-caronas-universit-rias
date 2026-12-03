import 'package:flutter_test/flutter_test.dart';
import 'package:unigo/utils.dart';

void main() {
  group('datas da carona (RF09, RF10, RF14)', () {
    test('ymd usa zero à esquerda', () {
      expect(ymd(DateTime(2026, 3, 5)), '2026-03-05');
    });

    test('fmtData devolve dd/MM e vazio para data inválida', () {
      expect(fmtData('2026-11-15'), '15/11');
      expect(fmtData(''), '');
      expect(fmtData(null), '');
    });

    test('quandoTxt junta data e horário; sem data mostra só o horário', () {
      expect(quandoTxt('2026-11-15', '07:30'), '15/11 às 07:30');
      expect(quandoTxt('', '07:30'), '07:30');
    });

    test('inicioCarona monta a data e hora de saída', () {
      expect(inicioCarona('2026-11-15', '07:30'), DateTime(2026, 11, 15, 7, 30));
    });

    test('inicioCarona é nulo para carona sem data ou horário inválido', () {
      expect(inicioCarona('', '07:30'), isNull);
      expect(inicioCarona(null, '07:30'), isNull);
      expect(inicioCarona('2026-11-15', 'abc'), isNull);
      expect(inicioCarona('2026-11-15', '07'), isNull);
    });
  });

  group('temEmComum (filtros de interesses e personalidade)', () {
    test('acha palavra em comum ignorando maiúsculas e acentos de caixa', () {
      expect(temEmComum('Futebol, música e games', 'gosto de MÚSICA'), isTrue);
    });

    test('sem palavra em comum devolve falso', () {
      expect(temEmComum('futebol', 'xadrez'), isFalse);
    });

    test('palavras muito curtas e textos vazios não contam', () {
      expect(temEmComum('eu e tu', 'eu e ele'), isFalse);
      expect(temEmComum('', 'música'), isFalse);
      expect(temEmComum('', ''), isFalse);
    });
  });

  group('e-mail institucional (RF01)', () {
    test('aceita as faculdades cadastradas', () {
      for (final e in [
        'aluno@mackenzista.com.br',
        'prof@mackenzie.br',
        '99.99999-9@maua.br',
        'aluno@unifesp.br',
        'rm12345@fiap.com.br',
        'aluno@unesp.br',
        'aluno@usp.br',
        'unifaluno@fei.edu.br',
        '  Aluno@USP.br  ',
      ]) {
        expect(emailInstitucional(e), isTrue, reason: e);
      }
    });

    test('recusa outros domínios e e-mails malformados', () {
      for (final e in ['aluno@gmail.com', 'aluno@usp.br.com', 'aluno@fakeusp.br', '@usp.br', 'aluno usp@usp.br', 'aluno@@usp.br', '']) {
        expect(emailInstitucional(e), isFalse, reason: e);
      }
    });

    test('identifica a faculdade pelo domínio', () {
      expect(faculdadeDoEmail('a@maua.br'), 'Mauá');
      expect(faculdadeDoEmail('a@fiap.com.br'), 'FIAP');
      expect(faculdadeDoEmail('a@mackenzista.com.br'), 'Mackenzie');
      expect(faculdadeDoEmail('a@fei.edu.br'), 'FEI');
      expect(faculdadeDoEmail('a@gmail.com'), isNull);
    });
  });
}
