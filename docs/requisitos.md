# Requisitos do UniGo

Requisitos do MVP, conforme a seção 5.1 do [artigo](artigo/UniGo_Artigo.pdf). A coluna "Onde está" aponta os arquivos que implementam cada requisito; os comentários no código usam a mesma numeração.

## Requisitos funcionais

| ID | Requisito | Descrição | Onde está |
|----|-----------|-----------|-----------|
| RF01 | Cadastro de usuários | Cadastro de estudantes, com credenciais, dados pessoais e e-mail institucional. | `lib/auth_screens.dart`, `Api.register` em `lib/core.dart`, `dominioOk()` em `firestore.rules` |
| RF02 | Validar e-mail institucional | Verificar o e-mail institucional informado no cadastro, confirmando o vínculo universitário. | `lib/main.dart`, `dominiosInstitucionais` em `lib/utils.dart`, `logado()` em `firestore.rules` |
| RF03 | Autenticação de usuários | Entrar com as credenciais cadastradas e encerrar a sessão. | `Api.login` em `lib/core.dart`, `lib/main.dart` |
| RF04 | Recuperar senha | Recuperar ou redefinir a senha. | `lib/auth_screens.dart`, `lib/settings_screens.dart` |
| RF05 | Gerenciar perfil | Ver e editar o perfil: foto, interesses, personalidade e gênero. | `Api.saveProfile` e `Api.setPhoto` em `lib/core.dart`, `lib/settings_screens.dart` |
| RF06 | Solicitar carona | O passageiro solicita carona a motoristas disponíveis. | `Api.requestRide` em `lib/core.dart`, `lib/rides_screens.dart` |
| RF07 | Gerenciar solicitações | O passageiro acompanha e cancela suas solicitações. | `Api.cancel` em `lib/core.dart`, `lib/my_screens.dart` |
| RF08 | Visualizar perfil de usuário | Motorista e passageiro veem o perfil um do outro. | `lib/social_screens.dart` |
| RF09 | Ofertar carona | O motorista cadastra trajeto, horário, vagas, veículo e custo estimado. | `Api.offerRide` em `lib/core.dart`, `lib/rides_screens.dart` |
| RF10 | Buscar caronas | Pesquisar caronas por destino, data, horário e filtros. | `Api.openRides` em `lib/core.dart`, `lib/rides_screens.dart` |
| RF11 | Avaliar usuário | Avaliação mútua de 1 a 5 estrelas após a viagem. | `Api.rate` em `lib/core.dart`, `match /ratings` e `agregadoValido()` em `firestore.rules` |
| RF12 | Gerenciar carona | O motorista vê, aceita ou recusa solicitações. | `Api.answer` em `lib/core.dart`, `lib/my_screens.dart` |
| RF13 | Exibir mapa, localização e rotas | Mapa com a localização do usuário e da carona e cálculo das rotas (Google Maps). | `lib/map_screens.dart`, `lib/maps_service.dart` |
| RF14 | Acompanhar viagem | Ver as informações das caronas confirmadas. | `lib/my_screens.dart`, `lib/map_screens.dart` |
| RF15 | Otimizar rota da carona | Ordenar a coleta dos passageiros pelo menor trajeto (Dijkstra). | `ordemColeta()` em `lib/maps_service.dart` |
| RF16 | Sugerir ponto de encontro | Sugerir o ponto de encontro entre motorista e passageiro. | `suggestMeetingPoint()` em `lib/maps_service.dart` |
| RF17 | Notificar usuários | Avisos sobre as caronas na aba principal do app. | `Api.notify` em `lib/core.dart`, `lib/social_screens.dart` |
| RF18 | Comunicação por chat | Chat em tempo real entre motorista e passageiro após a carona ser aceita. | `Api.sendMessage` em `lib/core.dart`, `ChatScreen` em `lib/social_screens.dart` |
| RF19 | Denunciar usuário | Denunciar outro usuário para análise administrativa. | `Api.report` e `Api.setReportStatus` em `lib/core.dart`, `lib/social_screens.dart` |
| RF20 | Bloquear usuário | Bloquear outro usuário, impedindo as interações entre os dois. | `Api.block` em `lib/core.dart`, `bloqueio()` em `firestore.rules` |

## Requisitos não funcionais

| ID | Requisito | Descrição |
|----|-----------|-----------|
| RNF01 | Desempenho | Tempo de resposta de poucos segundos nas operações fundamentais. |
| RNF02 | Escalabilidade | Suportar mais usuários, principalmente nos horários de pico. |
| RNF03 | Privacidade | Coletar só os dados necessários, em conformidade com a LGPD. |
| RNF04 | Segurança | Proteger os dados com criptografia e autenticação segura. |
| RNF05 | Portabilidade | Funcionar em Android e iOS. |
| RNF06 | Confiabilidade | Manter a integridade dos dados das caronas. |
| RNF07 | Usabilidade | Interface simples, sem necessidade de conhecimento prévio. |
| RNF08 | Manutenibilidade | Código organizado, fácil de corrigir e ampliar. |
| RNF09 | Acessibilidade | Seguir as diretrizes WCAG. |
| RNF10 | Disponibilidade | Operar a maior parte do tempo, sobretudo nos horários de deslocamento. |
