# ci-local.ps1 — reproduz localmente as validações de .github/workflows/
# (ci.yml e verapdf.yml) antes de enviar alterações para o GitHub.
#
# Equivalente de scripts/bash/ci-local.sh. Os comandos repetem os passos dos
# workflows: ao alterar um workflow, atualizar os dois scripts no mesmo commit.
#
# Utilização:
#   .\scripts\powershell\ci-local.ps1 [-Fast] [-SkipVeraPdf] [-Offline]
#                                     [-VeraPdf <caminho>] [-DryRun]
#                                     [-InstallHook]
#
# Opções:
#   -Fast          só workflows, formatação, clippy, testes e MSRV
#                  (sem publish dry-run nem veraPDF)
#   -SkipVeraPdf   não executar a validação veraPDF
#   -Offline       não confirmar as referências das actions no GitHub
#   -VeraPdf       executável veraPDF (por omissão: $env:VERAPDF, PATH ou
#                  ~/verapdf/verapdf[.bat])
#   -DryRun        mostrar os comandos sem os executar
#   -InstallHook   instalar um hook Git pre-push que corre -Fast
#
# Código de saída: 0 se nenhum passo falhou (passos saltados não contam),
# 1 se algum passo falhou.
#
# Limitações: não reproduz o ambiente exato dos runners. Em Windows o passo
# do spike krilla (PDF/A-4f) é saltado, porque o spike escreve sempre em
# /tmp. A verificação final continua a ser a do CI.
#
# Respeita $env:CARGO_TARGET_DIR (ver scripts/README.md, «Nota sobre target/»).

param(
    [switch]$Fast,
    [switch]$SkipVeraPdf,
    [switch]$Offline,
    [string]$VeraPdf = $env:VERAPDF,
    [switch]$DryRun,
    [switch]$InstallHook
)

Set-StrictMode -Version Latest
# "Continue" e não "Stop": no Windows PowerShell 5.1, texto em stderr de um
# comando nativo (cargo escreve o progresso aí) seria tratado como erro. As
# falhas são detetadas pelo $LASTEXITCODE de cada comando.
$ErrorActionPreference = "Continue"

$Root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
Set-Location $Root

# O Windows PowerShell 5.1 não define $IsWindows.
$OnWindows = ($env:OS -eq "Windows_NT")

# ── Hook pre-push ────────────────────────────────────────────────────────────

if ($InstallHook) {
    $hooksDir = (& git rev-parse --git-path hooks).Trim()
    $hookPath = Join-Path $hooksDir "pre-push"
    # O Git executa os hooks com sh, também no Git for Windows.
    $hookBody = @'
#!/usr/bin/env sh
# Instalado por scripts/powershell/ci-local.ps1 -InstallHook.
# Para enviar sem validar (desaconselhado): git push --no-verify
root="$(git rev-parse --show-toplevel)"
if command -v pwsh >/dev/null 2>&1; then ps=pwsh; else ps=powershell.exe; fi
exec "$ps" -NoProfile -File "$root/scripts/powershell/ci-local.ps1" -Fast
'@ -replace "`r`n", "`n"
    if (Test-Path $hookPath) {
        $current = [System.IO.File]::ReadAllText((Resolve-Path $hookPath))
        if ($current -eq "$hookBody`n") {
            Write-Host "O hook pre-push já está instalado: $hookPath"
            exit 0
        }
        Write-Error "Já existe um hook pre-push diferente em ${hookPath}; não foi alterado." -ErrorAction Continue
        exit 1
    }
    if ($DryRun) {
        Write-Host "[dry-run] escreveria $hookPath"
        exit 0
    }
    # Fins de linha LF e sem BOM: o sh do Git não aceita CRLF nem BOM.
    [System.IO.File]::WriteAllText(
        (Join-Path (Resolve-Path $hooksDir) "pre-push"),
        "$hookBody`n",
        (New-Object System.Text.UTF8Encoding($false)))
    if (-not $OnWindows) { & chmod +x $hookPath }
    Write-Host "Hook pre-push instalado: $hookPath"
    exit 0
}

# ── Registo de resultados ────────────────────────────────────────────────────

$Results = New-Object System.Collections.Generic.List[object]
$script:Failed = $false

function Add-Result([string]$Name, [string]$State, [string]$Detail = "") {
    $Results.Add([pscustomobject]@{ Name = $Name; State = $State; Detail = $Detail })
    if ($State -eq "FALHOU") { $script:Failed = $true }
}

# Executa um comando nativo e lança exceção se o código de saída não for 0.
function Invoke-Native([string]$Exe, [string[]]$Arguments) {
    & $Exe @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Exe terminou com código $LASTEXITCODE" }
}

# Executa um passo; uma falha é registada e a execução continua, para que o
# resumo final mostre todos os problemas de uma vez.
function Invoke-Step([string]$Name, [string]$Display, [scriptblock]$Action) {
    Write-Host ""
    Write-Host ">>> [$Name] $Display" -ForegroundColor Cyan
    if ($DryRun) { Add-Result $Name "DRY-RUN"; return }
    try {
        & $Action
        Add-Result $Name "OK"
    } catch {
        Write-Host "  $($_.Exception.Message)" -ForegroundColor Red
        Add-Result $Name "FALHOU" $_.Exception.Message
    }
}

