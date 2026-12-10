# Testes do install.ps1 com o seletor de contas.
# Escritos para o Pester 3.4, que ja vem com o Windows:
#   Invoke-Pester .\tests\instalador.Tests.ps1
# O instalador sempre roda com -ClaudeDir e -PerfilPowerShell apontando para uma pasta
# temporaria e com -SemSettings. O ~/.claude real e o perfil real nunca sao tocados.

$script:instalador = (Resolve-Path (Join-Path $PSScriptRoot '..\install.ps1')).Path
$script:marca = '# manual-claude: seletor de contas'
$script:latin1 = [Text.Encoding]::GetEncoding(28591)

function New-AmbienteDeTeste {
    $raiz = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force $raiz | Out-Null
    return [pscustomobject]@{
        ClaudeDir = Join-Path $raiz 'claude'
        Perfil    = Join-Path $raiz 'perfil\Microsoft.PowerShell_profile.ps1'
    }
}

# Roda o instalador num processo separado, como o usuario faz, e devolve a saida.
function Invoke-Instalador($amb, [switch]$Seletor) {
    $argumentos = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $script:instalador,
        '-SemSettings', '-ClaudeDir', $amb.ClaudeDir, '-PerfilPowerShell', $amb.Perfil)
    if ($Seletor) { $argumentos += '-SeletorContas' }
    $saida = (& powershell.exe @argumentos 2>&1 | Out-String)
    if ($LASTEXITCODE -ne 0) { throw "O instalador falhou (codigo $LASTEXITCODE): $saida" }
    return $saida
}

function Set-PerfilDeTeste($amb, [byte[]]$bytes) {
    New-Item -ItemType Directory -Force (Split-Path $amb.Perfil) | Out-Null
    [IO.File]::WriteAllBytes($amb.Perfil, $bytes)
}

function Get-TextoDoPerfil($amb) {
    return $script:latin1.GetString([IO.File]::ReadAllBytes($amb.Perfil))
}

function Get-QuantasMarcas($texto) {
    return ([regex]::Matches($texto, [regex]::Escape($script:marca))).Count
}

