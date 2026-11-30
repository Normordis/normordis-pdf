#!/usr/bin/env bash
# ci-local.sh — reproduz localmente as validações de .github/workflows/
# (ci.yml e verapdf.yml) antes de enviar alterações para o GitHub.
#
# Os comandos repetem os passos dos workflows. Ao alterar um workflow,
# atualizar este script e scripts/powershell/ci-local.ps1 no mesmo commit.
#
# Limitações: não reproduz o job Windows nem o ambiente exato dos runners;
# a verificação final continua a ser a do CI.
#
# Respeita CARGO_TARGET_DIR (ver scripts/README.md, «Nota sobre target/»).
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
fast=false
skip_verapdf=false
offline=false
dry_run=false
install_hook=false
verapdf_bin="${VERAPDF:-}"

usage() {
  cat <<'EOF'
Uso: ci-local.sh [opções]

Executa localmente as validações dos workflows do GitHub Actions.

  --fast             só workflows, formatação, clippy, testes e MSRV
                     (sem publish dry-run nem veraPDF)
  --skip-verapdf     não executar a validação veraPDF
  --offline          não confirmar as referências das actions no GitHub
  --verapdf CAMINHO  executável veraPDF (por omissão: VERAPDF, PATH ou
                     ~/verapdf/verapdf)
  --dry-run          mostrar os comandos sem os executar
  --install-hook     instalar um hook Git pre-push que corre --fast
  -h, --help         mostrar esta ajuda

Código de saída: 0 se nenhum passo falhou (passos saltados não contam),
1 se algum passo falhou, 2 em caso de erro de utilização.
EOF
}

