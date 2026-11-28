# Fluxo de git

Modelo: **GitHub Flow + tags semânticas**. Uma única branch longa (`main`), sempre compilável; todo trabalho entra por branch curta + Pull Request; releases saem de tags.

```
main ──●──────●──────────●────────●──▶
        \    /  \       /         │
  feat/x ●──●    fix/y ●          tag v1.1.0 → pipeline gera o .dmg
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

## Gerar uma release

Versão no formato `X.Y.Z` ([SemVer](https://semver.org/lang/pt-BR/)). A versão do app vem da tag; não precisa editar o `Info.plist`.

```bash
git switch main && git pull
git tag v1.1.0
git push origin v1.1.0
```

O workflow **Release** (`.github/workflows/release.yml`) então:
1. compila o app em um runner macOS,
2. grava a versão `1.1.0` e o build number (`run_number`) no `Info.plist` do app gerado,
3. gera `BluePair-1.1.0.dmg` e `BluePair-1.1.0.dmg.sha256`,
4. cria a GitHub Release `v1.1.0` com os dois arquivos e notas geradas a partir dos PRs.

Alternativa sem terminal: GitHub → **Actions → Release → Run workflow**, informando a versão (ex.: `1.1.0`); a tag é criada pela própria release.

Para instalar a versão gerada, siga [docs/INSTALL.md](docs/INSTALL.md).

### Assinatura

O app da pipeline é assinado **ad-hoc** (não há certificado Apple Developer no CI). Consequências:
- o macOS avisa "desenvolvedor não identificado" na primeira abertura (contorno em INSTALL.md);
- a cada atualização as permissões de Bluetooth/Acessibilidade podem precisar ser concedidas de novo.

Para remover isso, é preciso uma conta Apple Developer: importar o certificado *Developer ID Application* como secret no CI e adicionar notarização (`xcrun notarytool`). O `build.sh` já usa automaticamente qualquer identidade de assinatura encontrada no keychain.
