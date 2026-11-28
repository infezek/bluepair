# BluePair

App de barra de menus para macOS que encontra mouses e teclados Bluetooth por perto e pareia com um clique.

## Instalar

```bash
curl -fsSL https://raw.githubusercontent.com/infezek/bluepair/main/install.sh | bash
```

- **Guia completo de instalação:** [docs/INSTALL.md](docs/INSTALL.md)
- **Fluxo de git e releases:** [CONTRIBUTING.md](CONTRIBUTING.md)

## Requisitos

- macOS 14 (Sonoma) ou mais novo
- Para compilar: Xcode Command Line Tools (Swift 5.10+)

## Compilar localmente

```bash
./build.sh            # gera build/stage.noindex/BluePair.app
./build.sh --install  # compila, copia para /Applications e abre
./make-dmg.sh         # gera build/BluePair-<versão>.dmg + .sha256
```

## Estrutura

```
Sources/BluePair/   código Swift (SwiftUI, CoreBluetooth, IOBluetooth)
Resources/          Info.plist e ícone
scripts/            next-version.sh (calcula a próxima versão pelos commits)
Icon/               fonte do ícone e script que gera o .icns
.github/workflows/  CI (build em todo PR) e Release (versão + .dmg automáticos a cada merge na main)
```

Logs de execução: `~/Library/Logs/BluePair.log`.