while (($#)); do
  case "$1" in
    --fast) fast=true ;;
    --skip-verapdf) skip_verapdf=true ;;
    --offline) offline=true ;;
    --dry-run) dry_run=true ;;
    --install-hook) install_hook=true ;;
    --verapdf)
      (($# >= 2)) || { printf 'Falta o caminho após --verapdf.\n' >&2; exit 2; }
      verapdf_bin=$2
      shift ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'Opção desconhecida: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

cd "$repo_root"

# ── Hook pre-push ────────────────────────────────────────────────────────────

if $install_hook; then
  hook_path="$(git rev-parse --git-path hooks)/pre-push"
  # shellcheck disable=SC2016  # $(...) é para expandir no hook, não aqui.
  hook_body='#!/usr/bin/env sh
# Instalado por scripts/bash/ci-local.sh --install-hook.
# Para enviar sem validar (desaconselhado): git push --no-verify
exec bash "$(git rev-parse --show-toplevel)/scripts/bash/ci-local.sh" --fast
'
  if [[ -e "$hook_path" ]]; then
    if [[ "$(cat -- "$hook_path")" == "${hook_body%$'\n'}" ]]; then
      printf 'O hook pre-push já está instalado: %s\n' "$hook_path"
      exit 0
    fi
    printf 'Já existe um hook pre-push diferente em %s; não foi alterado.\n' "$hook_path" >&2
    exit 1
  fi
  if $dry_run; then
    printf '[dry-run] escreveria %s\n' "$hook_path"
    exit 0
  fi
  printf '%s' "$hook_body" > "$hook_path"
  chmod +x -- "$hook_path"
  printf 'Hook pre-push instalado: %s\n' "$hook_path"
  exit 0
fi

# ── Registo de resultados ────────────────────────────────────────────────────

declare -a results=()
failed=false

record() { results+=("$1|$2|$3"); [[ "$2" == "FALHOU" ]] && failed=true; return 0; }

# Executa um passo; uma falha é registada e a execução continua, para que o
# resumo final mostre todos os problemas de uma vez.
run_step() {
  local name=$1; shift
  printf '\n>>> [%s] %s\n' "$name" "$*"
  if $dry_run; then
    record "$name" "DRY-RUN" ""
    return 0
  fi
  if "$@"; then
    record "$name" "OK" ""
  else
    record "$name" "FALHOU" "código $?"
  fi
}

skip_step() {
  printf '\n>>> [%s] saltado: %s\n' "$1" "$2"
  record "$1" "SALTADO" "$2"
}

command -v cargo >/dev/null 2>&1 || { printf 'O comando cargo é necessário.\n' >&2; exit 1; }
printf '>>> Toolchain por omissão: %s\n' "$(rustc --version)"

# ── 1. Workflows ─────────────────────────────────────────────────────────────

# Confirma que cada `uses: dono/repo@ref` aponta para um branch ou tag
# existente. O GitHub só resolve as actions no arranque do job; uma
# referência inexistente faz falhar todos os jobs em segundos.
check_action_refs() {
  local status=0 spec repo ref
  while read -r spec; do
    repo=${spec%%@*}; ref=${spec#*@}
    repo=$(cut -d/ -f1-2 <<<"$repo")
    if [[ "$ref" =~ ^[0-9a-f]{40}$ ]]; then
      printf '  %-45s SHA fixo, não verificado\n' "$spec"
    elif git ls-remote --exit-code "https://github.com/$repo" \
        "refs/heads/$ref" "refs/tags/$ref" >/dev/null 2>&1; then
      printf '  %-45s ok\n' "$spec"
    else
      printf '  %-45s NÃO EXISTE\n' "$spec" >&2
      status=1
    fi
  done < <(grep -hoE '^\s*(-\s*)?uses:\s*[^ #]+' .github/workflows/*.yml \
             | sed -E 's/.*uses:\s*//' | grep -vE '^(\./|docker://)' | sort -u)
  return $status
}

# O job MSRV tem de instalar exatamente o rust-version declarado.
rust_version="$(awk -F'"' '/^\[workspace\.package\]/{s=1; next} /^\[/{s=0} s && /^rust-version/{print $2; exit}' Cargo.toml)"

check_msrv_workflow() {
  if grep -qE "dtolnay/rust-toolchain@${rust_version//./\\.}\s*$" .github/workflows/ci.yml; then
    printf '  job MSRV usa a toolchain %s (rust-version do Cargo.toml)\n' "$rust_version"
  else
    printf '  ci.yml não instala a toolchain %s declarada em rust-version\n' "$rust_version" >&2
    return 1
  fi
}

if $offline; then
  skip_step "actions" "--offline"
else
  run_step "actions" check_action_refs
fi
run_step "msrv-workflow" check_msrv_workflow

if command -v actionlint >/dev/null 2>&1; then
  run_step "actionlint" actionlint
else
  skip_step "actionlint" "actionlint não está instalado"
fi

# ── 2. Lint (ci.yml / lint) ──────────────────────────────────────────────────

run_step "fmt" cargo fmt --all -- --check
run_step "clippy" cargo clippy --workspace --all-targets -- -D warnings

# ── 3. Testes (ci.yml / test) ────────────────────────────────────────────────

run_step "test" cargo test --workspace

# ── 4. MSRV (ci.yml / msrv) ──────────────────────────────────────────────────

# O rustup instala "1.88" como "1.88.0-<host>"; escolhe-se o patch mais alto
# instalado da série declarada, como faz dtolnay/rust-toolchain@1.88.
msrv_toolchain=""
if [[ -n "$rust_version" ]] && command -v rustup >/dev/null 2>&1; then
  msrv_toolchain="$(rustup toolchain list | awk '{print $1}' \
    | grep -E "^${rust_version//./\\.}(\.[0-9]+)?-" | sort -V | tail -n 1 || true)"
fi

if [[ -z "$rust_version" ]]; then
  record "msrv" "FALHOU" "rust-version não encontrado no Cargo.toml"
elif [[ -n "$msrv_toolchain" ]]; then
  run_step "msrv" cargo "+$msrv_toolchain" check -p normordis-pdf --all-features --locked
else
  skip_step "msrv" "toolchain $rust_version em falta (rustup toolchain install $rust_version)"
fi

# ── 5. Publish dry-run (ci.yml / publish-dry-run) ────────────────────────────

if $fast; then
  skip_step "publish" "--fast"
else
  # O CI parte de um checkout limpo; localmente as alterações por commitar
  # entram no pacote com --allow-dirty, o que fica assinalado no resumo.
  publish_args=(--dry-run)
  if [[ -n "$(git status --porcelain)" ]]; then
    publish_args+=(--allow-dirty)
    printf '\n>>> [publish] checkout com alterações: a usar --allow-dirty\n'
  fi
  run_step "publish" cargo publish "${publish_args[@]}"
fi

# ── 6. veraPDF (verapdf.yml) ─────────────────────────────────────────────────

resolve_verapdf() {
  if [[ -n "$verapdf_bin" ]]; then
    [[ -x "$verapdf_bin" ]] && return 0
    verapdf_bin="$(command -v "$verapdf_bin" 2>/dev/null)" && return 0
    return 1
  fi
  verapdf_bin="$(command -v verapdf 2>/dev/null)" && return 0
  [[ -x "$HOME/verapdf/verapdf" ]] && { verapdf_bin="$HOME/verapdf/verapdf"; return 0; }
  return 1
}

run_verapdf() {
  # Os exemplos escrevem em std::env::temp_dir(), que em Unix segue TMPDIR;
  # o spike krilla escreve sempre em /tmp.
  local tmp="${TMPDIR:-/tmp}"
  tmp="${tmp%/}"
  # O verify-pdf exige o ficheiro como primeiro argumento.
  verify() { "${CARGO_TARGET_DIR:-target}/debug/verify-pdf" "$1" --verapdf "$verapdf_bin" "${@:2}"; }
  "$verapdf_bin" --version &&
  cargo build --package verify-pdf &&
  cargo run --example 12_compliance &&
  cargo run --example 13_accessibility &&
  verify "$tmp/normordis_pdfa.pdf" --flavour 1b --pdfa-only &&
  verify "$tmp/normordis_pdfa2b.pdf" --flavour 2b --pdfa-only &&
  verify "$tmp/normordis_accessible.pdf" --ua-only &&
  cargo run --locked --manifest-path tools/spike-krilla/Cargo.toml &&
  verify /tmp/spike_krilla_a4f.pdf --flavour 4f --pdfa-only
}

if $fast; then
  skip_step "verapdf" "--fast"
elif $skip_verapdf; then
  skip_step "verapdf" "--skip-verapdf"
elif ! resolve_verapdf; then
  skip_step "verapdf" "veraPDF não encontrado (usar --verapdf CAMINHO)"
else
  run_step "verapdf" run_verapdf
fi

# ── Resumo ───────────────────────────────────────────────────────────────────

printf '\n=== Resumo ===\n'
for entry in "${results[@]}"; do
  IFS='|' read -r name state detail <<<"$entry"
  printf '  %-14s %-8s %s\n' "$name" "$state" "$detail"
done

if $failed; then
  printf '\nHá passos com falha: o CI no GitHub também deverá falhar.\n' >&2
  exit 1
fi
printf '\nNenhum passo falhou (os passos saltados não foram validados).\n'
