# BluePair

[English](README.md) · **Português**

App de barra de menus para macOS que percebe mouses e teclados Bluetooth em modo de pareamento por perto e pareia com **um clique**. É como o *Swift Pair* do Windows, só que no Mac.

Sem o BluePair, parear um mouse ou teclado novo no macOS exige abrir **Ajustes do Sistema → Bluetooth**, esperar o dispositivo aparecer, clicar **Conectar** e confirmar um alerta do sistema. Com o BluePair, você coloca o dispositivo em modo de pareamento e um pequeno aviso aparece no canto da tela: clique **Conectar** e pronto.

[![CI](https://github.com/infezek/bluepair/actions/workflows/ci.yml/badge.svg)](https://github.com/infezek/bluepair/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/infezek/bluepair)](https://github.com/infezek/bluepair/releases/latest)

---

## Instalar

**Requisitos:** macOS 14 (Sonoma) ou mais novo, Apple Silicon ou Intel.

### Jeito fácil (1 comando)

Abra o **Terminal** e cole:

```bash
curl -fsSL https://raw.githubusercontent.com/infezek/bluepair/main/install.sh | bash
```

O script:
1. baixa a última release do GitHub,
2. confere o checksum SHA-256,
3. fecha o BluePair se estiver aberto,
4. instala em `/Applications/BluePair.app` e abre o app.

Para **atualizar**, rode o mesmo comando de novo. Para instalar uma versão específica: `... | bash -s -- 1.0.0`.

### Jeito manual (.dmg)

1. Baixe o `BluePair-X.Y.Z.dmg` da [última release](https://github.com/infezek/bluepair/releases/latest).
2. Abra o arquivo e arraste o **BluePair** para **Applications**.
3. Na primeira abertura, o macOS diz que *não consegue verificar o desenvolvedor* (o app não é notarizado). Vá em **Ajustes do Sistema → Privacidade e Segurança** e clique **Abrir Mesmo Assim**, ou rode:
   ```bash
   xattr -dr com.apple.quarantine /Applications/BluePair.app
   ```

O jeito fácil dispensa o passo 3, porque arquivos baixados pelo `curl` não ficam em quarentena.

Guia passo a passo com mais detalhes: [docs/INSTALL.md](docs/INSTALL.md).

### Depois de instalar: permissões

O BluePair fica na **barra de menus** (ícone de antena, sem ícone no Dock).

| Permissão      | Quando é pedida                                  | Para quê                                          |
|----------------|--------------------------------------------------|---------------------------------------------------|
| Bluetooth      | Na primeira abertura → clique **Permitir**       | Procurar e conectar mouses/teclados               |
| Acessibilidade | Menu → **Ativar conexão com 1 clique…**          | Aceitar sozinho o alerta de pareamento do macOS   |

A Acessibilidade é opcional. Sem ela o BluePair funciona, mas você mesmo clica no alerta de pareamento do sistema.

Ligue **Abrir ao iniciar sessão** no menu para o BluePair iniciar junto com o Mac.

---

## Como usar

1. Coloque o mouse ou teclado em **modo de pareamento** (normalmente segurando o botão de Bluetooth/pareamento até o LED piscar).
2. Um aviso aparece no canto da tela com o nome, o tipo e o sinal do dispositivo.
3. Clique **Conectar**.
   - **Mouse:** pronto.
   - **Teclado:** digite no teclado o código mostrado no aviso e aperte **Enter**.
4. Se não quiser aquele dispositivo: **Ignorar por 10 minutos** ou **Nunca mostrar para este**.

### Opções do menu

| Opção                          | O que faz                                                                |
|--------------------------------|--------------------------------------------------------------------------|
| Procurar dispositivos          | Liga/desliga a busca                                                     |
| Vistos agora                   | Dispositivos vistos recentemente; clique para conectar mesmo se ignorado |
| Alcance                        | Quão perto o dispositivo precisa estar para o aviso aparecer: bem perto (-60 dBm), normal (-70), longe (-85) |
| Posição do aviso               | Canto da tela onde o aviso aparece                                       |
| Ativar conexão com 1 clique…   | Libera a Acessibilidade para o alerta do sistema ser aceito sozinho     |
| Incluir Bluetooth clássico     | Procura também dispositivos Bluetooth antigos (não BLE)                  |
| Abrir ao iniciar sessão        | Abre o app junto com o Mac                                               |
| Mostrar aviso de teste         | Mostra um aviso de exemplo                                               |
| Limpar dispositivos ignorados  | Esquece as escolhas de "nunca mostrar"                                   |

---

## Como funciona

- **BLE (Bluetooth Low Energy):** o CoreBluetooth procura anúncios com o serviço HID (`0x1812`) ou beacons do Microsoft Swift Pair. Dispositivos que o sistema já tem conectados são ignorados. Para parear, o BluePair conecta e lê características, o que faz o macOS registrar o dispositivo como HID do sistema. Durante o pareamento, ele registra temporariamente um agente de pareamento que aceita **apenas** o dispositivo em que você clicou.
- **Bluetooth clássico (opcional):** o IOBluetooth faz buscas periódicas por periféricos da classe teclado/mouse e pareia via `IOBluetoothDevicePair`. As buscas são espaçadas porque disputam rapidamente com o áudio Bluetooth.
- **1 clique:** no pareamento BLE, o macOS mostra um alerta próprio que apps de terceiros não conseguem responder via código. Com a Acessibilidade liberada, o BluePair aperta o botão de aceitar desse alerta. Isso só acontece numa janela curta logo depois de você clicar **Conectar**, e só se o alerta parecer de pareamento Bluetooth.
- **Aviso:** painel flutuante que não rouba o foco do que você está digitando. Ele fecha sozinho se o dispositivo para de anunciar.

Logs: `~/Library/Logs/BluePair.log`.

### Idiomas

O app segue o idioma do macOS (**Ajustes do Sistema → Geral → Idioma e Região**). Disponíveis: **inglês** (padrão) e **português**. Qualquer outro idioma do sistema usa o inglês.

Para adicionar um idioma, por exemplo espanhol:
1. Copie `Resources/pt.lproj/` para `Resources/es.lproj/` e traduza os valores (mantenha as chaves e os marcadores `%d`/`%@`).
2. Adicione `es` em `CFBundleLocalizations` no `Resources/Info.plist`.
3. Rode `./scripts/check-l10n.sh`. Ele falha se faltar chave, sobrar chave antiga ou um marcador não bater. O CI roda a mesma verificação.

Textos novos entram no `Sources/BluePair/L10n.swift` (chave + padrão em inglês) e depois em todos os `*.lproj/Localizable.strings`, exceto o inglês.

> O BluePair usa APIs privadas do CoreBluetooth (o agente de pareamento), que a Apple pode mudar numa versão futura do macOS. Esse é um dos motivos de ele ser distribuído fora da App Store.

---

## Compilar a partir do código

Requer Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/infezek/bluepair.git
cd bluepair
./build.sh            # gera build/stage.noindex/BluePair.app
./build.sh --install  # compila, copia para /Applications e abre
./make-dmg.sh         # gera build/BluePair-<versão>.dmg + .sha256
```

Se houver um certificado *Apple Development* ou *Developer ID* no keychain, o `build.sh` assina com ele. Com assinatura estável, as permissões de Bluetooth e Acessibilidade se mantêm entre builds. Sem certificado, assina ad-hoc.

### Estrutura

```
Sources/BluePair/
  BluePairApp.swift     UI da barra de menus (SwiftUI MenuBarExtra)
  AppModel.swift        cola: scanners, filtros (alcance/ignorar), fluxo do aviso, ajustes
  BLEScanner.swift      busca e pareamento BLE (CoreBluetooth)
  ClassicScanner.swift  busca e pareamento Bluetooth clássico (IOBluetooth)
  AlertAccepter.swift   aceita o alerta de pareamento do sistema (API de Acessibilidade) + log
  Popup.swift           aviso flutuante no canto da tela
  Device.swift          modelo do dispositivo e detecção do tipo
  L10n.swift            todos os textos da interface (chaves + padrão em inglês)
Resources/              Info.plist, AppIcon.icns, traduções <idioma>.lproj
Icon/                   fonte do ícone + script gerador
scripts/                next-version.sh (versão semântica a partir dos commits), check-l10n.sh (verificação das traduções)
install.sh              instalador/atualizador de 1 comando
.github/workflows/      CI e releases automáticas
```

---

## Releases

As releases são totalmente automáticas. A cada merge na `main`, a pipeline lê os [Conventional Commits](https://www.conventionalcommits.org/pt-br/) desde a última tag e escolhe a próxima versão:

| Commits desde a última release      | Resultado        |
|-------------------------------------|------------------|
| `feat!:` / `BREAKING CHANGE`        | major (2.0.0)    |
| `feat:`                             | minor (1.1.0)    |
| `fix:` / `perf:`                    | patch (1.0.1)    |
| só `chore`/`docs`/`ci`/`refactor`   | sem release      |

Depois ela grava a versão no app, gera o `.dmg` e o checksum, cria a tag `vX.Y.Z` e publica a GitHub Release. Regras de branches e commits em [CONTRIBUTING.md](CONTRIBUTING.md).

---

## Desinstalar

```bash
pkill -x BluePair
rm -rf /Applications/BluePair.app ~/Library/Logs/BluePair.log
defaults delete dev.local.bluepair 2>/dev/null
tccutil reset All dev.local.bluepair
```

Se ligou "Abrir ao iniciar sessão", desligue antes no menu (ou remova em **Ajustes do Sistema → Geral → Itens de Início**).

## Problemas comuns

- **Nenhum dispositivo aparece:** confira se o dispositivo está em modo de pareamento e se o Bluetooth do Mac está ligado. Tente **Alcance → Longe**. Para dispositivos antigos, ligue **Incluir Bluetooth clássico**.
- **Parou de funcionar depois de atualizar:** as releases são assinadas ad-hoc, então o macOS pode tratar cada versão como um app novo. Reative o BluePair em **Privacidade e Segurança → Bluetooth** e **Acessibilidade**. Na Acessibilidade, remova com **−** e ative de novo pelo menu.
- **Logs:** `open -a Console ~/Library/Logs/BluePair.log`
