# Testes do seletor de contas (global/contas/claude-contas.ps1).
# Escritos para o Pester 3.4, que ja vem com o Windows:
#   Invoke-Pester .\tests\seletor.Tests.ps1
# Tudo roda numa pasta temporaria (CLAUDE_CONTAS_HOME) e com um "claude" falso no PATH.
# O ~/.claude real e o perfil do PowerShell nunca sao tocados.

. (Join-Path $PSScriptRoot '..\global\contas\claude-contas.ps1')

$script:envOriginal = @{
    CLAUDE_CONTAS_HOME = $env:CLAUDE_CONTAS_HOME
    CLAUDE_CONFIG_DIR  = $env:CLAUDE_CONFIG_DIR
    CLAUDE_TESTE_SAIDA = $env:CLAUDE_TESTE_SAIDA
    PATH               = $env:PATH
}

# Monta uma base falsa: conta principal com commands/agents/plugins, settings e login.
function New-BaseDeTeste {
    $base = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
    $principal = Join-Path $base '.claude'
    foreach ($pasta in 'commands', 'agents', 'plugins') {
        New-Item -ItemType Directory -Force (Join-Path $principal $pasta) | Out-Null
        Set-Content (Join-Path $principal "$pasta\item.md") "conteudo de $pasta"
    }
    Set-Content (Join-Path $principal 'settings.json') '{ "teste": true }'
    Set-Content (Join-Path $principal 'CLAUDE.md') '# instrucoes'
    Set-Content (Join-Path $base '.claude.json') '{ "oauthAccount": { "emailAddress": "principal@exemplo.com" } }'

    # "claude" falso: registra a pasta de configuracao e os argumentos recebidos.
    $bin = Join-Path $base 'bin'
    New-Item -ItemType Directory -Force $bin | Out-Null
    Set-Content (Join-Path $bin 'claude.cmd') "@echo off`r`n>> `"%CLAUDE_TESTE_SAIDA%`" echo CONFIG=[%CLAUDE_CONFIG_DIR%] ARGS=[%*]" -Encoding Ascii

    $env:CLAUDE_CONTAS_HOME = $base
    $env:CLAUDE_TESTE_SAIDA = Join-Path $base 'chamadas.txt'
    $env:PATH = "$bin;$($script:envOriginal.PATH)"
    Remove-Item Env:CLAUDE_CONFIG_DIR -ErrorAction SilentlyContinue
    return $base
}

function Add-ContaDeTeste($base, [int]$numero, $email, $org) {
    $dir = Join-Path $base ".claude-conta$numero"
    New-Item -ItemType Directory -Force $dir | Out-Null
    if ($email) {
        $campoOrg = if ($org) { ", `"organizationName`": `"$org`"" } else { '' }
        Set-Content (Join-Path $dir '.claude.json') "{ `"oauthAccount`": { `"emailAddress`": `"$email`"$campoOrg } }"
    }
    return $dir
}

