# Claude Code: seletor de contas (estilo login do Google).
# Ao digitar "claude", lista as contas cadastradas e oferece adicionar ou remover.
#   - Conta principal: pasta padrao (~/.claude). Nao pode ser removida pelo menu.
#   - Demais contas: pastas ~/.claude-conta2, ~/.claude-conta3, ...
# Toda conta extra usa a mesma configuracao da principal:
#   - commands, agents e plugins sao atalhos (junctions) para ~/.claude
#   - CLAUDE.md so importa o ~/.claude/CLAUDE.md
#   - settings.json e copiado de ~/.claude a cada abertura
# Edite a configuracao sempre em ~/.claude.
#
# Este arquivo e instalado pelo manual-claude (install.ps1 -SeletorContas) e carregado
# pelo perfil do PowerShell. Nao edite a copia instalada: edite no repositorio e rode o
# instalador de novo.

# Pasta onde ficam .claude, .claude.json e as pastas .claude-contaN.
# A variavel CLAUDE_CONTAS_HOME existe para os testes; no uso normal vale o $HOME.
function Get-ClaudeContasBase {
    if ($env:CLAUDE_CONTAS_HOME) { return $env:CLAUDE_CONTAS_HOME }
    return $HOME
}

# Devolve o texto do objeto "oauthAccount" (o login atual) de um .claude.json, ou $null.
# O arquivo tambem tem "knownAccounts", um historico das contas que ja logaram na pasta,
# com os mesmos campos; por isso a leitura fica restrita a esse objeto.
# Nao usa ConvertFrom-Json no arquivo inteiro: o .claude.json real tem chaves que so
# diferem na caixa (caminhos de projeto), e o PowerShell 5.1 recusa esse JSON.
function Get-ClaudeContaLogin($texto) {
    $m = [regex]::Match($texto, '"oauthAccount"\s*:\s*\{')
    if (-not $m.Success) { return $null }
    $inicio = $m.Index + $m.Length - 1
    $nivel = 0
    $emTexto = $false
    for ($i = $inicio; $i -lt $texto.Length; $i++) {
        $c = $texto[$i]
        if ($emTexto) {
            if ($c -eq '\') { $i++ } elseif ($c -eq '"') { $emTexto = $false }
        }
        elseif ($c -eq '"') { $emTexto = $true }
        elseif ($c -eq '{') { $nivel++ }
        elseif ($c -eq '}') {
            $nivel--
            if ($nivel -eq 0) { return $texto.Substring($inicio, $i - $inicio + 1) }
        }
    }
    return $null
}

# Valor de um campo de texto dentro do objeto de login ('' se nao existir).
function Get-ClaudeContaCampo($login, $campo) {
    $m = [regex]::Match($login, '"' + [regex]::Escape($campo) + '"\s*:\s*"((?:[^"\\]|\\.)*)"')
    if (-not $m.Success) { return '' }
    $bruto = $m.Groups[1].Value
    try { return ('{"v":"' + $bruto + '"}' | ConvertFrom-Json).v } catch { return $bruto }
}

# Rotulo da conta no menu: "email - Organizacao" do login atual, ou so o e-mail.
function Get-ClaudeContaRotulo($dir) {
    $arquivo = if ($dir) { Join-Path $dir '.claude.json' } else { Join-Path (Get-ClaudeContasBase) '.claude.json' }
    if (Test-Path $arquivo) {
        $login = Get-ClaudeContaLogin ([IO.File]::ReadAllText($arquivo))
        if ($login) {
            $email = Get-ClaudeContaCampo $login 'emailAddress'
            $org = Get-ClaudeContaCampo $login 'organizationName'
            if ($email -and $org) { return "$email - $org" }
            if ($email) { return $email }
        }
    }
    return '(sem login)'
}

function Sync-ClaudeConta($dir) {
    $origem = Join-Path (Get-ClaudeContasBase) '.claude'
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    foreach ($pasta in 'commands', 'agents', 'plugins') {
        $alvo = Join-Path $origem $pasta
        $link = Join-Path $dir $pasta
        if ((Test-Path $alvo) -and -not (Test-Path $link)) {
            New-Item -ItemType Junction -Path $link -Target $alvo | Out-Null
        }
    }
    $md = Join-Path $dir 'CLAUDE.md'
    if (-not (Test-Path $md)) { [IO.File]::WriteAllText($md, "@~/.claude/CLAUDE.md`n") }
    Copy-Item (Join-Path $origem 'settings.json') (Join-Path $dir 'settings.json') -Force -ErrorAction SilentlyContinue
}

# Apaga uma pasta de conta sem seguir atalhos: junctions/links sao so desfeitos,
# o conteudo real de ~/.claude nunca e tocado.
function Remove-ClaudePasta($pasta) {
    foreach ($item in Get-ChildItem -LiteralPath $pasta -Force) {
        $ehLink = [bool]($item.Attributes -band [IO.FileAttributes]::ReparsePoint)
        if ($item.PSIsContainer) {
            if ($ehLink) { [IO.Directory]::Delete($item.FullName, $false) }
            else { Remove-ClaudePasta $item.FullName }
        } else {
            [IO.File]::SetAttributes($item.FullName, [IO.FileAttributes]::Normal)
            [IO.File]::Delete($item.FullName)
        }
    }
    [IO.Directory]::Delete($pasta, $false)
}

function Get-ClaudeContas {
    $contas = @([pscustomobject]@{ Dir = $null; Num = 1; Email = (Get-ClaudeContaRotulo $null) })
    $pastas = @(Get-ChildItem (Get-ClaudeContasBase) -Directory -Force -Filter '.claude-conta*' |
        Sort-Object { [int]('0' + ($_.Name -replace '\D', '')) })
    foreach ($p in $pastas) {
        $contas += [pscustomobject]@{
            Dir   = $p.FullName
            Num   = [int]('0' + ($p.Name -replace '\D', ''))
            Email = (Get-ClaudeContaRotulo $p.FullName)
        }
    }
    return $contas
}

function claude {
    $dir = $null
    $escolhido = $false
    while (-not $escolhido) {
        $contas = @(Get-ClaudeContas)

        Write-Host 'Escolha uma conta do Claude:'
        for ($i = 0; $i -lt $contas.Count; $i++) {
            $rotulo = if ($i -eq 0) { ' (principal)' } else { '' }
            Write-Host (' [{0}] {1}{2}' -f ($i + 1), $contas[$i].Email, $rotulo)
        }
        Write-Host ' [N] Adicionar outra conta'
        if ($contas.Count -gt 1) { Write-Host ' [R] Remover uma conta' }

        $r = Read-Host 'Conta (Enter = 1)'
        if ($r -eq '') { $r = '1' }

        if ($r -match '^[nN]$') {
            $maior = ($contas | Measure-Object -Property Num -Maximum).Maximum
            $dir = Join-Path (Get-ClaudeContasBase) ".claude-conta$($maior + 1)"
            Write-Host 'Conta nova criada. O Claude vai pedir o login.'
            $escolhido = $true
        }
        elseif ($r -match '^[rR]$' -and $contas.Count -gt 1) {
            $q = Read-Host 'Numero da conta a remover (Enter = cancelar)'
            if ($q -match '^\d+$' -and [int]$q -ge 2 -and [int]$q -le $contas.Count) {
                $alvo = $contas[[int]$q - 1]
                Write-Host "Isso apaga o login e o historico de conversas de: $($alvo.Email)"
                Write-Host "Pasta: $($alvo.Dir)"
                $c = Read-Host 'Digite REMOVER para confirmar'
                if ($c -ceq 'REMOVER') {
                    try {
                        Remove-ClaudePasta $alvo.Dir
                        Write-Host 'Conta removida.'
                    } catch {
                        Write-Host "Nao foi possivel remover tudo: $($_.Exception.Message)"
                        Write-Host 'Feche as sessoes do Claude abertas nessa conta e tente de novo.'
                    }
                } else {
                    Write-Host 'Remocao cancelada.'
                }
            } elseif ($q -eq '1') {
                Write-Host 'A conta principal nao pode ser removida.'
            } elseif ($q -ne '') {
                Write-Host 'Opcao invalida.'
            }
            Write-Host ''
        }
        elseif ($r -match '^\d+$' -and [int]$r -ge 1 -and [int]$r -le $contas.Count) {
            $dir = $contas[[int]$r - 1].Dir
            $escolhido = $true
        }
        else {
            Write-Host 'Opcao invalida.'
            Write-Host ''
        }
    }

    if ($dir) {
        Sync-ClaudeConta $dir
        $env:CLAUDE_CONFIG_DIR = $dir
    } else {
        Remove-Item Env:CLAUDE_CONFIG_DIR -ErrorAction SilentlyContinue
    }

    $real = (Get-Command claude -CommandType Application | Select-Object -First 1).Source
    if ($MyInvocation.ExpectingInput) { $input | & $real @args } else { & $real @args }
}
