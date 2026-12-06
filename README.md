# iCarPlay+ — 0.0.1 (prova de conceito)

Protótipo SwiftUI para uso com veículo estacionado, sem anúncios, assinaturas ou limite comercial.

- IPTV: importação M3U por URL/arquivo, busca e AVPlayer.
- Navegador WKWebView.
- Seletor AirPlay para testar receptores de vídeo compatíveis.
- Espelhamento: instruções para usar o recurso de sistema, ainda sem captura própria.

Não contém entitlement CarPlay nem interface nativa CarPlay. A reprodução depende de receptor compatível e de autorização do sistema. A compatibilidade no iPhone/central e a assinatura gratuita pelo SideStore ainda precisam ser testadas. Xtream Codes, EPG e ReplayKit ainda não implementados. Use HTTPS e conteúdo autorizado. Não contorna restrições de movimento ou de assinatura.

## Build
Em Actions > Build unsigned IPA, execute o workflow ou faça push em main. Após sucesso, baixe o artifact e descompacte o IPA para assinar pelo SideStore. O IPA é unsigned; requer assinatura válida. A build e testes de dispositivo são etapas distintas.
