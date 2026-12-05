# Instala o manual-claude no Claude Code (Windows / PowerShell 5.1+)
# Uso:  powershell -ExecutionPolicy Bypass -File .\install.ps1 [-SemSettings] [-ClaudeDir <pasta>]
#
# O que faz:
#   1. Copia MANUAL.md e templates para ~/.claude/manual-claude/
#   2. Copia os comandos para ~/.claude/commands/ e o agente para ~/.claude/agents/
#   3. Adiciona "@~/.claude/manual-claude/MANUAL.md" ao ~/.claude/CLAUDE.md (sem apagar nada)
#   4. Ajusta ~/.claude/settings.json: desliga atribuicao do Claude em commits/PRs e
#      faz o Claude Code sempre pedir permissao para git commit e git push
# Tudo que for alterado ganha backup em ~/.claude/manual-claude-backups/<data>/

param(
    [switch]$SemSettings,
    [string]$ClaudeDir = (Join-Path $HOME '.claude')
)

$ErrorActionPreference = 'Stop'
$src = Join-Path $PSScriptRoot 'global'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupDir = Join-Path $ClaudeDir "manual-claude-backups\$stamp"
$utf8 = New-Object System.Text.UTF8Encoding($false)
$importLine = '@~/.claude/manual-claude/MANUAL.md'

function Save-Backup([string]$file) {
    if (-not (Test-Path $file)) { return }
    $rel = $file.Substring($ClaudeDir.Length).TrimStart('\', '/')
    $dest = Join-Path $backupDir $rel
    New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
    Copy-Item $file $dest -Force
    Write-Host "  backup: $rel"
}

function Copy-WithBackup([string]$from, [string]$to) {
    if ((Test-Path $to) -and ((Get-FileHash $to).Hash -ne (Get-FileHash $from).Hash)) {
        Save-Backup $to
    }
    New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
    Copy-Item $from $to -Force
}

Write-Host "Instalando manual-claude em $ClaudeDir"
New-Item -ItemType Directory -Force $ClaudeDir | Out-Null

# 1. Manual e templates
Write-Host "[1/4] Manual e templates"
Get-ChildItem $src -Recurse -File | Where-Object {
    $_.FullName -notmatch '[\\/](commands|agents)[\\/]'
} | ForEach-Object {
    $rel = $_.FullName.Substring($src.Length).TrimStart('\', '/')
    Copy-WithBackup $_.FullName (Join-Path $ClaudeDir "manual-claude\$rel")
}

# 2. Comandos e agente
Write-Host "[2/4] Comandos (/iniciar /tarefa /commit /analisar /memoria) e agente analista"
foreach ($dir in 'commands', 'agents') {
    Get-ChildItem (Join-Path $src $dir) -File | ForEach-Object {
        Copy-WithBackup $_.FullName (Join-Path $ClaudeDir "$dir\$($_.Name)")
    }
}

# 3. Import no CLAUDE.md global
Write-Host "[3/4] CLAUDE.md global"
$claudeMd = Join-Path $ClaudeDir 'CLAUDE.md'
if (Test-Path $claudeMd) {
    $content = [IO.File]::ReadAllText($claudeMd)
    if ($content.Contains($importLine)) {
        Write-Host "  import ja existe, nada a fazer"
    } else {
        Save-Backup $claudeMd
        $sep = if ($content.EndsWith("`n")) { "`n" } else { "`n`n" }
        [IO.File]::AppendAllText($claudeMd, "$sep# Manual de trabalho`n$importLine`n", $utf8)
        Write-Host "  import adicionado (conteudo anterior mantido)"
    }
} else {
    [IO.File]::WriteAllText($claudeMd, "# Manual de trabalho`n$importLine`n", $utf8)
    Write-Host "  CLAUDE.md criado"
}

# 4. settings.json
Write-Host "[4/4] settings.json"
if ($SemSettings) {
    Write-Host "  pulado (-SemSettings)"
} else {
    $settingsPath = Join-Path $ClaudeDir 'settings.json'
    $raw = if (Test-Path $settingsPath) { [IO.File]::ReadAllText($settingsPath) } else { '{}' }
    if (-not $raw.Trim()) { $raw = '{}' }
    $s = $raw | ConvertFrom-Json
    $changed = $false

    if (-not $s.PSObject.Properties['attribution']) {
        $s | Add-Member -NotePropertyName attribution -NotePropertyValue ([pscustomobject]@{})
    }
    foreach ($k in 'commit', 'pr') {
        $p = $s.attribution.PSObject.Properties[$k]
        if (-not $p) {
            $s.attribution | Add-Member -NotePropertyName $k -NotePropertyValue ''
            $changed = $true
        } elseif ($p.Value -ne '') {
            $p.Value = ''
            $changed = $true
        }
    }

    if (-not $s.PSObject.Properties['permissions']) {
        $s | Add-Member -NotePropertyName permissions -NotePropertyValue ([pscustomobject]@{})
    }
    $ask = @()
    if ($s.permissions.PSObject.Properties['ask']) { $ask = @($s.permissions.ask) }
    foreach ($rule in 'Bash(git commit:*)', 'Bash(git push:*)') {
        if ($ask -notcontains $rule) { $ask += $rule; $changed = $true }
    }
    if ($s.permissions.PSObject.Properties['ask']) { $s.permissions.ask = $ask }
    else { $s.permissions | Add-Member -NotePropertyName ask -NotePropertyValue $ask }

    if ($changed) {
        Save-Backup $settingsPath
        $out = $s | ConvertTo-Json -Depth 50
        $null = $out | ConvertFrom-Json   # garante que o JSON gerado e valido
        [IO.File]::WriteAllText($settingsPath, $out, $utf8)
        Write-Host "  atribuicao desligada e commit/push sempre pedem permissao"
    } else {
        Write-Host "  ja estava configurado, nada a fazer"
    }
}

Write-Host ""
Write-Host "Pronto. Abra uma nova sessao do Claude Code e rode /iniciar (ou /init)."
if (Test-Path $backupDir) { Write-Host "Backups em: $backupDir" }