# .claude.json no formato real: o historico de contas (knownAccounts) vem antes do login
# atual (oauthAccount), em varias linhas e com um objeto dentro do login.
function Set-LoginComHistorico($arquivo, $loginAtual) {
    Set-Content $arquivo @(
        '{'
        '  "knownAccounts": {'
        '    "uuid-antigo": {'
        '      "emailAddress": "antiga@exemplo.com",'
        '      "organizations": { "org-antiga": "Organizacao Antiga" }'
        '    }'
        '  },'
        "  `"oauthAccount`": $loginAtual"
        '}'
    )
}

# Respostas que o Read-Host simulado devolve, na ordem.
function Set-Respostas([string[]]$respostas) {
    $global:ClaudeTesteRespostas = New-Object System.Collections.Queue
    foreach ($r in $respostas) { $global:ClaudeTesteRespostas.Enqueue($r) }
}

function Get-Chamadas {
    # A virgula impede o PowerShell de desfazer a lista quando ha uma linha so.
    if (Test-Path $env:CLAUDE_TESTE_SAIDA) { return , @(Get-Content $env:CLAUDE_TESTE_SAIDA) }
    return , @()
}

function Test-EhJunction($caminho) {
    return [bool]((Get-Item -LiteralPath $caminho -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)
}

Describe 'Seletor de contas (PowerShell)' {
    Mock Read-Host {
        if ($global:ClaudeTesteRespostas.Count -eq 0) { throw 'O seletor pediu mais respostas do que o teste previu.' }
        return $global:ClaudeTesteRespostas.Dequeue()
    }

    BeforeEach {
        $script:base = New-BaseDeTeste
    }

    AfterEach {
        # Desfaz as contas pelo caminho seguro (nao segue junctions) antes de o Pester limpar.
        Get-ChildItem $script:base -Directory -Force -Filter '.claude-conta*' | ForEach-Object {
            Remove-ClaudePasta $_.FullName
        }
        foreach ($nome in 'CLAUDE_CONTAS_HOME', 'CLAUDE_CONFIG_DIR', 'CLAUDE_TESTE_SAIDA', 'PATH') {
            if ($null -eq $script:envOriginal[$nome]) { Remove-Item "Env:$nome" -ErrorAction SilentlyContinue }
            else { Set-Item "Env:$nome" $script:envOriginal[$nome] }
        }
    }

    It 'lista as contas pelo e-mail e marca a principal' {
        Add-ContaDeTeste $script:base 2 'segunda@exemplo.com' | Out-Null
        Set-Respostas ''
        $saida = (claude 6>&1 | Out-String)
        $saida | Should Match '\[1\] principal@exemplo\.com \(principal\)'
        $saida | Should Match '\[2\] segunda@exemplo\.com'
        $saida | Should Match '\[N\] Adicionar outra conta'
        $saida | Should Match '\[R\] Remover uma conta'
    }

    It 'mostra "(sem login)" para conta sem login e nao oferece remover com uma conta so' {
        Remove-Item (Join-Path $script:base '.claude.json')
        Set-Respostas ''
        $saida = (claude 6>&1 | Out-String)
        $saida | Should Match '\[1\] \(sem login\) \(principal\)'
        $saida | Should Not Match '\[R\]'
    }

    It 'mostra o login atual e a organizacao, e nao o historico de contas da pasta' {
        Set-LoginComHistorico (Join-Path $script:base '.claude.json') (@(
                '{'
                '    "accountUuid": "uuid-atual",'
                '    "emailAddress": "atual@exemplo.com",'
                '    "ccOnboardingFlags": {},'
                '    "organizationName": "Equipe \"Exemplo\""'
                '  }'
            ) -join "`n")
        Set-Respostas ''
        $saida = (claude 6>&1 | Out-String)
        $saida | Should Match '\[1\] atual@exemplo\.com - Equipe "Exemplo" \(principal\)'
        $saida | Should Not Match 'antiga@exemplo\.com'
    }

    It 'mostra "(sem login)" quando a pasta so tem historico de contas' {
        Set-LoginComHistorico (Join-Path $script:base '.claude.json') 'null'
        Set-Respostas ''
        $saida = (claude 6>&1 | Out-String)
        $saida | Should Match '\[1\] \(sem login\) \(principal\)'
        $saida | Should Not Match 'antiga@exemplo\.com'
    }

    It 'mostra a organizacao da conta extra no menu e na confirmacao de remocao' {
        $dir = Add-ContaDeTeste $script:base 2 'segunda@exemplo.com' 'Outra Equipe'
        Set-Respostas 'r', '2', 'nao', ''
        $saida = (claude 6>&1 | Out-String)
        $saida | Should Match '\[2\] segunda@exemplo\.com - Outra Equipe'
        $saida | Should Match 'conversas de: segunda@exemplo\.com - Outra Equipe'
        Test-Path $dir | Should Be $true
    }

    It 'Enter abre a conta principal, sem CLAUDE_CONFIG_DIR' {
        Add-ContaDeTeste $script:base 2 'segunda@exemplo.com' | Out-Null
        $env:CLAUDE_CONFIG_DIR = 'C:\valor-antigo'
        Set-Respostas ''
        claude 6>&1 | Out-Null
        $chamadas = Get-Chamadas
        $chamadas.Count | Should Be 1
        $chamadas[0] | Should Match '^CONFIG=\[\] '
        $env:CLAUDE_CONFIG_DIR | Should BeNullOrEmpty
    }

    It 'escolher uma conta extra abre o Claude na pasta dela' {
        $dir = Add-ContaDeTeste $script:base 2 'segunda@exemplo.com'
        Set-Respostas '2'
        claude 6>&1 | Out-Null
        (Get-Chamadas)[0] | Should Be "CONFIG=[$dir] ARGS=[]"
    }

    It 'a conta extra compartilha commands, agents e plugins e recebe CLAUDE.md e settings.json' {
        $dir = Add-ContaDeTeste $script:base 2 'segunda@exemplo.com'
        Set-Respostas '2'
        claude 6>&1 | Out-Null
        foreach ($pasta in 'commands', 'agents', 'plugins') {
            Test-EhJunction (Join-Path $dir $pasta) | Should Be $true
            Get-Content (Join-Path $dir "$pasta\item.md") | Should Be "conteudo de $pasta"
        }
        [IO.File]::ReadAllText((Join-Path $dir 'CLAUDE.md')) | Should Be "@~/.claude/CLAUDE.md`n"
        Get-Content (Join-Path $dir 'settings.json') | Should Be '{ "teste": true }'
    }

    It 'atualiza o settings.json da conta extra a cada abertura' {
        $dir = Add-ContaDeTeste $script:base 2 'segunda@exemplo.com'
        Set-Content (Join-Path $dir 'settings.json') '{ "antigo": true }'
        Set-Respostas '2'
        claude 6>&1 | Out-Null
        Get-Content (Join-Path $dir 'settings.json') | Should Be '{ "teste": true }'
    }

    It 'abre a conta extra mesmo sem settings.json na principal' {
        $dir = Add-ContaDeTeste $script:base 2 'segunda@exemplo.com'
        Remove-Item (Join-Path $script:base '.claude\settings.json')
        Set-Respostas '2'
        claude 6>&1 | Out-Null
        (Get-Chamadas)[0] | Should Be "CONFIG=[$dir] ARGS=[]"
    }

    It 'N cria a proxima pasta numerada e abre nela' {
        Add-ContaDeTeste $script:base 2 'segunda@exemplo.com' | Out-Null
        Add-ContaDeTeste $script:base 5 'quinta@exemplo.com' | Out-Null
        Set-Respostas 'n'
        $saida = (claude 6>&1 | Out-String)
        $nova = Join-Path $script:base '.claude-conta6'
        $saida | Should Match 'Conta nova criada'
        Test-Path $nova | Should Be $true
        (Get-Chamadas)[0] | Should Be "CONFIG=[$nova] ARGS=[]"
    }

    It 'ordena as contas pelo numero, nao pelo nome da pasta' {
        Add-ContaDeTeste $script:base 10 'decima@exemplo.com' | Out-Null
        Add-ContaDeTeste $script:base 2 'segunda@exemplo.com' | Out-Null
        Set-Respostas ''
        $saida = (claude 6>&1 | Out-String)
        $saida | Should Match '\[2\] segunda@exemplo\.com'
        $saida | Should Match '\[3\] decima@exemplo\.com'
    }

    It 'remove a conta extra com REMOVER e nao toca no conteudo da principal' {
        $dir = Add-ContaDeTeste $script:base 2 'segunda@exemplo.com'
        Sync-ClaudeConta $dir
        Set-Content (Join-Path $dir 'historico.txt') 'conversa'
        Set-Respostas 'r', '2', 'REMOVER', ''
        $saida = (claude 6>&1 | Out-String)
        $saida | Should Match 'Conta removida\.'
        Test-Path $dir | Should Be $false
        foreach ($pasta in 'commands', 'agents', 'plugins') {
            Get-Content (Join-Path $script:base ".claude\$pasta\item.md") | Should Be "conteudo de $pasta"
        }
        Test-Path (Join-Path $script:base '.claude\settings.json') | Should Be $true
    }

    It 'nao remove quando a confirmacao nao e exatamente REMOVER' {
        $dir = Add-ContaDeTeste $script:base 2 'segunda@exemplo.com'
        Set-Respostas 'r', '2', 'remover', ''
        $saida = (claude 6>&1 | Out-String)
        $saida | Should Match 'Remocao cancelada\.'
        Test-Path $dir | Should Be $true
    }

    It 'nao remove a conta principal' {
        $dir = Add-ContaDeTeste $script:base 2 'segunda@exemplo.com'
        Set-Respostas 'r', '1', ''
        $saida = (claude 6>&1 | Out-String)
        $saida | Should Match 'A conta principal nao pode ser removida\.'
        Test-Path (Join-Path $script:base '.claude') | Should Be $true
        Test-Path $dir | Should Be $true
    }

    It 'avisa opcao invalida e mostra o menu de novo' {
        Set-Respostas 'x', '9', ''
        $saida = (claude 6>&1 | Out-String)
        ([regex]::Matches($saida, 'Opcao invalida\.')).Count | Should Be 2
        ([regex]::Matches($saida, 'Escolha uma conta do Claude:')).Count | Should Be 3
        (Get-Chamadas).Count | Should Be 1
    }

    It 'repassa os argumentos ao Claude sem alteracao' {
        Set-Respostas ''
        claude --resume 'duas palavras' -p 6>&1 | Out-Null
        (Get-Chamadas)[0] | Should Be 'CONFIG=[] ARGS=[--resume "duas palavras" -p]'
    }
}
