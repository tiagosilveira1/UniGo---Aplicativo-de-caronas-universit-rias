/// Funções puras (sem Firebase nem Flutter), fáceis de testar.
library;

/// "2026-11-15" — formato guardado no Firestore para a data da carona.
String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "15/11" a partir de "2026-11-15" (vazio se a data não existir).
String fmtData(String? data) {
  final d = DateTime.tryParse(data ?? '');
  if (d == null) return '';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

/// "15/11 às 07:30". Em caronas antigas, sem data, devolve só o horário.
String quandoTxt(String? data, String saida) {
  final f = fmtData(data);
  return f.isEmpty ? saida : '$f às $saida';
}

/// Data e hora de saída. Nulo quando a carona não tem data (cadastrada antes do campo existir).
DateTime? inicioCarona(String? data, String saida) {
  final d = DateTime.tryParse(data ?? '');
  final p = saida.split(':');
  if (d == null || p.length != 2) return null;
  final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
  if (h == null || m == null) return null;
  return DateTime(d.year, d.month, d.day, h, m);
}

Set<String> _palavras(String s) =>
    RegExp(r'[\p{L}\p{N}]{3,}', unicode: true).allMatches(s.toLowerCase()).map((m) => m.group(0)!).toSet();

/// Verdadeiro se os dois textos têm ao menos uma palavra (3+ letras) em comum.
/// Usado nos filtros de interesses e personalidade.
bool temEmComum(String a, String b) => _palavras(a).intersection(_palavras(b)).isNotEmpty;

/// Domínios de e-mail institucional aceitos no cadastro, com o nome da faculdade.
/// Para incluir outra faculdade, acrescente aqui e em firestore.rules.
const dominiosInstitucionais = {
  'mackenzista.com.br': 'Mackenzie',
  'mackenzie.br': 'Mackenzie',
  'maua.br': 'Mauá',
  'unifesp.br': 'Unifesp',
  'fiap.com.br': 'FIAP',
  'unesp.br': 'Unesp',
  'usp.br': 'USP',
  'fei.edu.br': 'FEI',
};

final _emailUsuario = RegExp(r'^[\w.+-]+$');

/// Verdadeiro se o e-mail pertence a uma das faculdades aceitas (domínio exato).
bool emailInstitucional(String s) {
  final e = s.trim().toLowerCase();
  final i = e.lastIndexOf('@');
  if (i <= 0) return false;
  return _emailUsuario.hasMatch(e.substring(0, i)) && dominiosInstitucionais.containsKey(e.substring(i + 1));
}

/// Nome da faculdade do e-mail, ou nulo se o domínio não for aceito.
String? faculdadeDoEmail(String s) {
  if (!emailInstitucional(s)) return null;
  final e = s.trim().toLowerCase();
  return dominiosInstitucionais[e.substring(e.lastIndexOf('@') + 1)];
}

const msgEmailInstitucional = 'Use seu e-mail institucional (Mackenzie, USP, Mauá, Unifesp, FIAP, Unesp ou FEI).';
