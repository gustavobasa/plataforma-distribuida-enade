# Demonstração do RF24/RF25 (cena "Perfis e 403" do vídeo).
# Faz login como Estudante e como Professor (senhas lidas do .env, nunca exibidas) e chama a rota restrita
# GET /api/questoes/{id}/gabarito com cada um. Esperado: Estudante -> 403, Professor -> 200.
# Uso (na raiz do repositório, com a plataforma no ar):
#   powershell -ExecutionPolicy Bypass -File scripts/demo-403.ps1
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
$api = 'http://localhost:8000'

function Get-SenhaEnv([string]$nome) {
    $linha = Get-Content .env | Where-Object { $_ -match "^$nome=" } | Select-Object -First 1
    if (-not $linha) { throw "variável $nome não encontrada no .env" }
    return $linha.Substring($nome.Length + 1)
}

function New-Sessao([string]$usuario, [string]$varSenha) {
    $corpo = @{ usuario = $usuario; senha = (Get-SenhaEnv $varSenha) } | ConvertTo-Json
    return (Invoke-RestMethod -Method Post -Uri "$api/api/auth/login" -ContentType 'application/json' -Body $corpo).token
}

function Invoke-Rota([string]$token, [string]$url) {
    try {
        $r = Invoke-WebRequest -UseBasicParsing -Uri $url -Headers @{ Authorization = "Bearer $token" }
        return @{ status = [int]$r.StatusCode; corpo = $r.Content }
    } catch {
        if (-not $_.Exception.Response) { throw }
        # No Windows PowerShell 5.1 o corpo da resposta de erro fica em ErrorDetails.Message.
        return @{ status = [int]$_.Exception.Response.StatusCode; corpo = "$($_.ErrorDetails.Message)" }
    }
}

$tEst = New-Sessao 'estudante1' 'LDAP_SENHA_ESTUDANTES'
$tProf = New-Sessao 'professor1' 'LDAP_SENHA_PROFESSORES'

# Uma questão objetiva qualquer, encontrada pela própria busca.
$busca = Invoke-RestMethod -Uri "$api/api/busca?q=etica&tipo=objetiva&por_pagina=1" -Headers @{ Authorization = "Bearer $tProf" }
$qid = $busca.itens[0].id
$rota = "/api/questoes/$qid/gabarito"

Write-Host ""
Write-Host "Rota restrita: GET $rota" -ForegroundColor Cyan
Write-Host ""
$e = Invoke-Rota $tEst "$api$rota"
Write-Host "estudante1 (perfil Estudante) -> HTTP $($e.status)" -ForegroundColor Red
Write-Host "  resposta: $($e.corpo)"
Write-Host ""
$p = Invoke-Rota $tProf "$api$rota"
Write-Host "professor1 (perfil Professor) -> HTTP $($p.status)" -ForegroundColor Green
Write-Host "  resposta: $($p.corpo)"
Write-Host ""
