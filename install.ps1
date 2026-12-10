# Instala o manual-claude no Claude Code (Windows / PowerShell 5.1+)
# Uso:  powershell -ExecutionPolicy Bypass -File .\install.ps1 [-SemSettings] [-SeletorContas]
#           [-ClaudeDir <pasta>] [-PerfilPowerShell <arquivo>]
#
# O que faz:
#   1. Copia MANUAL.md, templates e o seletor de contas para ~/.claude/manual-claude/
#   2. Copia os comandos para ~/.claude/commands/ e o agente para ~/.claude/agents/
#   3. Adiciona "@~/.claude/manual-claude/MANUAL.md" ao ~/.claude/CLAUDE.md (sem apagar nada)
#   4. Ajusta ~/.claude/settings.json: desliga atribuicao do Claude em commits/PRs e
#      faz o Claude Code sempre pedir permissao para git commit e git push
#   5. So com -SeletorContas: faz o perfil do PowerShell carregar o seletor de contas
#      (o comando "claude" passa a perguntar qual conta usar). Sem o parametro, o perfil
#      nao e tocado.
# Tudo que for alterado ganha backup em ~/.claude/manual-claude-backups/<data>/

param(
    [switch]$SemSettings,
    [switch]$SeletorContas,
    [string]$ClaudeDir = (Join-Path $HOME '.claude'),
    [string]$PerfilPowerShell = $PROFILE
)

$ErrorActionPreference = 'Stop'
$src = Join-Path $PSScriptRoot 'global'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupDir = Join-Path $ClaudeDir "manual-claude-backups\$stamp"
$utf8 = New-Object System.Text.UTF8Encoding($false)
$importLine = '@~/.claude/manual-claude/MANUAL.md'

function Save-Backup([string]$file, [string]$rel) {
    if (-not (Test-Path $file)) { return }
    # $rel so e informado para arquivos de fora de $ClaudeDir (o perfil do PowerShell).
    if (-not $rel) { $rel = $file.Substring($ClaudeDir.Length).TrimStart('\', '/') }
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

# 1. Manual, templates e seletor de contas
Write-Host "[1/5] Manual, templates e seletor de contas"
Get-ChildItem $src -Recurse -File | Where-Object {
    $_.FullName -notmatch '[\\/](commands|agents)[\\/]'
} | ForEach-Object {
    $rel = $_.FullName.Substring($src.Length).TrimStart('\', '/')
    Copy-WithBackup $_.FullName (Join-Path $ClaudeDir "manual-claude\$rel")
}

# 2. Comandos e agente
Write-Host "[2/5] Comandos (/iniciar /tarefa /commit /analisar /memoria) e agente analista"
foreach ($dir in 'commands', 'agents') {
    Get-ChildItem (Join-Path $src $dir) -File | ForEach-Object {
        Copy-WithBackup $_.FullName (Join-Path $ClaudeDir "$dir\$($_.Name)")
    }
}

# 3. Import no CLAUDE.md global
Write-Host "[3/5] CLAUDE.md global"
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
Write-Host "[4/5] settings.json"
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

# 5. Seletor de contas no perfil do PowerShell (so quando pedido)
Write-Host "[5/5] Seletor de contas"
$seletorInstalado = $false
if (-not $SeletorContas) {
    Write-Host "  pulado (use -SeletorContas para instalar)"
} elseif (-not $PerfilPowerShell) {
    Write-Host "  AVISO: nao sei qual e o perfil do PowerShell. Informe com -PerfilPowerShell <arquivo>."
} else {
    $marca = '# manual-claude: seletor de contas'
    $padrao = [IO.Path]::GetFullPath((Join-Path $HOME '.claude')).TrimEnd('\', '/')
    $atual = [IO.Path]::GetFullPath($ClaudeDir).TrimEnd('\', '/')
    if ($atual -ieq $padrao) {
        # Pasta padrao: o perfil usa $HOME, para valer tambem se o perfil for para outra maquina.
        $ref = '"$HOME\.claude\manual-claude\contas\claude-contas.ps1"'
    } else {
        $ref = "'" + (Join-Path $atual 'manual-claude\contas\claude-contas.ps1').Replace("'", "''") + "'"
    }
    $linha = "if (Test-Path $ref) { . $ref }"

    if (Test-Path $PerfilPowerShell) {
        # Le e grava os bytes sem converter acentos: so o UTF-16 precisa de tratamento
        # proprio; nos demais casos o texto acrescentado e ASCII puro.
        $bytes = [IO.File]::ReadAllBytes($PerfilPowerShell)
        $enc = [Text.Encoding]::GetEncoding(28591)
        if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) { $enc = [Text.Encoding]::Unicode }
        elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) { $enc = [Text.Encoding]::BigEndianUnicode }
        $perfil = $enc.GetString($bytes)
        $nl = if ($perfil.Contains("`n") -and -not $perfil.Contains("`r`n")) { "`n" } else { "`r`n" }
        $blocoRegex = '(?m)^' + [regex]::Escape($marca) + '[ \t]*\r?\n[^\r\n]*'
        $semBloco = [regex]::Replace($perfil, $blocoRegex, '')

        if ($semBloco -match '(?im)^[ \t]*function[ \t]+(global:)?claude[ \t]*(\{|\(|\r?$)') {
            Write-Host "  AVISO: o perfil ja define uma funcao 'claude' propria. Nada foi alterado."
            Write-Host "  Perfil: $PerfilPowerShell"
            Write-Host "  Remova essa funcao do perfil e rode o instalador de novo com -SeletorContas."
        } elseif ($perfil.Contains("$marca$nl$linha")) {
            Write-Host "  ja esta no perfil, nada a fazer"
            $seletorInstalado = $true
        } else {
            Save-Backup $PerfilPowerShell (Join-Path 'perfil' (Split-Path $PerfilPowerShell -Leaf))
            if ($perfil -match $blocoRegex) {
                $novo = [regex]::Replace($perfil, $blocoRegex, "$marca$nl$linha".Replace('$', '$$'))
            } else {
                $sep = if ($perfil.Length -eq 0 -or $perfil.EndsWith("`n")) { '' } else { $nl }
                if ($perfil.Trim().Length -gt 0) { $sep += $nl }
                $novo = "$perfil$sep$marca$nl$linha$nl"
            }
            [IO.File]::WriteAllBytes($PerfilPowerShell, $enc.GetBytes($novo))
            Write-Host "  perfil atualizado (conteudo anterior mantido): $PerfilPowerShell"
            $seletorInstalado = $true
        }
    } else {
        New-Item -ItemType Directory -Force (Split-Path $PerfilPowerShell) | Out-Null
        [IO.File]::WriteAllText($PerfilPowerShell, "$marca`r`n$linha`r`n", $utf8)
        Write-Host "  perfil criado: $PerfilPowerShell"
        $seletorInstalado = $true
    }
}

Write-Host ""
Write-Host "Pronto. Abra uma nova sessao do Claude Code e rode /iniciar (ou /init)."
if ($seletorInstalado) { Write-Host "Seletor de contas: abra um PowerShell novo e digite claude." }
if (Test-Path $backupDir) { Write-Host "Backups em: $backupDir" }
