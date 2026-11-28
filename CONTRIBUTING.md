# Fluxo de git

Modelo: **GitHub Flow + tags semânticas**. Uma única branch longa (`main`), sempre compilável; todo trabalho entra por branch curta + Pull Request; releases são geradas automaticamente a cada merge.

```
main ──●──────●──────────●────────●──▶
        \    /  \       /
  feat/x ●──●    fix/y ●          cada merge → pipeline calcula versão, cria tag + .dmg
```

## Branches

| Prefixo     | Uso                                   | Exemplo                     |
|-------------|---------------------------------------|-----------------------------|
| `feat/`     | funcionalidade nova                   | `feat/suporte-trackpad`     |
| `fix/`      | correção de bug                       | `fix/popup-some-cedo`       |
| `chore/`    | build, CI, dependências, refactor     | `chore/atualiza-runner`     |
| `docs/`     | só documentação                       | `docs/instalacao`           |

Regras:
- Nunca commitar direto na `main`; sempre via PR.
- O PR só entra com o check **CI** verde (compila o binário e o `.app`).
- Merge por **squash**, para a `main` ficar com um commit por mudança.
- Apague a branch depois do merge.

## Textos e traduções

Nunca escreva texto de interface direto no código. Adicione a chave em `Sources/BluePair/L10n.swift` (com o texto em inglês como `defaultValue`) e a tradução em `Resources/pt.lproj/Localizable.strings`. O CI roda `./scripts/check-l10n.sh` e falha se alguma tradução faltar.

## Commits

[Conventional Commits](https://www.conventionalcommits.org/pt-br/), mensagem em inglês ou português, no imperativo:

```
feat: add trackpad detection
fix: keep popup open while pairing
chore: bump macOS runner to 15
```

`feat` → sobe versão MINOR, `fix` → PATCH, `feat!`/`BREAKING CHANGE` → MAJOR.

## Dia a dia

```bash
git switch main && git pull
git switch -c feat/minha-mudanca
# ... código ...
./build.sh                      # confirma que compila
git commit -am "feat: minha mudança"
git push -u origin feat/minha-mudanca
gh pr create --fill
```

## Releases (automáticas)

Não é preciso criar tag na mão. A cada push/merge na `main`, o workflow **Release** (`.github/workflows/release.yml`):

1. lê os commits desde a última tag `vX.Y.Z` (`scripts/next-version.sh`) e decide a próxima versão:

   | Commits desde a última release            | Exemplo         | Versão         |
   |-------------------------------------------|-----------------|----------------|
   | algum `feat!:`, `fix!:` ou `BREAKING CHANGE` | `feat!: ...`  | 1.4.2 → **2.0.0** |
   | algum `feat:`                             | `feat: ...`     | 1.4.2 → **1.5.0** |
   | algum `fix:` ou `perf:`                   | `fix: ...`      | 1.4.2 → **1.4.3** |
   | só `chore`/`docs`/`ci`/`test`/`refactor`  | `docs: ...`     | sem release    |

2. grava a versão e o build number (`run_number`) no `Info.plist` do app gerado (o do repositório não muda),
3. gera `BluePair-X.Y.Z.dmg` e `BluePair-X.Y.Z.dmg.sha256`,
4. cria a tag `vX.Y.Z` e a GitHub Release com os arquivos e notas geradas a partir dos PRs.

Como o merge é **squash**, a mensagem do commit na `main` é o **título do PR**. Então o título do PR precisa seguir Conventional Commits (`feat: ...`, `fix: ...`), porque é ele que define a versão.

Para conferir localmente qual seria a próxima versão: `./scripts/next-version.sh` (sem saída = sem release).

Versão forçada (exceção): GitHub → **Actions → Release → Run workflow**, informando a versão (ex.: `1.2.0`).

Para instalar a versão gerada, siga [docs/INSTALL.md](docs/INSTALL.md).

### Assinatura

O app da pipeline é assinado **ad-hoc** (não há certificado Apple Developer no CI). Consequências:
- o macOS avisa "desenvolvedor não identificado" na primeira abertura (contorno em INSTALL.md);
- a cada atualização as permissões de Bluetooth/Acessibilidade podem precisar ser concedidas de novo.

Para remover isso, é preciso uma conta Apple Developer: importar o certificado *Developer ID Application* como secret no CI e adicionar notarização (`xcrun notarytool`). O `build.sh` já usa automaticamente qualquer identidade de assinatura encontrada no keychain.