function Skip-Step([string]$Name, [string]$Reason) {
    Write-Host ""
    Write-Host ">>> [$Name] saltado: $Reason" -ForegroundColor Yellow
    Add-Result $Name "SALTADO" $Reason
}

if (-not (Get-Command cargo -ErrorAction SilentlyContinue)) {
    Write-Error "O comando cargo é necessário." -ErrorAction Continue
    exit 1
}
Write-Host ">>> Toolchain por omissão: $(& rustc --version)"

# ── 1. Workflows ─────────────────────────────────────────────────────────────

# Confirma que cada `uses: dono/repo@ref` aponta para um branch ou tag
# existente. O GitHub só resolve as actions no arranque do job; uma
# referência inexistente faz falhar todos os jobs em segundos.
function Test-ActionRefs {
    $specs = Get-ChildItem ".github/workflows" -Filter "*.yml" |
        Select-String -Pattern '^\s*(-\s*)?uses:\s*([^\s#]+)' |
        ForEach-Object { $_.Matches[0].Groups[2].Value } |
        Where-Object { $_ -notmatch '^(\./|docker://)' } |
        Sort-Object -Unique
    $missing = @()
    foreach ($spec in $specs) {
        $repo = (($spec -split '@')[0] -split '/')[0..1] -join '/'
        $ref = ($spec -split '@', 2)[1]
        if ($ref -match '^[0-9a-f]{40}$') {
            Write-Host ("  {0,-45} SHA fixo, não verificado" -f $spec)
            continue
        }
        & git ls-remote --exit-code "https://github.com/$repo" "refs/heads/$ref" "refs/tags/$ref" *> $null
        if ($LASTEXITCODE -eq 0) {
            Write-Host ("  {0,-45} ok" -f $spec)
        } else {
            Write-Host ("  {0,-45} NÃO EXISTE" -f $spec) -ForegroundColor Red
            $missing += $spec
        }
    }
    if ($missing.Count -gt 0) { throw "referências inexistentes: $($missing -join ', ')" }
}

# O job MSRV tem de instalar exatamente o rust-version declarado.
function Get-RustVersion {
    $inSection = $false
    foreach ($line in Get-Content "Cargo.toml") {
        if ($line -match '^\[workspace\.package\]') { $inSection = $true; continue }
        if ($line -match '^\[') { $inSection = $false }
        if ($inSection -and $line -match '^rust-version\s*=\s*"([^"]+)"') { return $Matches[1] }
    }
    return ""
}
$RustVersion = Get-RustVersion

function Test-MsrvWorkflow {
    $pattern = "dtolnay/rust-toolchain@$([regex]::Escape($RustVersion))\s*$"
    if (Select-String -Path ".github/workflows/ci.yml" -Pattern $pattern -Quiet) {
        Write-Host "  job MSRV usa a toolchain $RustVersion (rust-version do Cargo.toml)"
    } else {
        throw "ci.yml não instala a toolchain $RustVersion declarada em rust-version"
    }
}

if ($Offline) {
    Skip-Step "actions" "-Offline"
} else {
    Invoke-Step "actions" "Test-ActionRefs" { Test-ActionRefs }
}
Invoke-Step "msrv-workflow" "Test-MsrvWorkflow" { Test-MsrvWorkflow }

if (Get-Command actionlint -ErrorAction SilentlyContinue) {
    Invoke-Step "actionlint" "actionlint" { Invoke-Native "actionlint" @() }
} else {
    Skip-Step "actionlint" "actionlint não está instalado"
}

# ── 2. Lint (ci.yml / lint) ──────────────────────────────────────────────────

Invoke-Step "fmt" "cargo fmt --all -- --check" {
    Invoke-Native "cargo" @("fmt", "--all", "--", "--check")
}
Invoke-Step "clippy" "cargo clippy --workspace --all-targets -- -D warnings" {
    Invoke-Native "cargo" @("clippy", "--workspace", "--all-targets", "--", "-D", "warnings")
}

# ── 3. Testes (ci.yml / test) ────────────────────────────────────────────────

Invoke-Step "test" "cargo test --workspace" {
    Invoke-Native "cargo" @("test", "--workspace")
}

# ── 4. MSRV (ci.yml / msrv) ──────────────────────────────────────────────────

# O rustup instala "1.88" como "1.88.0-<host>"; escolhe-se o patch mais alto
# instalado da série declarada, como faz dtolnay/rust-toolchain@1.88.
$MsrvToolchain = ""
if ($RustVersion -ne "" -and (Get-Command rustup -ErrorAction SilentlyContinue)) {
    $prefix = "^$([regex]::Escape($RustVersion))(\.(\d+))?-"
    $MsrvToolchain = & rustup toolchain list |
        ForEach-Object { ($_ -split '\s+')[0] } |
        Where-Object { $_ -match $prefix } |
        Sort-Object { if ($_ -match $prefix -and $Matches[2]) { [int]$Matches[2] } else { -1 } } |
        Select-Object -Last 1
    if ($null -eq $MsrvToolchain) { $MsrvToolchain = "" }
}

