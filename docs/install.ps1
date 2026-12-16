<#
.SYNOPSIS
  Install Freefall for Windows x64 in one command (SHA-256 verified).

.DESCRIPTION
  Downloads Freefall-windows-x64.msi and SHA256SUMS from the latest GitHub
  release, checks the MSI's SHA-256 before running anything, clears the
  download Zone.Identifier only after the checksum matches, and launches
  msiexec /i.

  A missing, malformed, or mismatched checksum stops the script before
  anything is installed.

  Usage (PowerShell):
    irm https://raw.githubusercontent.com/verissimodf/freefall/main/docs/install.ps1 | iex

  Optional environment variables:
    FREEFALL_REPO         GitHub owner/repo (default: verissimodf/freefall)
    FREEFALL_RELEASE_URL  Override release base URL (https://, or file:// for local mirrors/tests)
    FREEFALL_QUIET=1      Pass /qn to msiexec for unattended install (requires elevated shell)
    FREEFALL_LOG          Write a verbose msiexec log to this path (/l*v)
    FREEFALL_VERIFY_ONLY=1  Download and verify SHA-256 only; do not launch msiexec
    FREEFALL_ARCH         Override detected CPU architecture (tests)
    FREEFALL_TMPDIR       Override temporary directory root (tests)
#>

function Invoke-FreefallInstall {
  $ErrorActionPreference = "Stop"
  Set-StrictMode -Version Latest

  $MsiName = "Freefall-windows-x64.msi"
  $SumsName = "SHA256SUMS"

  $Arch = if ($env:FREEFALL_ARCH) {
    $env:FREEFALL_ARCH
  } else {
    [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
  }
  if ($Arch -notin @("X64", "AMD64", "x86_64")) {
    throw "Freefall for Windows is built for x64; this machine is $Arch; nothing was installed"
  }

  $Base = if ($env:FREEFALL_RELEASE_URL) {
    $env:FREEFALL_RELEASE_URL.TrimEnd("/")
  } else {
    $Repo = if ($env:FREEFALL_REPO) { $env:FREEFALL_REPO } else { "verissimodf/freefall" }
    if ($Repo -notmatch '^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$') {
      throw "Invalid FREEFALL_REPO value: $Repo; nothing was installed"
    }
    "https://github.com/$Repo/releases/latest/download"
  }

  $BaseUri = [Uri]$Base
  if ($BaseUri.Scheme -notin @("https", "file")) {
    throw "Refusing insecure URL scheme '$($BaseUri.Scheme)'; only https:// (or file:// for local mirrors) is allowed; nothing was installed"
  }

  $TmpRoot = if ($env:FREEFALL_TMPDIR) { $env:FREEFALL_TMPDIR } else { [System.IO.Path]::GetTempPath() }
  $WorkDir = Join-Path $TmpRoot ("freefall-install-" + [Guid]::NewGuid().ToString("N"))
  New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null

  try {
    $SumsPath = Join-Path $WorkDir $SumsName
    $MsiPath = Join-Path $WorkDir $MsiName

    Write-Host "Downloading $SumsName and $MsiName..."
    foreach ($Pair in @(
      @{ Url = "$Base/$SumsName"; Dest = $SumsPath },
      @{ Url = "$Base/$MsiName"; Dest = $MsiPath }
    )) {
      $ItemUri = [Uri]$Pair.Url
      if ($ItemUri.Scheme -eq "file") {
        $LocalSrc = $ItemUri.LocalPath
        if (-not (Test-Path -LiteralPath $LocalSrc -PathType Leaf)) {
          throw "could not download $($Pair.Url) (file not found); nothing was installed"
        }
        Copy-Item -LiteralPath $LocalSrc -Destination $Pair.Dest -Force
      } else {
        try {
          Invoke-WebRequest -Uri $Pair.Url -OutFile $Pair.Dest -UseBasicParsing -MaximumRedirection 5
        } catch {
          throw "could not download $($Pair.Url) (is there a release with this file yet?): $($_.Exception.Message); nothing was installed"
        }
      }
    }

    $Expected = $null
    foreach ($Line in Get-Content -LiteralPath $SumsPath -Encoding UTF8) {
      if ($Line -match '^\s*(\S+)\s+\*?(.+?)\s*$') {
        $HashCandidate = $Matches[1].ToLowerInvariant()
        $FileCandidate = $Matches[2].Trim()
        if ($FileCandidate -eq $MsiName) {
          $Expected = $HashCandidate
          break
        }
      }
    }

    if (-not $Expected) {
      throw "$MsiName is not listed in $SumsName; nothing was installed"
    }
    if ($Expected -notmatch '^[0-9a-f]{64}$') {
      throw "$SumsName has a malformed line for $MsiName; nothing was installed"
    }

    $Actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $MsiPath).Hash.ToLowerInvariant()
    if ($Actual -ne $Expected) {
      throw "checksum mismatch for $MsiName (expected $Expected, got $Actual); nothing was installed"
    }
    Write-Host "Checksum OK ($MsiName): $Actual"

    # Clear Mark-of-the-Web only on this file, and only after its SHA-256 matched.
    if ([System.Runtime.InteropServices.RuntimeInformation]::IsOSPlatform([System.Runtime.InteropServices.OSPlatform]::Windows)) {
      Unblock-File -LiteralPath $MsiPath -ErrorAction SilentlyContinue
    }

    if ($env:FREEFALL_VERIFY_ONLY -eq "1") {
      Write-Host "Verify-only mode: skipping msiexec."
      return
    }

    $MsiArgs = @("/i", "`"$MsiPath`"")
    if ($env:FREEFALL_QUIET -eq "1") {
      $MsiArgs += "/qn"
    }
    if ($env:FREEFALL_LOG) {
      $MsiArgs += @("/l*v", "`"$($env:FREEFALL_LOG)`"")
    }

    Write-Host "Launching Windows Installer..."
    $Proc = Start-Process -FilePath "msiexec.exe" -ArgumentList $MsiArgs -Wait -PassThru
    if ($Proc.ExitCode -ne 0 -and $Proc.ExitCode -ne 3010) {
      throw "msiexec failed with exit code $($Proc.ExitCode)"
    }
    Write-Host "Freefall installed. Open a new terminal and run: freefall-windows --help"
  } finally {
    if (Test-Path -LiteralPath $WorkDir) {
      Remove-Item -LiteralPath $WorkDir -Recurse -Force -ErrorAction SilentlyContinue
    }
  }
}

# Everything runs from here, so a download cut short by the network runs nothing.
try { Invoke-FreefallInstall } catch { [Console]::Error.WriteLine("error: " + $_.Exception.Message); exit 1 }
