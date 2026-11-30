# Scripts

Auxiliares de compilação e publicação. Bash é a opção principal em Linux; o
equivalente PowerShell mantém a compatibilidade com Windows.

## Bash (Linux)

- `bash/build-release.sh` — compila a biblioteca e as ferramentas CLI em modo
  release.
- `bash/publish-crate.sh` — valida ou publica a crate no crates.io.

```bash
# Compilação release com cache fora do repositório
bash scripts/bash/build-release.sh \
  --cargo-target-dir /caminho/para/cache/normordis-pdf/linux-x86_64

# Cross-build Windows (requer target e linker Windows instalados)
bash scripts/bash/build-release.sh \
  --target x86_64-pc-windows-gnu \
  --cargo-target-dir /caminho/para/cache/normordis-pdf/windows-x86_64 \
  --out-dir dist/windows-x86_64

# Validar a publicação sem enviar nada
bash scripts/bash/publish-crate.sh --cargo-target-dir /caminho/para/cache/target

# Publicar, depois da validação e com credencial configurada por `cargo login`
bash scripts/bash/publish-crate.sh --publish --cargo-target-dir /caminho/para/cache/target
```

Cada build copia as CLI, a biblioteca C (`libnormordis_pdf.so`,
`normordis_pdf.dll` ou `libnormordis_pdf.dylib`) e `include/normordis_pdf.h`
para o diretório de saída. O sufixo é determinado pelo `--target`, não pelo
sistema onde o comando corre.

## PowerShell (Windows)

- `powershell/build-release.ps1`

```powershell
.\scripts\powershell\build-release.ps1 `
  -Target x86_64-pc-windows-msvc `
  -CargoTargetDir 'D:\BuildCache\normordis-pdf\windows-x86_64' `
  -OutDir 'dist\windows-x86_64'
```

## Validação local antes do push

`bash/ci-local.sh` e `powershell/ci-local.ps1` reproduzem localmente as
validações de `.github/workflows/ci.yml` e `verapdf.yml`:

1. referências das actions (`uses: dono/repo@ref`) existem no GitHub;
2. o job MSRV instala o `rust-version` declarado no `Cargo.toml`;
3. `actionlint`, se estiver instalado (saltado caso contrário);
4. `cargo fmt --check` e `cargo clippy -D warnings`;
5. `cargo test --workspace`;
6. MSRV: `cargo +<rust-version> check -p normordis-pdf --all-features --locked`,
   saltado se a toolchain não estiver instalada;
7. `cargo publish --dry-run` (com `--allow-dirty` se houver alterações);
8. veraPDF: exemplos 12 e 13 e spike krilla validados com `verify-pdf`,
   saltado se o veraPDF não for encontrado.

Todos os passos correm mesmo após uma falha; o resumo final indica o estado
de cada um. Sai com código 1 se algum falhou; passos saltados não contam.

```bash
bash scripts/bash/ci-local.sh                 # tudo
bash scripts/bash/ci-local.sh --fast          # sem publish nem veraPDF
bash scripts/bash/ci-local.sh --dry-run       # mostra os passos sem executar
bash scripts/bash/ci-local.sh --verapdf ~/verapdf/verapdf
bash scripts/bash/ci-local.sh --install-hook  # hook pre-push que corre --fast
```

```powershell
.\scripts\powershell\ci-local.ps1 -Fast
.\scripts\powershell\ci-local.ps1 -InstallHook
```

O hook pre-push é instalado em `.git/hooks/` (não versionado) e não substitui
um hook existente. Valida o working tree, não exatamente os commits enviados:
alterações por commitar entram na validação. Para enviar sem validar:
`git push --no-verify`.

Limitações:

- os comandos repetem os dos workflows; ao alterar um workflow, atualizar os
  dois scripts no mesmo commit;
- não reproduz o job Windows do CI a partir de Linux, nem o ambiente exato
  dos runners; a verificação final continua a ser a do CI;
- em Windows, o passo do spike krilla (PDF/A-4f) é saltado, porque o spike
  escreve sempre em `/tmp`;
- `--offline`/`-Offline` salta a verificação das referências das actions,
  que precisa de rede.

## Nota sobre `target/`

`target/` é um artefacto local da máquina onde ocorre a compilação, nunca parte
do repositório. Cada execução recebe a sua localização por `--cargo-target-dir`
(Bash) ou `-CargoTargetDir` (PowerShell). Isto evita colisões entre projetos e
mantém o checkout limpo. Se a opção for omitida, os scripts usam uma cache
local do projeto (`~/.cache/normordis-pdf/target` em Bash,
`%LOCALAPPDATA%\NORMORDIS\normordis-pdf\target` em PowerShell).

Para correr a suite sem ocupar `/tmp`, use também um temporário fora do
repositório:

```bash
TMPDIR=/caminho/para/cache/tmp \
cargo test --workspace --target-dir /caminho/para/cache/target
```
