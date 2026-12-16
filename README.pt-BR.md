<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/freefall-logo-dark.png">
    <source media="(prefers-color-scheme: light)" srcset="assets/freefall-logo-light.png">
    <img src="assets/freefall-logo-light.png" alt="Freefall" width="320">
  </picture>
</h1>

<p align="center">
  <a href="https://github.com/walidboulanouar/freefall/actions/workflows/ci.yml"><img src="https://github.com/walidboulanouar/freefall/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="Licença: MIT"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black?logo=apple" alt="macOS 14 ou superior">
  <img src="https://img.shields.io/badge/Windows-11%20preview-0078D6?logo=windows" alt="Windows 11 preview">
</p>

<p align="center"><sub><a href="README.md">English</a> · <b>Português (Brasil)</b></sub></p>

<p align="center"><b>Alternativa open-source ao OpenAI Skydive. Você fala, ele clica.</b></p>

O **Freefall** é um agente de voz e tela de código aberto compatível com qualquer modelo: OpenAI, Anthropic, Google Gemini, OpenRouter ou modelos locais (Ollama, LM Studio, vLLM). Ele transmite tela e voz continuamente, começa a agir enquanto você ainda está falando e delega julgamentos rápidos a um modelo de decisão para que o modelo principal foque apenas no planejamento.

> Para a documentação completa em inglês (incluindo Live mode, MCP, gramática de comandos e benchmarks), consulte o [README.md](README.md).

---

## Instalação

### Windows 11 (preview)

O Freefall distribui um instalador MSI x64 (`Freefall-windows-x64.msi`) contendo o cliente nativo em Rust (`freefall-windows.exe`, adicionado ao `PATH` do sistema) e o cérebro (*brain*) em Python 3.12 isolado (`freefall-brain.cmd`). Veja detalhes técnicos e limitações atuais em [clients/windows/README.md](clients/windows/README.md).

#### Método 1 — Instalador MSI (com verificação de SHA-256)