if ($RustVersion -eq "") {
    Add-Result "msrv" "FALHOU" "rust-version não encontrado no Cargo.toml"
} elseif ($MsrvToolchain -ne "") {
    Invoke-Step "msrv" "cargo +$MsrvToolchain check -p normordis-pdf --all-features --locked" {
        Invoke-Native "cargo" @("+$MsrvToolchain", "check", "-p", "normordis-pdf", "--all-features", "--locked")
    }
} else {
    Skip-Step "msrv" "toolchain $RustVersion em falta (rustup toolchain install $RustVersion)"
}

# ── 5. Publish dry-run (ci.yml / publish-dry-run) ────────────────────────────

if ($Fast) {
    Skip-Step "publish" "-Fast"
} else {
    # O CI parte de um checkout limpo; localmente as alterações por commitar
    # entram no pacote com --allow-dirty, o que fica assinalado.
    $publishArgs = @("publish", "--dry-run")
    if (& git status --porcelain) {
        $publishArgs += "--allow-dirty"
        Write-Host ""
        Write-Host ">>> [publish] checkout com alterações: a usar --allow-dirty" -ForegroundColor Yellow
    }
    Invoke-Step "publish" "cargo $($publishArgs -join ' ')" { Invoke-Native "cargo" $publishArgs }
}

# ── 6. veraPDF (verapdf.yml) ─────────────────────────────────────────────────

function Resolve-VeraPdf {
    if ($VeraPdf) {
        $cmd = Get-Command $VeraPdf -ErrorAction SilentlyContinue
        if ($cmd) { return $cmd.Source }
        return ""
    }
    $cmd = Get-Command verapdf -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($candidate in @("verapdf.bat", "verapdf")) {
        $path = Join-Path (Join-Path $HOME "verapdf") $candidate
        if (Test-Path $path) { return $path }
    }
    return ""
}

function Invoke-VeraPdf([string]$Bin) {
    # Os exemplos escrevem em std::env::temp_dir(), equivalente a GetTempPath().
    $tmp = [System.IO.Path]::GetTempPath()
    $exe = if ($OnWindows) { "verify-pdf.exe" } else { "verify-pdf" }
    $targetDir = if ($env:CARGO_TARGET_DIR) { $env:CARGO_TARGET_DIR } else { "target" }
    $verify = Join-Path (Join-Path $targetDir "debug") $exe

    Invoke-Native $Bin @("--version")
    Invoke-Native "cargo" @("build", "--package", "verify-pdf")
    Invoke-Native "cargo" @("run", "--example", "12_compliance")
    Invoke-Native "cargo" @("run", "--example", "13_accessibility")
    # O verify-pdf exige o ficheiro como primeiro argumento.
    Invoke-Native $verify @((Join-Path $tmp "normordis_pdfa.pdf"), "--verapdf", $Bin, "--flavour", "1b", "--pdfa-only")
    Invoke-Native $verify @((Join-Path $tmp "normordis_pdfa2b.pdf"), "--verapdf", $Bin, "--flavour", "2b", "--pdfa-only")
    Invoke-Native $verify @((Join-Path $tmp "normordis_accessible.pdf"), "--verapdf", $Bin, "--ua-only")
    if ($OnWindows) {
        Write-Host "  spike krilla (PDF/A-4f) saltado em Windows: o spike escreve em /tmp" -ForegroundColor Yellow
    } else {
        Invoke-Native "cargo" @("run", "--locked", "--manifest-path", "tools/spike-krilla/Cargo.toml")
        Invoke-Native $verify @("/tmp/spike_krilla_a4f.pdf", "--verapdf", $Bin, "--flavour", "4f", "--pdfa-only")
    }
}

if ($Fast) {
    Skip-Step "verapdf" "-Fast"
} elseif ($SkipVeraPdf) {
    Skip-Step "verapdf" "-SkipVeraPdf"
} else {
    $VeraPdfBin = Resolve-VeraPdf
    if ($VeraPdfBin -eq "") {
        Skip-Step "verapdf" "veraPDF não encontrado (usar -VeraPdf <caminho>)"
    } else {
        Invoke-Step "verapdf" "validação veraPDF com $VeraPdfBin" { Invoke-VeraPdf $VeraPdfBin }
    }
}

# ── Resumo ───────────────────────────────────────────────────────────────────

Write-Host ""
Write-Host "=== Resumo ==="
foreach ($r in $Results) {
    Write-Host ("  {0,-14} {1,-8} {2}" -f $r.Name, $r.State, $r.Detail)
}

Write-Host ""
if ($script:Failed) {
    Write-Host "Há passos com falha: o CI no GitHub também deverá falhar." -ForegroundColor Red
    exit 1
}
Write-Host "Nenhum passo falhou (os passos saltados não foram validados)."
exit 0