Describe 'install.ps1 e o seletor de contas' {

    It 'sem -SeletorContas nao altera um perfil que existe' {
        $amb = New-AmbienteDeTeste
        Set-PerfilDeTeste $amb $script:latin1.GetBytes("Set-Alias ll Get-ChildItem`r`n")
        $antes = (Get-FileHash $amb.Perfil).Hash
        $saida = Invoke-Instalador $amb
        (Get-FileHash $amb.Perfil).Hash | Should Be $antes
        $saida | Should Match 'pulado \(use -SeletorContas'
    }

    It 'sem -SeletorContas nao cria o perfil' {
        $amb = New-AmbienteDeTeste
        Invoke-Instalador $amb | Out-Null
        Test-Path $amb.Perfil | Should Be $false
    }

    It 'copia o script do seletor para a pasta do manual' {
        $amb = New-AmbienteDeTeste
        Invoke-Instalador $amb | Out-Null
        Test-Path (Join-Path $amb.ClaudeDir 'manual-claude\contas\claude-contas.ps1') | Should Be $true
    }

    It 'com -SeletorContas cria o perfil quando ele nao existe' {
        $amb = New-AmbienteDeTeste
        $saida = Invoke-Instalador $amb -Seletor
        $saida | Should Match 'perfil criado'
        $texto = Get-TextoDoPerfil $amb
        Get-QuantasMarcas $texto | Should Be 1
        $texto | Should Match 'claude-contas\.ps1'
    }

    It 'com -SeletorContas mantem o conteudo anterior, byte a byte, e faz backup' {
        $amb = New-AmbienteDeTeste
        # "funcao" com cedilha e til em ANSI (bytes 0xE7 0xE3): nao pode ser convertido.
        $original = [byte[]](0x23, 0x20, 0x66, 0x75, 0x6E, 0xE7, 0xE3, 0x6F, 0x0D, 0x0A) +
            $script:latin1.GetBytes("Set-Alias ll Get-ChildItem")
        Set-PerfilDeTeste $amb $original
        $saida = Invoke-Instalador $amb -Seletor
        $saida | Should Match 'perfil atualizado'

        $depois = [IO.File]::ReadAllBytes($amb.Perfil)
        ($depois.Length -gt $original.Length) | Should Be $true
        (Compare-Object $original $depois[0..($original.Length - 1)] -SyncWindow 0) | Should BeNullOrEmpty
        Get-QuantasMarcas (Get-TextoDoPerfil $amb) | Should Be 1

        $backup = @(Get-ChildItem (Join-Path $amb.ClaudeDir 'manual-claude-backups') -Recurse -File |
            Where-Object { $_.FullName -match '\\perfil\\' })
        $backup.Count | Should Be 1
        (Compare-Object $original ([IO.File]::ReadAllBytes($backup[0].FullName)) -SyncWindow 0) | Should BeNullOrEmpty
    }

    It 'rodar duas vezes nao duplica o bloco nem altera o perfil de novo' {
        $amb = New-AmbienteDeTeste
        Set-PerfilDeTeste $amb $script:latin1.GetBytes("Set-Alias ll Get-ChildItem`r`n")
        Invoke-Instalador $amb -Seletor | Out-Null
        $primeira = (Get-FileHash $amb.Perfil).Hash
        $saida = Invoke-Instalador $amb -Seletor
        $saida | Should Match 'ja esta no perfil'
        (Get-FileHash $amb.Perfil).Hash | Should Be $primeira
        Get-QuantasMarcas (Get-TextoDoPerfil $amb) | Should Be 1
    }

    It 'avisa e nao altera um perfil que ja tem uma funcao claude propria' {
        $amb = New-AmbienteDeTeste
        Set-PerfilDeTeste $amb $script:latin1.GetBytes("function claude {`r`n    'meu seletor'`r`n}`r`n")
        $antes = (Get-FileHash $amb.Perfil).Hash
        $saida = Invoke-Instalador $amb -Seletor
        $saida | Should Match "AVISO: o perfil ja define uma funcao 'claude' propria"
        (Get-FileHash $amb.Perfil).Hash | Should Be $antes
        Get-QuantasMarcas (Get-TextoDoPerfil $amb) | Should Be 0
    }

    It 'nao confunde funcoes de nome parecido com a funcao claude' {
        $amb = New-AmbienteDeTeste
        Set-PerfilDeTeste $amb $script:latin1.GetBytes("function claude-dev { 'outra coisa' }`r`n")
        $saida = Invoke-Instalador $amb -Seletor
        $saida | Should Match 'perfil atualizado'
        Get-QuantasMarcas (Get-TextoDoPerfil $amb) | Should Be 1
    }

    It 'mantem valido um perfil gravado em UTF-16' {
        $amb = New-AmbienteDeTeste
        $unicode = [Text.Encoding]::Unicode
        Set-PerfilDeTeste $amb ($unicode.GetPreamble() + $unicode.GetBytes("Set-Alias ll Get-ChildItem`r`n"))
        Invoke-Instalador $amb -Seletor | Out-Null
        $texto = [IO.File]::ReadAllText($amb.Perfil)
        $texto | Should Match 'Set-Alias ll Get-ChildItem'
        Get-QuantasMarcas $texto | Should Be 1
    }

    It 'o perfil alterado passa a definir a funcao claude do seletor' {
        $amb = New-AmbienteDeTeste
        Set-PerfilDeTeste $amb $script:latin1.GetBytes("Set-Alias ll Get-ChildItem`r`n")
        Invoke-Instalador $amb -Seletor | Out-Null
        $comando = ". '$($amb.Perfil)'; (Get-Command claude | Select-Object -First 1).CommandType; (Get-Alias ll).Definition"
        $resultado = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -Command $comando 2>&1 | Out-String)
        $resultado | Should Match 'Function'
        $resultado | Should Match 'Get-ChildItem'
    }
}