1. Baixe `Freefall-windows-x64.msi` e `SHA256SUMS` na página de [Releases](https://github.com/verissimodf/freefall/releases).
2. Antes de executar o instalador, verifique o hash SHA-256 no PowerShell:

```powershell
(Get-FileHash -Algorithm SHA256 .\Freefall-windows-x64.msi).Hash.ToLowerInvariant()
Select-String -Path .\SHA256SUMS -Pattern 'Freefall-windows-x64\.msi'
```

3. Confirme que os dois hashes de 64 caracteres são idênticos e execute:

```powershell
msiexec /i .\Freefall-windows-x64.msi
```

> **Aviso do Windows Defender SmartScreen (MSI sem assinatura):** o MSI do Windows ainda **não possui certificado digital Authenticode**, por isso o SmartScreen exibirá *"O Windows protegeu o computador"* (*Editor desconhecido*). Clique em **Mais informações → Executar assim mesmo** somente após confirmar que o SHA-256 bate com o `SHA256SUMS`.

#### Método 2 — Comando único no PowerShell

O script [docs/install.ps1](docs/install.ps1) baixa `SHA256SUMS` e `Freefall-windows-x64.msi` via HTTPS, valida o SHA-256 antes de qualquer execução (aborta e limpa arquivos temporários se houver divergência), remove a marca de download apenas após o hash conferir e inicia o `msiexec`:

```powershell
irm https://raw.githubusercontent.com/verissimodf/freefall/main/docs/install.ps1 | iex
```

Variáveis opcionais do script PowerShell:
- `FREEFALL_QUIET=1` — passa `/qn` ao `msiexec` (instalação silenciosa; exige terminal como Administrador).
- `FREEFALL_LOG=<caminho>` — grava log detalhado (`/l*v`).
- `FREEFALL_VERIFY_ONLY=1` — apenas baixa e valida o SHA-256 sem instalar.
- `FREEFALL_RELEASE_URL=<url>` — substitui a URL base do release (`https://` ou `file://` para espelhos/testes locais).

#### Testar após instalar no Windows 11

Abra um novo terminal PowerShell e execute:

```powershell
# Verificar o cliente Windows instalado no PATH
freefall-windows --help

# Rodar o diagnóstico (doctor) usando o brain empacotado
& "$env:ProgramFiles\Freefall\brain\python\python.exe" -B -m freefall.cli doctor

# Rodar demonstração offline (dry-run, sem chave de API e sem enviar cliques)
& "$env:ProgramFiles\Freefall\brain\python\python.exe" -B -m freefall.cli run --provider fake:demo --decider local --text hi
```

Para iniciar o cérebro em `ws://127.0.0.1:8765` e conectar o cliente Windows em outro terminal:

```powershell
# Terminal 1 — cérebro local (loopback)
& "$env:ProgramFiles\Freefall\freefall-brain.cmd" --provider fake:demo --decider local

# Terminal 2 — cliente Windows (modo dry-run por padrão)
freefall-windows --text "hi"
```

#### Desinstalação limpa

Remova pelo menu **Configurações → Aplicativos → Aplicativos instalados → Freefall → Desinstalar**, ou via linha de comando:

```powershell
msiexec /x .\Freefall-windows-x64.msi
```

A desinstalação remove `C:\Program Files\Freefall`, retira `bin\` do `PATH` do sistema e limpa a entrada de desinstalação no Registro.

---

### macOS 14+ e Linux (preview)

- **macOS (comando único, verifica SHA-256, sem `sudo`):**
  ```bash
  curl -fsSL https://walidboulanouar.github.io/freefall/install.sh | sh
  ```
- **A partir do código-fonte no macOS:** `git clone ... && make app && open app/build/Freefall.app`.
- **Linux (preview):** AppImage disponível na página de Releases (também suportado pelo `install.sh`).

---

## Desenvolvimento no Windows 11

Pré-requisitos: Git, Python 3.12, Rust `1.98.1` (`x86_64-pc-windows-msvc`), Visual Studio Build Tools (C++), .NET 8 SDK e PowerShell 7.

```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -e ".[dev]"
.\.venv\Scripts\python.exe -m pytest -p no:cacheprovider

$env:FREEFALL_PYTHON = (.\.venv\Scripts\python.exe -c "import sys; print(sys.executable)")
cargo clippy --locked --manifest-path clients/Cargo.toml --workspace --all-targets -- -D warnings
cargo test --locked --manifest-path clients/Cargo.toml
```

Para gerar o MSI localmente (WiX 5.0.2 + CPython standalone verificado por SHA-256):

```powershell
pwsh clients/windows/packaging/build-msi.ps1 -PythonUrl <URL_PYTHON_STANDALONE> -PythonSha256 <SHA256> -Version 0.2.0
```

---

## Segurança e privacidade

- **Dry-run por padrão:** nada é clicado ou digitado sem você ativar explicitamente o modo apropriado (`--live` na CLI ou modo `background`/`drive`). No cliente headless do Windows, `--mode drive` permanece recusado até existir fluxo de consentimento.
- **Confirmação em ações irreversíveis:** envio de mensagens/e-mails, exclusões, pagamentos e credenciais exigem confirmação.
- **Esc duas vezes para tudo:** pressionar `Esc` duas vezes em até 1 segundo interrompe tudo e solta teclas/botões mantidos pressionados. *(No Windows, janelas abertas como Administrador bloqueiam hooks de processos não elevados — clique numa janela comum ou feche o terminal do cliente.)*
- **Campos de senha protegidos:** valores de campos de senha nunca são lidos nem enviados ao modelo.
- **Sem telemetria:** logs de tempo ficam somente localmente em `runs/`. Chaves de API são lidas de variáveis de ambiente (nunca gravadas em disco pelo CLI).

## Limitações conhecidas no Windows (preview)

- O aplicativo de barra de menus (`app/`, Swift) é exclusivo do macOS 14+.
- No Windows, a interface atual é via linha de comando (`freefall-windows.exe` + `freefall-brain.cmd`).
- Alguns testes de recursos exclusivos POSIX/macOS permanecem pulados por nome em [tests/conftest.py](tests/conftest.py) (issue `#63`).
- O MSI ainda não possui assinatura Authenticode (em planejamento para futuras releases).

## Licença

MIT — veja [LICENSE](LICENSE).
