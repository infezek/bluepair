# Instalar o BluePair no MacBook

Requisito: macOS 14 (Sonoma) ou mais novo, Apple Silicon ou Intel.

## Jeito fácil (1 comando)

Abra o **Terminal** e cole:

```bash
curl -fsSL https://raw.githubusercontent.com/infezek/bluepair/main/install.sh | bash
```

O script baixa a última release, confere o checksum, fecha o BluePair se estiver aberto, instala em `/Applications` e abre o app. Não aparece o aviso de "desenvolvedor não identificado". O mesmo comando serve para **atualizar**.

Versão específica: `curl -fsSL https://raw.githubusercontent.com/infezek/bluepair/main/install.sh | bash -s -- 1.0.0`

Depois, pule para o passo [4. Permissões](#4-permissões).

## Jeito manual (pelo .dmg)

## 1. Baixar

Na página **Releases** do repositório no GitHub, baixe o `BluePair-X.Y.Z.dmg` da versão mais recente.

Pelo terminal (com o [GitHub CLI](https://cli.github.com/) logado):

```bash
gh release download --repo infezek/bluepair --pattern 'BluePair-*.dmg*' --dir ~/Downloads
```

(Opcional) conferir a integridade:

```bash
cd ~/Downloads && shasum -a 256 -c BluePair-*.dmg.sha256
```

## 2. Instalar

1. Abra o `.dmg`.
2. Arraste **BluePair** para o atalho **Applications**.
3. Ejete o disco "BluePair X.Y.Z".

## 3. Abrir pela primeira vez (aviso de segurança)

O app não é notarizado pela Apple, então o macOS bloqueia a primeira abertura com
*"Não foi possível verificar se o BluePair está livre de malware"*. Escolha **uma** das opções:

**Pelos Ajustes**
1. Tente abrir o BluePair (vai aparecer o aviso; clique **OK/Concluído**).
2. Abra **Ajustes do Sistema → Privacidade e Segurança**.
3. Role até a seção *Segurança* e clique **Abrir Mesmo Assim** ao lado de "BluePair foi bloqueado".
4. Confirme com a senha / Touch ID e clique **Abrir**.

**Pelo Terminal**
```bash
xattr -dr com.apple.quarantine /Applications/BluePair.app
open /Applications/BluePair.app
```

Isso só é necessário uma vez por versão instalada.

## 4. Permissões

O BluePair vive na **barra de menus** (ícone de antena, sem ícone no Dock).

| Permissão      | Quando é pedida                                | Para quê                                              |
|----------------|------------------------------------------------|-------------------------------------------------------|
| Bluetooth      | Ao abrir pela primeira vez → clique **Permitir** | Procurar e conectar mouses/teclados                   |
| Acessibilidade | Menu → **Ativar conexão com 1 clique…**        | Clicar sozinho no alerta de pareamento do macOS       |

Para a Acessibilidade: **Ajustes do Sistema → Privacidade e Segurança → Acessibilidade**, ligue **BluePair**. Sem ela o app funciona, mas você precisa clicar "Conectar" no alerta do sistema manualmente.

Opcional: no menu, ligue **Abrir ao iniciar sessão** para ele iniciar com o Mac.

## 5. Atualizar

Rode de novo o comando do [jeito fácil](#jeito-fácil-1-comando), ou baixe o `.dmg` novo e repita os passos 2 e 3 (substitua quando o Finder perguntar). Antes, saia do app pelo menu → **Sair do BluePair**.

Como o app é assinado ad-hoc, a assinatura muda a cada versão e o macOS pode tratar como app novo:
- se o Bluetooth não funcionar, confira **Privacidade e Segurança → Bluetooth**;
- se o clique automático parar, em **Acessibilidade** remova o BluePair (botão **−**) e ative de novo pelo menu.

## 6. Desinstalar

```bash
pkill -x BluePair
rm -rf /Applications/BluePair.app
rm -f ~/Library/Logs/BluePair.log
defaults delete dev.local.bluepair 2>/dev/null
tccutil reset All dev.local.bluepair
```

Se ligou "Abrir ao iniciar sessão", desligue antes no menu (ou remova em **Ajustes → Geral → Itens de Início**).

## Instalar a partir do código (sem release)

```bash
git clone https://github.com/infezek/bluepair.git
cd bluepair
./build.sh --install
```

Requer Xcode Command Line Tools (`xcode-select --install`). Compilado localmente com um certificado Apple Development no keychain, o app fica assinado de forma estável e as permissões não se perdem entre builds.

## Problemas

- **Nenhum dispositivo aparece:** coloque o mouse/teclado em modo de pareamento e confira se o Bluetooth do Mac está ligado.
- **Logs:** `~/Library/Logs/BluePair.log` — abra com `open -a Console ~/Library/Logs/BluePair.log`.
