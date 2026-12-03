# UniGo

Aplicativo de caronas restrito a estudantes universitários, desenvolvido em Flutter com Firebase e Google Maps como Trabalho de Conclusão de Curso em Ciência da Computação na Faculdade de Computação e Informática (FCI) da Universidade Presbiteriana Mackenzie, em 2026.

**Autores:** Eduardo Takashi Missaka, Tiago Silveira Lopes e Solange Duarte Palma S. Barros

📄 [Artigo completo (PDF)](docs/artigo/UniGo_Artigo.pdf) · 📋 [Requisitos](docs/requisitos.md) · 📱 APK na aba [Releases](../../releases)

<p align="center"><img src="docs/imagens/tela-busca.jpg" width="280" alt="Tela de busca de caronas do UniGo"></p>

## Sobre

O UniGo conecta motoristas e passageiros da comunidade acadêmica. Só entra quem tem e-mail institucional verificado. Os requisitos foram definidos a partir de um questionário respondido por 273 estudantes, descrito no artigo.

O app cobre os 20 requisitos funcionais do MVP ([lista completa](docs/requisitos.md)):

- **Conta e perfil (RF01–RF05):** cadastro com e-mail institucional, login, recuperação de senha e perfil com foto, interesses, personalidade e gênero.
- **Caronas (RF06–RF12):** oferta, busca com filtros (região, data, horário, nota, gênero, interesses e personalidade), solicitação, aceite ou recusa, cancelamento e avaliação mútua de 1 a 5 estrelas.
- **Mapas e rotas (RF13–RF16):** mapa com localização, cálculo de rotas, ordem de coleta dos passageiros por Dijkstra e sugestão de ponto de encontro.
- **Comunicação e segurança (RF17–RF20):** avisos dentro do app, chat em tempo real, denúncia com análise administrativa e bloqueio de usuários.

E-mails aceitos: Mackenzie (`@mackenzista.com.br`, `@mackenzie.br`), Mauá (`@maua.br`), Unifesp (`@unifesp.br`), FIAP (`@fiap.com.br`), Unesp (`@unesp.br`), USP (`@usp.br`) e FEI (`@fei.edu.br`). A lista fica em `dominiosInstitucionais` (`lib/utils.dart`) e é repetida em `dominioOk()` (`firestore.rules`).

## Tecnologias

- **Flutter** (Dart 3.3+), Android e iOS
- **Firebase Authentication** (e-mail e senha, com verificação)
- **Cloud Firestore** (dados em tempo real e regras de segurança)
- **Google Maps Platform:** Maps SDK for Android/iOS e Routes API

## Estrutura

```
lib/
├── main.dart             entrada do app e controle de sessão
├── core.dart             acesso ao Firebase (classe Api) e modelos
├── auth_screens.dart     cadastro, login e recuperação de senha
├── rides_screens.dart    busca, oferta e solicitação de caronas
├── my_screens.dart       minhas caronas, solicitações recebidas e avaliação
├── map_screens.dart      mapa, rota e ponto de encontro
├── maps_service.dart     Routes API, Dijkstra e ponto de encontro
├── social_screens.dart   perfil de outros usuários, chat, avisos, denúncia e bloqueio
├── settings_screens.dart ajustes, conta e painel administrativo
└── utils.dart            datas e validação de e-mail institucional
test/                     testes de datas, e-mail, rotas e Dijkstra
docs/                     artigo, requisitos e diagramas
firestore.rules           regras de segurança do Firestore
```

## Como rodar

Pré-requisitos: [Flutter](https://docs.flutter.dev/get-started/install), [Firebase CLI](https://firebase.google.com/docs/cli) e uma conta no Google Cloud com faturamento ativo (exigido pela Google Maps Platform).

1. **Dependências**
   ```
   flutter pub get
   ```
2. **Firebase.** Crie um projeto no [console do Firebase](https://console.firebase.google.com) e ative Authentication (e-mail/senha) e Cloud Firestore. Depois:
   ```
   dart pub global activate flutterfire_cli
   flutterfire configure          # gera lib/firebase_options.dart
   firebase use --add             # gera .firebaserc com o id do projeto
   firebase deploy --only firestore
   ```
   O último comando publica `firestore.rules` e `firestore.indexes.json`.
3. **Google Maps.** No Google Cloud (pode ser o mesmo projeto do Firebase), ative Maps SDK for Android, Maps SDK for iOS e Routes API, e crie uma chave de API. A chave não fica no repositório:
   - **Android:** acrescente ao arquivo `android/local.properties`
     ```
     MAPS_API_KEY=sua_chave
     ```
   - **iOS:** copie `ios/Flutter/Secrets.xcconfig.example` para `ios/Flutter/Secrets.xcconfig` e coloque a chave.
4. **Executar.** A Routes API recebe a chave também pelo Dart:
   ```
   flutter run --dart-define=MAPS_API_KEY=sua_chave
   ```

Restrinja a chave no Google Cloud às APIs acima e ao app (pacote `br.mackenzie.unigo` com SHA-1 no Android, bundle ID no iOS).

**Administrador:** para analisar denúncias, marque `admin: true` no documento `users/{uid}` da pessoa, pelo console do Firebase. As regras impedem que alguém se torne administrador pelo app.

## Testes

```
flutter test
```

Os testes cobrem as datas das caronas, a validação do e-mail institucional, a sugestão de ponto de encontro e a ordem de coleta por Dijkstra (conferida contra força bruta).

## Firestore

| Coleção | Conteúdo |
|---------|----------|
| `users/{uid}` | perfil, reputação (`somaNotas`, `totalAvaliacoes`, `notaMedia`) e `admin` |
| `users/{uid}/privado/{id}` | dados pessoais visíveis só ao dono |
| `rides/{id}` | oferta de carona, vagas, status e cópia da nota do motorista |
| `requests/{id}` | pedido de carona, status e ponto de encontro |
| `requests/{id}/messages/{id}` | chat da carona aceita (RF18) |
| `ratings/{pedidoId_quemAvalia}` | avaliação de 1 a 5, uma por pessoa por pedido (RF11) |
| `notifications/{id}` | avisos para um usuário (RF17) |
| `reports/{id}` | denúncias, lidas só por administradores (RF19) |
| `blocks/{quemBloqueia_quemFoiBloqueado}` | bloqueios (RF20) |

Principais garantias de `firestore.rules`:

- Toda operação exige e-mail verificado de um domínio institucional (a única exceção é criar o próprio perfil no cadastro, que ainda exige o domínio).
- A reputação só muda junto com uma avaliação válida, feita por quem participou do pedido, e a média é conferida contra a soma das notas.
- Cada lado do pedido só faz as transições de status que lhe cabem; o passageiro só devolve a própria vaga ao cancelar um pedido aceito.
- Chat só entre os dois participantes de uma carona aceita; bloqueio impede pedidos, aceite, mensagens e avisos entre os dois usuários.

## Limitações

- Avisos e cálculo da reputação são feitos pelo app, com as regras validando o resultado. Em produção, o ideal é movê-los para Cloud Functions e usar FCM para notificações push.
- A chave da Routes API fica no app. Em produção, a chamada deveria passar por um backend.
- O Dijkstra usa distância em linha reta (Haversine); pesos por tempo de viagem exigiriam uma matriz de rotas.
- A foto de perfil fica em Base64 no Firestore (reduzida a 320 px), sem Firebase Storage.
- Os testes funcionais foram feitos pela equipe em aparelhos Android, sem validação com estudantes externos.
