$ErrorActionPreference = 'Stop'

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$TempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('tenacior-tests-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $TempRoot -Force | Out-Null

$script:Failed = 0

function Fail([string]$Message) {
  Write-Host "FAIL: $Message"
  $script:Failed++
}

function Pass([string]$Message) {
  Write-Host "ok: $Message"
}

function Assert-True([bool]$Condition, [string]$Message) {
  if (-not $Condition) { Fail $Message }
}

function Assert-FileExists([string]$Path, [string]$Message) {
  if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { Fail "$Message (missing file: $Path)" }
}

function Assert-NoFile([string]$Path, [string]$Message) {
  if (Test-Path -LiteralPath $Path) { Fail "$Message (unexpected path: $Path)" }
}

function Read-Text([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
  return [System.IO.File]::ReadAllText($Path)
}

function Assert-Contains([string]$Path, [string]$Text, [string]$Message) {
  $content = Read-Text $Path
  if ($null -eq $content) { Fail "$Message (missing file: $Path)"; return }
  if (-not $content.Contains($Text)) { Fail "$Message ($Path does not contain '$Text')" }
}

function Assert-NotContains([string]$Path, [string]$Text, [string]$Message) {
  $content = Read-Text $Path
  if ($null -eq $content) { Fail "$Message (missing file: $Path)"; return }
  if ($content.Contains($Text)) { Fail "$Message ($Path unexpectedly contains '$Text')" }
}

function Assert-OccurrenceCount([string]$Path, [string]$Text, [int]$Expected, [string]$Message) {
  $content = Read-Text $Path
  if ($null -eq $content) { Fail "$Message (missing file: $Path)"; return }
  $count = ([regex]::Matches($content, [regex]::Escape($Text))).Count
  if ($count -ne $Expected) { Fail "$Message ($Path has $count occurrences of '$Text', expected $Expected)" }
}

function New-TestDir([string]$Name) {
  $path = Join-Path $TempRoot $Name
  New-Item -ItemType Directory -Path $path -Force | Out-Null
  return $path
}

function Copy-Repo {
  param(
    [string]$Name,
    [switch]$WithLocalProfile,
    [string]$ProfileText = 'unique local profile marker'
  )
  $dest = New-TestDir $Name
  Copy-Item -LiteralPath (Join-Path $RepoRoot 'install.bat') -Destination (Join-Path $dest 'install.bat')
  Copy-Item -LiteralPath (Join-Path $RepoRoot 'install-blocks.ps1') -Destination (Join-Path $dest 'install-blocks.ps1')
  Copy-Item -LiteralPath (Join-Path $RepoRoot 'protocol') -Destination (Join-Path $dest 'protocol') -Recurse
  $local = Join-Path $dest 'protocol\AGENTS.local.md'
  if (Test-Path -LiteralPath $local) { Remove-Item -LiteralPath $local -Force }
  Copy-Item -LiteralPath (Join-Path $RepoRoot 'tests') -Destination (Join-Path $dest 'tests') -Recurse
  Get-ChildItem -LiteralPath $RepoRoot -Directory | ForEach-Object {
    if (Test-Path -LiteralPath (Join-Path $_.FullName 'SKILL.md')) {
      Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $dest $_.Name) -Recurse
    }
  }
  if ($WithLocalProfile) {
    [System.IO.File]::WriteAllText($local, $ProfileText + "`r`n")
  }
  return $dest
}

function Invoke-Installer {
  param(
    [string]$Repo,
    [string[]]$Arguments = @()
  )
  $bat = Join-Path $Repo 'install.bat'
  $previous = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    $raw = & $bat @Arguments 2>&1
    $code = $LASTEXITCODE
    $output = [string]($raw | Out-String)
  } finally {
    $ErrorActionPreference = $previous
  }
  return [pscustomobject]@{ ExitCode = $code; Output = $output }
}

try {
  $before = $script:Failed
  $r = Invoke-Installer $RepoRoot @('--help')
  Assert-True ($r.ExitCode -eq 0) "--help exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('Usage: install.bat')) 'help missing usage'
  Assert-True ($r.Output.Contains('devin')) 'help missing devin'
  Assert-True ($r.Output.Contains('claude')) 'help missing claude'
  Assert-True ($r.Output.Contains('Pi coding agent')) 'help missing pi'
  Assert-True ($r.Output.Contains('Hermes Agent')) 'help missing hermes'
  Assert-True ($r.Output.Contains('OpenCode')) 'help missing opencode'
  if ($script:Failed -eq $before) { Pass 'help' }

  $before = $script:Failed
  $r = Invoke-Installer $RepoRoot @()
  Assert-True ($r.ExitCode -ne 0) 'no agent should fail'
  Assert-True ($r.Output.Contains('no agent specified')) 'no-agent error missing'
  if ($script:Failed -eq $before) { Pass 'missing agent' }

  $before = $script:Failed
  $r = Invoke-Installer $RepoRoot @('nope')
  Assert-True ($r.ExitCode -ne 0) 'unknown agent should fail'
  Assert-True ($r.Output.Contains("unknown agent 'nope'")) 'unknown-agent error missing'
  if ($script:Failed -eq $before) { Pass 'unknown agent' }

  $before = $script:Failed
  $extraTarget = Join-Path $TempRoot 'extra-target'
  $r = Invoke-Installer $RepoRoot @('devin', $extraTarget, 'extra')
  Assert-True ($r.ExitCode -ne 0) 'extra args should fail'
  Assert-True ($r.Output.Contains('at most two')) 'extra-args error missing'
  Assert-NoFile $extraTarget 'extra-args target should not exist'
  if ($script:Failed -eq $before) { Pass 'extra arguments' }

  $before = $script:Failed
  $copy = Copy-Repo 'repo-devin'
  $devin = New-TestDir 'devin'
  $r = Invoke-Installer $copy @('devin', $devin)
  Assert-True ($r.ExitCode -eq 0) "devin install exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('agent:  Devin')) 'devin banner missing'
  Assert-FileExists (Join-Path $devin 'AGENTS.md') 'devin AGENTS.md missing'
  Assert-NoFile (Join-Path $devin 'AGENTS.local.md') 'devin AGENTS.local.md should be absent'
  Assert-FileExists (Join-Path $devin 'skills\tenacior\SKILL.md') 'devin tenacior skill missing'
  Assert-FileExists (Join-Path $devin 'skills\steps\SKILL.md') 'devin steps skill missing'
  Assert-NoFile (Join-Path $devin 'skills\rigiity') 'rigiity skill should not be installed'
  Assert-NoFile (Join-Path $devin 'skills\tests') 'tests should not be installed as a skill'
  Assert-NoFile (Join-Path $devin 'skills\protocol') 'protocol should not be installed as a skill'
  Assert-FileExists (Join-Path $devin 'skills\.tenacior-managed') 'devin manifest missing'
  Assert-Contains (Join-Path $devin 'skills\.tenacior-managed') 'tenacior' 'manifest missing tenacior'
  Assert-Contains (Join-Path $devin 'skills\.tenacior-managed') 'steps' 'manifest missing steps'
  Assert-NotContains (Join-Path $devin 'skills\.tenacior-managed') 'rigiity' 'manifest should not list rigiity'
  Assert-NoFile (Join-Path $devin 'CLAUDE.md') 'devin target should not get CLAUDE.md'
  Assert-True ((Read-Text (Join-Path $devin 'AGENTS.md')) -eq (Read-Text (Join-Path $copy 'protocol\AGENTS.md'))) 'devin AGENTS.md mismatch'
  if ($script:Failed -eq $before) { Pass 'devin fresh install' }

  $before = $script:Failed
  $copy = Copy-Repo 'repo-devin-profile' -WithLocalProfile -ProfileText 'unique local profile marker'
  $devinProfile = New-TestDir 'devin-profile'
  $r = Invoke-Installer $copy @('devin', $devinProfile)
  Assert-True ($r.ExitCode -eq 0) "devin profile install exited $($r.ExitCode): $($r.Output)"
  Assert-Contains (Join-Path $devinProfile 'AGENTS.local.md') 'unique local profile marker' 'local profile not copied'
  if ($script:Failed -eq $before) { Pass 'devin copies local profile' }

  $before = $script:Failed
  $copy = Copy-Repo 'repo-claude' -WithLocalProfile -ProfileText 'unique claude profile marker'
  $claude = New-TestDir 'claude'
  $r = Invoke-Installer $copy @('claude', $claude)
  Assert-True ($r.ExitCode -eq 0) "claude install exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('agent:  Claude Code')) 'claude banner missing'
  Assert-FileExists (Join-Path $claude 'AGENTS.md') 'claude AGENTS.md missing'
  Assert-Contains (Join-Path $claude 'AGENTS.local.md') 'unique claude profile marker' 'claude local profile not copied'
  Assert-FileExists (Join-Path $claude 'skills\tenacior\SKILL.md') 'claude tenacior skill missing'
  Assert-FileExists (Join-Path $claude 'skills\.tenacior-managed') 'claude manifest missing'
  Assert-FileExists (Join-Path $claude 'CLAUDE.md') 'claude CLAUDE.md missing'
  Assert-Contains (Join-Path $claude 'CLAUDE.md') '<!-- tenacior:start -->' 'claude start marker missing'
  Assert-Contains (Join-Path $claude 'CLAUDE.md') '@AGENTS.md' 'claude AGENTS.md import missing'
  Assert-Contains (Join-Path $claude 'CLAUDE.md') '@AGENTS.local.md' 'claude AGENTS.local.md import missing'
  Assert-Contains (Join-Path $claude 'CLAUDE.md') '<!-- tenacior:end -->' 'claude end marker missing'
  if ($script:Failed -eq $before) { Pass 'claude fresh install' }

  $before = $script:Failed
  $existing = New-TestDir 'claude-existing'
  $existingMd = Join-Path $existing 'CLAUDE.md'
  [System.IO.File]::WriteAllText($existingMd, "# My rules`r`n`r`nBe nice.`r`n")
  $r = Invoke-Installer $copy @('claude', $existing)
  Assert-True ($r.ExitCode -eq 0) "claude existing install exited $($r.ExitCode): $($r.Output)"
  Assert-Contains $existingMd '# My rules' 'existing rules lost'
  Assert-Contains $existingMd 'Be nice.' 'existing content lost'
  Assert-Contains $existingMd '@AGENTS.md' 'import missing'
  Assert-OccurrenceCount $existingMd '<!-- tenacior:start -->' 1 'start marker count wrong'
  $content = Read-Text $existingMd
  Assert-True ($content.IndexOf('# My rules') -lt $content.IndexOf('<!-- tenacior:start -->')) 'block was not appended after existing content'
  $r = Invoke-Installer $copy @('claude', $existing)
  Assert-True ($r.ExitCode -eq 0) "claude second install exited $($r.ExitCode): $($r.Output)"
  Assert-OccurrenceCount $existingMd '<!-- tenacior:start -->' 1 'second run duplicated the block'
  Assert-OccurrenceCount $existingMd '@AGENTS.md' 1 'second run duplicated the import'
  Assert-Contains $existingMd '# My rules' 'second run lost existing content'
  if ($script:Failed -eq $before) { Pass 'claude preserves existing CLAUDE.md and is idempotent' }

  $before = $script:Failed
  $orphan = New-TestDir 'claude-orphan'
  $orphanMd = Join-Path $orphan 'CLAUDE.md'
  [System.IO.File]::WriteAllText($orphanMd, "<!-- tenacior:start -->`r`n")
  $r = Invoke-Installer $copy @('claude', $orphan)
  Assert-True ($r.ExitCode -ne 0) 'orphan start marker should fail'
  Assert-True ($r.Output.Contains('start marker but no end marker')) 'orphan start error missing'
  Assert-NotContains $orphanMd '@AGENTS.md' 'orphan start error should not write the block'
  [System.IO.File]::WriteAllText($orphanMd, "<!-- tenacior:end -->`r`n")
  $r = Invoke-Installer $copy @('claude', $orphan)
  Assert-True ($r.ExitCode -ne 0) 'orphan end marker should fail'
  Assert-True ($r.Output.Contains('end marker but no start marker')) 'orphan end error missing'
  if ($script:Failed -eq $before) { Pass 'claude orphan marker errors' }

  $before = $script:Failed
  $dirTarget = New-TestDir 'claude-md-dir'
  New-Item -ItemType Directory -Path (Join-Path $dirTarget 'CLAUDE.md') -Force | Out-Null
  $r = Invoke-Installer $copy @('claude', $dirTarget)
  Assert-True ($r.ExitCode -ne 0) 'CLAUDE.md directory should fail'
  Assert-True ($r.Output.Contains('could not write')) 'CLAUDE.md directory error missing'
  if ($script:Failed -eq $before) { Pass 'CLAUDE.md directory error' }

  $before = $script:Failed
  $readonly = New-TestDir 'claude-readonly'
  $readonlyMd = Join-Path $readonly 'CLAUDE.md'
  [System.IO.File]::WriteAllText($readonlyMd, "# My rules`r`n")
  Set-ItemProperty -LiteralPath $readonlyMd -Name IsReadOnly -Value $true
  try {
    $r = Invoke-Installer $copy @('claude', $readonly)
    Assert-True ($r.ExitCode -ne 0) 'read-only CLAUDE.md should fail'
    Assert-True ($r.Output.Contains('could not write')) 'read-only CLAUDE.md error missing'
  } finally {
    Set-ItemProperty -LiteralPath $readonlyMd -Name IsReadOnly -Value $false
  }
  if ($script:Failed -eq $before) { Pass 'read-only CLAUDE.md error' }

  $before = $script:Failed
  $copy = Copy-Repo 'repo-pi'
  $piTarget = New-TestDir 'pi'
  $r = Invoke-Installer $copy @('pi', $piTarget)
  Assert-True ($r.ExitCode -eq 0) "pi install exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('agent:  Pi')) 'pi banner missing'
  Assert-True ($r.Output.Contains('not present in repo; any existing APPEND_SYSTEM.md at the target is left untouched')) 'pi missing-local message'
  Assert-FileExists (Join-Path $piTarget 'AGENTS.md') 'pi AGENTS.md missing'
  Assert-NoFile (Join-Path $piTarget 'AGENTS.local.md') 'pi AGENTS.local.md should be absent'
  Assert-NoFile (Join-Path $piTarget 'APPEND_SYSTEM.md') 'pi APPEND_SYSTEM.md should be absent without a local profile'
  Assert-FileExists (Join-Path $piTarget 'skills\tenacior\SKILL.md') 'pi tenacior skill missing'
  Assert-FileExists (Join-Path $piTarget 'skills\.tenacior-managed') 'pi manifest missing'
  Assert-NoFile (Join-Path $piTarget 'CLAUDE.md') 'pi target should not get CLAUDE.md'
  Assert-True ((Read-Text (Join-Path $piTarget 'AGENTS.md')) -eq (Read-Text (Join-Path $copy 'protocol\AGENTS.md'))) 'pi AGENTS.md mismatch'
  if ($script:Failed -eq $before) { Pass 'pi fresh install' }

  $before = $script:Failed
  $copy = Copy-Repo 'repo-pi-profile' -WithLocalProfile -ProfileText 'unique pi profile marker'
  $piProfile = New-TestDir 'pi-profile'
  $r = Invoke-Installer $copy @('pi', $piProfile)
  Assert-True ($r.ExitCode -eq 0) "pi profile install exited $($r.ExitCode): $($r.Output)"
  $piAgents = Join-Path $piProfile 'AGENTS.md'
  $piAppend = Join-Path $piProfile 'APPEND_SYSTEM.md'
  Assert-FileExists $piAgents 'pi profile AGENTS.md missing'
  Assert-NotContains $piAgents 'unique pi profile marker' 'pi AGENTS.md should stay protocol-only'
  Assert-NoFile (Join-Path $piProfile 'AGENTS.local.md') 'pi AGENTS.local.md should be absent'
  Assert-FileExists $piAppend 'pi APPEND_SYSTEM.md missing'
  Assert-Contains $piAppend '<!-- Managed by the Tenacior installer. Edit protocol/AGENTS.local.md instead. -->' 'pi APPEND_SYSTEM.md header missing'
  Assert-Contains $piAppend 'unique pi profile marker' 'pi local profile marker missing'
  Assert-OccurrenceCount $piAppend '<!-- Managed by the Tenacior installer. Edit protocol/AGENTS.local.md instead. -->' 1 'pi header count wrong'
  Assert-True ($r.Output.Contains('APPEND_SYSTEM.md  written (local profile,')) 'pi profile written message missing'
  Assert-True ((Read-Text $piAgents) -eq (Read-Text (Join-Path $copy 'protocol\AGENTS.md'))) 'pi AGENTS.md should stay protocol-only'
  $r = Invoke-Installer $copy @('pi', $piProfile)
  Assert-True ($r.ExitCode -eq 0) "pi second install exited $($r.ExitCode): $($r.Output)"
  Assert-OccurrenceCount $piAppend '<!-- Managed by the Tenacior installer. Edit protocol/AGENTS.local.md instead. -->' 1 'second run duplicated the header'
  Assert-OccurrenceCount $piAppend 'unique pi profile marker' 1 'second run duplicated the profile'
  if ($script:Failed -eq $before) { Pass 'pi writes local profile to APPEND_SYSTEM.md' }

  $before = $script:Failed
  $piForeign = New-TestDir 'pi-foreign'
  $piForeignAppend = Join-Path $piForeign 'APPEND_SYSTEM.md'
  [System.IO.File]::WriteAllText($piForeignAppend, "my own system instructions`r`n")
  $r = Invoke-Installer $copy @('pi', $piForeign)
  Assert-True ($r.ExitCode -eq 0) "pi foreign APPEND_SYSTEM.md exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('already exists and is not managed by Tenacior')) 'pi foreign warning missing'
  Assert-Contains $piForeignAppend 'my own system instructions' 'pi foreign content lost'
  Assert-NotContains $piForeignAppend 'unique pi profile marker' 'pi foreign file got the local profile'
  Assert-NotContains $piForeignAppend '<!-- Managed by the Tenacior installer.' 'pi foreign file got the managed header'
  Assert-FileExists (Join-Path $piForeign 'AGENTS.md') 'pi foreign target AGENTS.md missing'
  if ($script:Failed -eq $before) { Pass 'pi preserves foreign APPEND_SYSTEM.md' }

  $before = $script:Failed
  $piDir = New-TestDir 'pi-append-dir'
  New-Item -ItemType Directory -Path (Join-Path $piDir 'APPEND_SYSTEM.md') -Force | Out-Null
  $r = Invoke-Installer $copy @('pi', $piDir)
  Assert-True ($r.ExitCode -eq 0) "pi APPEND_SYSTEM.md directory exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('is a directory; the local profile was not installed')) 'pi directory warning missing'
  Assert-FileExists (Join-Path $piDir 'AGENTS.md') 'pi directory target AGENTS.md missing'
  if ($script:Failed -eq $before) { Pass 'pi APPEND_SYSTEM.md directory warning' }

  $before = $script:Failed
  $piOverride = New-TestDir 'pi-override'
  $piOverrideMd = Join-Path $piOverride 'AGENTS.override.md'
  [System.IO.File]::WriteAllText($piOverrideMd, "my override`r`n")
  $r = Invoke-Installer $copy @('pi', $piOverride)
  Assert-True ($r.ExitCode -eq 0) "pi override exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('AGENTS.override.md exists; Pi reads it instead of AGENTS.md')) 'pi override warning missing'
  Assert-Contains $piOverrideMd 'my override' 'pi override content lost'
  Assert-FileExists (Join-Path $piOverride 'AGENTS.md') 'pi override target AGENTS.md missing'
  if ($script:Failed -eq $before) { Pass 'pi AGENTS.override.md warning' }

  $before = $script:Failed
  $copyPiNoLocal = Copy-Repo 'repo-pi-nolocal'
  $piNoLocal = New-TestDir 'pi-nolocal'
  $piNoLocalAppend = Join-Path $piNoLocal 'APPEND_SYSTEM.md'
  [System.IO.File]::WriteAllText($piNoLocalAppend, "keep me`r`n")
  $expectedPiNoLocal = [System.IO.File]::ReadAllText($piNoLocalAppend)
  $r = Invoke-Installer $copyPiNoLocal @('pi', $piNoLocal)
  Assert-True ($r.ExitCode -eq 0) "pi missing-local install exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('not present in repo; any existing APPEND_SYSTEM.md at the target is left untouched')) 'pi missing-local message'
  Assert-True ((Read-Text $piNoLocalAppend) -eq $expectedPiNoLocal) 'pi target APPEND_SYSTEM.md was modified'
  Assert-FileExists (Join-Path $piNoLocal 'AGENTS.md') 'pi missing-local AGENTS.md missing'
  Assert-True ((Read-Text (Join-Path $piNoLocal 'AGENTS.md')) -eq (Read-Text (Join-Path $copyPiNoLocal 'protocol\AGENTS.md'))) 'pi missing-local AGENTS.md mismatch'
  if ($script:Failed -eq $before) { Pass 'pi missing local profile leaves APPEND_SYSTEM.md untouched' }

  $before = $script:Failed
  $copy = Copy-Repo 'repo-hermes'
  $hermes = New-TestDir 'hermes'
  $hermesSoul = Join-Path $hermes 'SOUL.md'
  [System.IO.File]::WriteAllText($hermesSoul, "# My identity`r`n`r`nStay calm.`r`n")
  $r = Invoke-Installer $copy @('hermes', $hermes)
  Assert-True ($r.ExitCode -eq 0) "hermes install exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('agent:  Hermes')) 'hermes banner missing'
  Assert-NoFile (Join-Path $hermes 'AGENTS.md') 'hermes AGENTS.md should be absent'
  Assert-NoFile (Join-Path $hermes 'AGENTS.local.md') 'hermes AGENTS.local.md should be absent'
  Assert-Contains $hermesSoul '# My identity' 'hermes existing SOUL content lost'
  Assert-Contains $hermesSoul 'Stay calm.' 'hermes existing SOUL content lost'
  Assert-Contains $hermesSoul '<!-- tenacior:start -->' 'hermes protocol start marker missing'
  Assert-Contains $hermesSoul '<!-- tenacior:end -->' 'hermes protocol end marker missing'
  Assert-Contains $hermesSoul 'Mandatory workflow, in order:' 'hermes protocol text missing'
  Assert-NotContains $hermesSoul '<!-- tenacior:local:start -->' 'hermes local block should be absent'
  Assert-OccurrenceCount $hermesSoul '<!-- tenacior:start -->' 1 'hermes start marker count wrong'
  $soulContent = Read-Text $hermesSoul
  Assert-True ($soulContent.IndexOf('# My identity') -lt $soulContent.IndexOf('<!-- tenacior:start -->')) 'hermes protocol block was not appended after existing content'
  Assert-FileExists (Join-Path $hermes 'skills\tenacior\SKILL.md') 'hermes tenacior skill missing'
  Assert-FileExists (Join-Path $hermes 'skills\.tenacior-managed') 'hermes manifest missing'
  Assert-NoFile (Join-Path $hermes 'CLAUDE.md') 'hermes target should not get CLAUDE.md'
  Assert-True ($r.Output.Contains('SOUL.md  Tenacior protocol block added')) 'hermes protocol block message missing'
  Assert-True ($r.Output.Contains('not present in repo; any existing local profile block in SOUL.md is left untouched')) 'hermes missing-local message missing'
  if ($script:Failed -eq $before) { Pass 'hermes fresh install' }

  $before = $script:Failed
  $copy = Copy-Repo 'repo-hermes-profile' -WithLocalProfile -ProfileText 'unique hermes profile marker'
  $hermesProfile = New-TestDir 'hermes-profile'
  $hermesProfileSoul = Join-Path $hermesProfile 'SOUL.md'
  [System.IO.File]::WriteAllText($hermesProfileSoul, "# My identity`r`n")
  $r = Invoke-Installer $copy @('hermes', $hermesProfile)
  Assert-True ($r.ExitCode -eq 0) "hermes profile install exited $($r.ExitCode): $($r.Output)"
  Assert-FileExists $hermesProfileSoul 'hermes profile SOUL.md missing'
  Assert-Contains $hermesProfileSoul 'unique hermes profile marker' 'hermes local profile marker missing'
  Assert-Contains $hermesProfileSoul '<!-- tenacior:local:start -->' 'hermes local profile start marker missing'
  Assert-Contains $hermesProfileSoul '<!-- tenacior:local:end -->' 'hermes local profile end marker missing'
  Assert-OccurrenceCount $hermesProfileSoul 'unique hermes profile marker' 1 'hermes local profile marker count wrong'
  Assert-NoFile (Join-Path $hermesProfile 'AGENTS.local.md') 'hermes AGENTS.local.md should be absent'
  Assert-True ($r.Output.Contains('SOUL.md  local profile block added')) 'hermes local profile block message missing'
  if ($script:Failed -eq $before) { Pass 'hermes writes local profile to SOUL.md' }

  $before = $script:Failed
  $hermesExisting = New-TestDir 'hermes-existing'
  $hermesExistingSoul = Join-Path $hermesExisting 'SOUL.md'
  [System.IO.File]::WriteAllText($hermesExistingSoul, "# My identity`r`n`r`nStay calm.`r`n")
  $r = Invoke-Installer $copy @('hermes', $hermesExisting)
  Assert-True ($r.ExitCode -eq 0) "hermes existing install exited $($r.ExitCode): $($r.Output)"
  [System.IO.File]::AppendAllText($hermesExistingSoul, "`r`n# After block`r`nkeep after`r`n")
  $r = Invoke-Installer $copy @('hermes', $hermesExisting)
  Assert-True ($r.ExitCode -eq 0) "hermes second install exited $($r.ExitCode): $($r.Output)"
  Assert-OccurrenceCount $hermesExistingSoul '<!-- tenacior:start -->' 1 'hermes start marker duplicated'
  Assert-OccurrenceCount $hermesExistingSoul '<!-- tenacior:end -->' 1 'hermes end marker duplicated'
  Assert-OccurrenceCount $hermesExistingSoul '<!-- tenacior:local:start -->' 1 'hermes local start marker duplicated'
  Assert-OccurrenceCount $hermesExistingSoul '<!-- tenacior:local:end -->' 1 'hermes local end marker duplicated'
  Assert-OccurrenceCount $hermesExistingSoul 'unique hermes profile marker' 1 'hermes local profile duplicated'
  Assert-OccurrenceCount $hermesExistingSoul 'Mandatory workflow, in order:' 1 'hermes protocol text duplicated'
  Assert-Contains $hermesExistingSoul '# My identity' 'hermes second run lost existing content'
  Assert-Contains $hermesExistingSoul 'keep after' 'hermes second run lost after content'
  $content = Read-Text $hermesExistingSoul
  Assert-True ($content.IndexOf('<!-- tenacior:local:end -->') -lt $content.IndexOf('keep after')) 'hermes block was not replaced in place'
  Assert-True ($r.Output.Contains('SOUL.md  Tenacior protocol block updated')) 'hermes update message missing'
  Assert-True ($r.Output.Contains('SOUL.md  local profile block updated')) 'hermes local update message missing'
  if ($script:Failed -eq $before) { Pass 'hermes preserves existing SOUL.md and updates blocks in place' }

  $before = $script:Failed
  $copyHermesNoLocal = Copy-Repo 'repo-hermes-nolocal'
  $hermesNoLocal = New-TestDir 'hermes-nolocal'
  $hermesNoLocalSoul = Join-Path $hermesNoLocal 'SOUL.md'
  [System.IO.File]::WriteAllText($hermesNoLocalSoul, "# My identity`r`n")
  $r = Invoke-Installer $copy @('hermes', $hermesNoLocal)
  Assert-True ($r.ExitCode -eq 0) "hermes nolocal seed exited $($r.ExitCode): $($r.Output)"
  $r = Invoke-Installer $copyHermesNoLocal @('hermes', $hermesNoLocal)
  Assert-True ($r.ExitCode -eq 0) "hermes nolocal install exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('not present in repo; any existing local profile block in SOUL.md is left untouched')) 'hermes nolocal message missing'
  Assert-Contains $hermesNoLocalSoul 'unique hermes profile marker' 'hermes nolocal local profile lost'
  Assert-OccurrenceCount $hermesNoLocalSoul '<!-- tenacior:local:start -->' 1 'hermes nolocal local marker count wrong'
  Assert-OccurrenceCount $hermesNoLocalSoul '<!-- tenacior:start -->' 1 'hermes nolocal protocol marker count wrong'
  if ($script:Failed -eq $before) { Pass 'hermes missing local profile leaves existing local block untouched' }

  $before = $script:Failed
  $hermesMissing = New-TestDir 'hermes-missing'
  $r = Invoke-Installer $copyHermesNoLocal @('hermes', $hermesMissing)
  Assert-True ($r.ExitCode -eq 0) "hermes missing SOUL exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('not found; Hermes seeds SOUL.md on first run')) 'hermes missing SOUL warning missing'
  Assert-NoFile (Join-Path $hermesMissing 'SOUL.md') 'hermes missing SOUL should not be created'
  Assert-FileExists (Join-Path $hermesMissing 'skills\tenacior\SKILL.md') 'hermes missing SOUL skills missing'
  if ($script:Failed -eq $before) { Pass 'hermes missing SOUL.md warns and skips protocol' }

  $before = $script:Failed
  $hermesEmpty = New-TestDir 'hermes-empty'
  $hermesEmptySoul = Join-Path $hermesEmpty 'SOUL.md'
  [System.IO.File]::WriteAllText($hermesEmptySoul, '')
  $r = Invoke-Installer $copyHermesNoLocal @('hermes', $hermesEmpty)
  Assert-True ($r.ExitCode -eq 0) "hermes empty SOUL exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('is empty; Hermes falls back to its default identity')) 'hermes empty SOUL warning missing'
  Assert-True ((Read-Text $hermesEmptySoul).Length -eq 0) 'hermes empty SOUL.md was modified'
  Assert-FileExists (Join-Path $hermesEmpty 'skills\tenacior\SKILL.md') 'hermes empty SOUL skills missing'
  [System.IO.File]::WriteAllText($hermesEmptySoul, "  `r`n`t`r`n")
  $expectedWhitespace = [System.IO.File]::ReadAllText($hermesEmptySoul)
  $r = Invoke-Installer $copyHermesNoLocal @('hermes', $hermesEmpty)
  Assert-True ($r.ExitCode -eq 0) "hermes whitespace SOUL exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('is empty; Hermes falls back to its default identity')) 'hermes whitespace SOUL warning missing'
  Assert-True ((Read-Text $hermesEmptySoul) -eq $expectedWhitespace) 'hermes whitespace SOUL.md was modified'
  if ($script:Failed -eq $before) { Pass 'hermes empty SOUL.md warns and skips protocol' }

  $before = $script:Failed
  $hermesDir = New-TestDir 'hermes-soul-dir'
  New-Item -ItemType Directory -Path (Join-Path $hermesDir 'SOUL.md') -Force | Out-Null
  $r = Invoke-Installer $copyHermesNoLocal @('hermes', $hermesDir)
  Assert-True ($r.ExitCode -eq 0) "hermes SOUL directory exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('is a directory; Hermes expects a file there')) 'hermes SOUL directory warning missing'
  Assert-FileExists (Join-Path $hermesDir 'skills\tenacior\SKILL.md') 'hermes SOUL directory skills missing'
  if ($script:Failed -eq $before) { Pass 'hermes SOUL.md directory warning' }

  $before = $script:Failed
  $hermesOrphan = New-TestDir 'hermes-orphan'
  $hermesOrphanSoul = Join-Path $hermesOrphan 'SOUL.md'
  [System.IO.File]::WriteAllText($hermesOrphanSoul, "<!-- tenacior:start -->`r`n")
  $r = Invoke-Installer $copyHermesNoLocal @('hermes', $hermesOrphan)
  Assert-True ($r.ExitCode -ne 0) 'hermes orphan start marker should fail'
  Assert-True ($r.Output.Contains('Tenacior protocol start marker but no end marker')) 'hermes orphan start error missing'
  Assert-NotContains $hermesOrphanSoul 'Mandatory workflow, in order:' 'hermes orphan start wrote protocol'
  [System.IO.File]::WriteAllText($hermesOrphanSoul, "<!-- tenacior:end -->`r`n")
  $r = Invoke-Installer $copyHermesNoLocal @('hermes', $hermesOrphan)
  Assert-True ($r.ExitCode -ne 0) 'hermes orphan end marker should fail'
  Assert-True ($r.Output.Contains('Tenacior protocol end marker but no start marker')) 'hermes orphan end error missing'
  [System.IO.File]::WriteAllText($hermesOrphanSoul, "<!-- tenacior:end -->`r`n<!-- tenacior:start -->`r`n")
  $r = Invoke-Installer $copyHermesNoLocal @('hermes', $hermesOrphan)
  Assert-True ($r.ExitCode -ne 0) 'hermes end-before-start should fail'
  Assert-True ($r.Output.Contains('end marker before the start marker')) 'hermes end-before-start error missing'
  [System.IO.File]::WriteAllText($hermesOrphanSoul, "# Identity`r`n<!-- tenacior:local:start -->`r`n")
  $r = Invoke-Installer $copy @('hermes', $hermesOrphan)
  Assert-True ($r.ExitCode -ne 0) 'hermes local orphan marker should fail'
  Assert-True ($r.Output.Contains('Tenacior local profile start marker but no end marker')) 'hermes local orphan error missing'
  [System.IO.File]::WriteAllText($hermesOrphanSoul, "# Identity`r`nfoo <!-- tenacior:start --> bar`r`nbaz <!-- tenacior:end --> qux`r`n")
  $r = Invoke-Installer $copyHermesNoLocal @('hermes', $hermesOrphan)
  Assert-True ($r.ExitCode -ne 0) 'hermes inline markers should fail'
  Assert-True ($r.Output.Contains('not on its own line')) 'hermes inline marker error missing'
  [System.IO.File]::WriteAllText($hermesOrphanSoul, "<!-- tenacior:start -->`r`nold content`r`n<!-- tenacior:end --> trailing`r`nkeep tail`r`n")
  $r = Invoke-Installer $copyHermesNoLocal @('hermes', $hermesOrphan)
  Assert-True ($r.ExitCode -ne 0) 'hermes trailing end marker should fail'
  Assert-True ($r.Output.Contains('not on its own line')) 'hermes trailing end marker error missing'
  Assert-Contains $hermesOrphanSoul 'old content' 'hermes trailing end marker lost content'
  Assert-Contains $hermesOrphanSoul 'keep tail' 'hermes trailing end marker lost tail'
  if ($script:Failed -eq $before) { Pass 'hermes marker errors' }

  $before = $script:Failed
  $hermesReadOnly = New-TestDir 'hermes-readonly'
  $hermesReadOnlySoul = Join-Path $hermesReadOnly 'SOUL.md'
  [System.IO.File]::WriteAllText($hermesReadOnlySoul, "# My identity`r`n")
  Set-ItemProperty -LiteralPath $hermesReadOnlySoul -Name IsReadOnly -Value $true
  try {
    $r = Invoke-Installer $copyHermesNoLocal @('hermes', $hermesReadOnly)
    Assert-True ($r.ExitCode -ne 0) 'read-only SOUL.md should fail'
    Assert-True ($r.Output.Contains('could not write')) 'read-only SOUL.md error missing'
    Assert-NotContains $hermesReadOnlySoul '<!-- tenacior:start -->' 'read-only SOUL.md was modified'
  } finally {
    Set-ItemProperty -LiteralPath $hermesReadOnlySoul -Name IsReadOnly -Value $false
  }
  if ($script:Failed -eq $before) { Pass 'hermes read-only SOUL.md error' }

  $before = $script:Failed
  $hermesCrlf = New-TestDir 'hermes-crlf'
  $hermesCrlfSoul = Join-Path $hermesCrlf 'SOUL.md'
  [System.IO.File]::WriteAllText($hermesCrlfSoul, "# My identity`r`n")
  $r = Invoke-Installer $copyHermesNoLocal @('hermes', $hermesCrlf)
  Assert-True ($r.ExitCode -eq 0) "hermes crlf seed exited $($r.ExitCode): $($r.Output)"
  [System.IO.File]::AppendAllText($hermesCrlfSoul, "# After`r`n")
  $r = Invoke-Installer $copyHermesNoLocal @('hermes', $hermesCrlf)
  Assert-True ($r.ExitCode -eq 0) "hermes crlf update exited $($r.ExitCode): $($r.Output)"
  Assert-OccurrenceCount $hermesCrlfSoul '<!-- tenacior:start -->' 1 'hermes crlf start marker count wrong'
  Assert-OccurrenceCount $hermesCrlfSoul '<!-- tenacior:end -->' 1 'hermes crlf end marker count wrong'
  Assert-Contains $hermesCrlfSoul '# After' 'hermes crlf after content lost'
  Assert-Contains $hermesCrlfSoul 'Mandatory workflow, in order:' 'hermes crlf protocol text missing'
  if ($script:Failed -eq $before) { Pass 'hermes updates CRLF SOUL.md blocks' }

  $before = $script:Failed
  $hermesSpace = Join-Path $TempRoot 'hermes with space'
  New-Item -ItemType Directory -Path $hermesSpace -Force | Out-Null
  $hermesSpaceSoul = Join-Path $hermesSpace 'SOUL.md'
  [System.IO.File]::WriteAllText($hermesSpaceSoul, "# My identity`r`n")
  $r = Invoke-Installer $copyHermesNoLocal @('hermes', $hermesSpace)
  Assert-True ($r.ExitCode -eq 0) "hermes space path exited $($r.ExitCode): $($r.Output)"
  Assert-Contains $hermesSpaceSoul '<!-- tenacior:start -->' 'hermes space SOUL block missing'
  Assert-FileExists (Join-Path $hermesSpace 'skills\tenacior\SKILL.md') 'hermes space skills missing'
  if ($script:Failed -eq $before) { Pass 'hermes target path with spaces' }

  $before = $script:Failed
  $copy = Copy-Repo 'repo-opencode'
  $opencode = New-TestDir 'opencode'
  $r = Invoke-Installer $copy @('opencode', $opencode)
  Assert-True ($r.ExitCode -eq 0) "opencode install exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('agent:  OpenCode')) 'opencode banner missing'
  Assert-True ($r.Output.Contains('AGENTS.md  Tenacior protocol block added')) 'opencode protocol block message missing'
  Assert-True ($r.Output.Contains('not present in repo; any existing local profile block in AGENTS.md is left untouched')) 'opencode missing-local message missing'
  $opencodeAgents = Join-Path $opencode 'AGENTS.md'
  Assert-FileExists $opencodeAgents 'opencode AGENTS.md missing'
  Assert-NoFile (Join-Path $opencode 'AGENTS.local.md') 'opencode AGENTS.local.md should be absent'
  Assert-NoFile (Join-Path $opencode 'CLAUDE.md') 'opencode target should not get CLAUDE.md'
  Assert-FileExists (Join-Path $opencode 'skills\tenacior\SKILL.md') 'opencode tenacior skill missing'
  Assert-FileExists (Join-Path $opencode 'skills\.tenacior-managed') 'opencode manifest missing'
  Assert-Contains $opencodeAgents '<!-- tenacior:start -->' 'opencode protocol start marker missing'
  Assert-Contains $opencodeAgents '<!-- tenacior:end -->' 'opencode protocol end marker missing'
  Assert-Contains $opencodeAgents 'Mandatory workflow, in order:' 'opencode protocol text missing'
  Assert-NotContains $opencodeAgents '<!-- tenacior:local:start -->' 'opencode local block should be absent'
  Assert-OccurrenceCount $opencodeAgents '<!-- tenacior:start -->' 1 'opencode start marker count wrong'
  Assert-OccurrenceCount $opencodeAgents '<!-- tenacior:end -->' 1 'opencode end marker count wrong'
  $opencodeAgentsContent = Read-Text $opencodeAgents
  Assert-True ($null -ne $opencodeAgentsContent -and $opencodeAgentsContent.StartsWith('<!-- tenacior:start -->')) 'opencode AGENTS.md does not start with the protocol block'
  if ($script:Failed -eq $before) { Pass 'opencode fresh install' }

  $before = $script:Failed
  $opencodeEmpty = New-TestDir 'opencode-empty'
  $opencodeEmptyAgents = Join-Path $opencodeEmpty 'AGENTS.md'
  [System.IO.File]::WriteAllText($opencodeEmptyAgents, '')
  $r = Invoke-Installer $copy @('opencode', $opencodeEmpty)
  Assert-True ($r.ExitCode -eq 0) "opencode empty AGENTS.md exited $($r.ExitCode): $($r.Output)"
  $opencodeEmptyContent = Read-Text $opencodeEmptyAgents
  Assert-True ($null -ne $opencodeEmptyContent -and $opencodeEmptyContent.StartsWith('<!-- tenacior:start -->')) 'opencode empty AGENTS.md does not start with the protocol block'
  Assert-Contains $opencodeEmptyAgents 'Mandatory workflow, in order:' 'opencode empty AGENTS.md protocol text missing'
  Assert-OccurrenceCount $opencodeEmptyAgents '<!-- tenacior:start -->' 1 'opencode empty start marker count wrong'
  if ($script:Failed -eq $before) { Pass 'opencode writes blocks into empty AGENTS.md' }

  $before = $script:Failed
  $copy = Copy-Repo 'repo-opencode-profile' -WithLocalProfile -ProfileText 'unique opencode profile marker'
  $opencodeProfile = New-TestDir 'opencode-profile'
  $r = Invoke-Installer $copy @('opencode', $opencodeProfile)
  Assert-True ($r.ExitCode -eq 0) "opencode profile install exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('AGENTS.md  local profile block added')) 'opencode local profile block message missing'
  $opencodeProfileAgents = Join-Path $opencodeProfile 'AGENTS.md'
  Assert-FileExists $opencodeProfileAgents 'opencode profile AGENTS.md missing'
  Assert-NoFile (Join-Path $opencodeProfile 'AGENTS.local.md') 'opencode AGENTS.local.md should be absent'
  Assert-Contains $opencodeProfileAgents 'unique opencode profile marker' 'opencode local profile marker missing'
  Assert-Contains $opencodeProfileAgents '<!-- tenacior:local:start -->' 'opencode local profile start marker missing'
  Assert-Contains $opencodeProfileAgents '<!-- tenacior:local:end -->' 'opencode local profile end marker missing'
  Assert-OccurrenceCount $opencodeProfileAgents 'unique opencode profile marker' 1 'opencode local profile marker count wrong'
  [System.IO.File]::WriteAllText((Join-Path $copy 'protocol\AGENTS.local.md'), "updated opencode profile marker`r`n")
  $r = Invoke-Installer $copy @('opencode', $opencodeProfile)
  Assert-True ($r.ExitCode -eq 0) "opencode profile update exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('AGENTS.md  local profile block updated')) 'opencode local profile update message missing'
  Assert-Contains $opencodeProfileAgents 'updated opencode profile marker' 'opencode updated profile marker missing'
  Assert-NotContains $opencodeProfileAgents 'unique opencode profile marker' 'opencode old profile marker remains'
  Assert-OccurrenceCount $opencodeProfileAgents 'updated opencode profile marker' 1 'opencode updated profile marker count wrong'
  Assert-OccurrenceCount $opencodeProfileAgents '<!-- tenacior:local:start -->' 1 'opencode local profile start marker duplicated'
  if ($script:Failed -eq $before) { Pass 'opencode writes and updates local profile block in AGENTS.md' }

  $before = $script:Failed
  $opencodeExisting = New-TestDir 'opencode-existing'
  $opencodeExistingAgents = Join-Path $opencodeExisting 'AGENTS.md'
  [System.IO.File]::WriteAllText($opencodeExistingAgents, "# My rules`r`n`r`nStay calm.`r`n")
  $r = Invoke-Installer $copy @('opencode', $opencodeExisting)
  Assert-True ($r.ExitCode -eq 0) "opencode existing install exited $($r.ExitCode): $($r.Output)"
  Assert-Contains $opencodeExistingAgents '# My rules' 'opencode existing content lost'
  Assert-Contains $opencodeExistingAgents 'Stay calm.' 'opencode existing content lost'
  Assert-Contains $opencodeExistingAgents 'updated opencode profile marker' 'opencode existing profile missing'
  Assert-OccurrenceCount $opencodeExistingAgents '<!-- tenacior:start -->' 1 'opencode existing start marker count wrong'
  $content = Read-Text $opencodeExistingAgents
  Assert-True ($content.IndexOf('# My rules') -lt $content.IndexOf('<!-- tenacior:start -->')) 'opencode protocol block was not appended after existing content'
  [System.IO.File]::AppendAllText($opencodeExistingAgents, "`r`n# After block`r`nkeep after`r`n")
  $r = Invoke-Installer $copy @('opencode', $opencodeExisting)
  Assert-True ($r.ExitCode -eq 0) "opencode second install exited $($r.ExitCode): $($r.Output)"
  Assert-OccurrenceCount $opencodeExistingAgents '<!-- tenacior:start -->' 1 'opencode second run duplicated start marker'
  Assert-OccurrenceCount $opencodeExistingAgents '<!-- tenacior:end -->' 1 'opencode second run duplicated end marker'
  Assert-OccurrenceCount $opencodeExistingAgents '<!-- tenacior:local:start -->' 1 'opencode second run duplicated local start marker'
  Assert-OccurrenceCount $opencodeExistingAgents '<!-- tenacior:local:end -->' 1 'opencode second run duplicated local end marker'
  Assert-OccurrenceCount $opencodeExistingAgents 'updated opencode profile marker' 1 'opencode second run duplicated profile'
  Assert-OccurrenceCount $opencodeExistingAgents 'Mandatory workflow, in order:' 1 'opencode second run duplicated protocol'
  Assert-Contains $opencodeExistingAgents '# My rules' 'opencode second run lost existing content'
  Assert-Contains $opencodeExistingAgents 'keep after' 'opencode second run lost after content'
  $content = Read-Text $opencodeExistingAgents
  Assert-True ($content.IndexOf('<!-- tenacior:local:end -->') -lt $content.IndexOf('keep after')) 'opencode block was not replaced in place'
  Assert-True ($r.Output.Contains('AGENTS.md  Tenacior protocol block updated')) 'opencode update message missing'
  Assert-True ($r.Output.Contains('AGENTS.md  local profile block updated')) 'opencode local update message missing'
  if ($script:Failed -eq $before) { Pass 'opencode preserves existing AGENTS.md and updates blocks in place' }

  $before = $script:Failed
  $copyOpenCodeNoLocal = Copy-Repo 'repo-opencode-nolocal'
  $opencodeNoLocal = New-TestDir 'opencode-nolocal'
  $opencodeNoLocalAgents = Join-Path $opencodeNoLocal 'AGENTS.md'
  $r = Invoke-Installer $copy @('opencode', $opencodeNoLocal)
  Assert-True ($r.ExitCode -eq 0) "opencode nolocal seed exited $($r.ExitCode): $($r.Output)"
  $r = Invoke-Installer $copyOpenCodeNoLocal @('opencode', $opencodeNoLocal)
  Assert-True ($r.ExitCode -eq 0) "opencode nolocal install exited $($r.ExitCode): $($r.Output)"
  Assert-True ($r.Output.Contains('not present in repo; any existing local profile block in AGENTS.md is left untouched')) 'opencode nolocal message missing'
  Assert-Contains $opencodeNoLocalAgents 'updated opencode profile marker' 'opencode nolocal local profile lost'
  Assert-OccurrenceCount $opencodeNoLocalAgents '<!-- tenacior:local:start -->' 1 'opencode nolocal local marker count wrong'
  Assert-OccurrenceCount $opencodeNoLocalAgents '<!-- tenacior:start -->' 1 'opencode nolocal protocol marker count wrong'
  if ($script:Failed -eq $before) { Pass 'opencode missing local profile leaves existing local block untouched' }

  $before = $script:Failed
  $opencodeOrphan = New-TestDir 'opencode-orphan'
  $opencodeOrphanAgents = Join-Path $opencodeOrphan 'AGENTS.md'
  [System.IO.File]::WriteAllText($opencodeOrphanAgents, "<!-- tenacior:start -->`r`n")
  $r = Invoke-Installer $copyOpenCodeNoLocal @('opencode', $opencodeOrphan)
  Assert-True ($r.ExitCode -ne 0) 'opencode orphan start marker should fail'
  Assert-True ($r.Output.Contains('Tenacior protocol start marker but no end marker')) 'opencode orphan start error missing'
  Assert-NotContains $opencodeOrphanAgents 'Mandatory workflow, in order:' 'opencode orphan start wrote protocol'
  [System.IO.File]::WriteAllText($opencodeOrphanAgents, "<!-- tenacior:end -->`r`n")
  $r = Invoke-Installer $copyOpenCodeNoLocal @('opencode', $opencodeOrphan)
  Assert-True ($r.ExitCode -ne 0) 'opencode orphan end marker should fail'
  Assert-True ($r.Output.Contains('Tenacior protocol end marker but no start marker')) 'opencode orphan end error missing'
  [System.IO.File]::WriteAllText($opencodeOrphanAgents, "<!-- tenacior:end -->`r`n<!-- tenacior:start -->`r`n")
  $r = Invoke-Installer $copyOpenCodeNoLocal @('opencode', $opencodeOrphan)
  Assert-True ($r.ExitCode -ne 0) 'opencode end-before-start should fail'
  Assert-True ($r.Output.Contains('end marker before the start marker')) 'opencode end-before-start error missing'
  [System.IO.File]::WriteAllText($opencodeOrphanAgents, "# Rules`r`n<!-- tenacior:local:start -->`r`n")
  $r = Invoke-Installer $copy @('opencode', $opencodeOrphan)
  Assert-True ($r.ExitCode -ne 0) 'opencode local orphan marker should fail'
  Assert-True ($r.Output.Contains('Tenacior local profile start marker but no end marker')) 'opencode local orphan error missing'
  [System.IO.File]::WriteAllText($opencodeOrphanAgents, "# Rules`r`nfoo <!-- tenacior:start --> bar`r`nbaz <!-- tenacior:end --> qux`r`n")
  $r = Invoke-Installer $copyOpenCodeNoLocal @('opencode', $opencodeOrphan)
  Assert-True ($r.ExitCode -ne 0) 'opencode inline markers should fail'
  Assert-True ($r.Output.Contains('not on its own line')) 'opencode inline marker error missing'
  [System.IO.File]::WriteAllText($opencodeOrphanAgents, "<!-- tenacior:start -->`r`nold content`r`n<!-- tenacior:end --> trailing`r`nkeep tail`r`n")
  $r = Invoke-Installer $copyOpenCodeNoLocal @('opencode', $opencodeOrphan)
  Assert-True ($r.ExitCode -ne 0) 'opencode trailing end marker should fail'
  Assert-True ($r.Output.Contains('not on its own line')) 'opencode trailing end marker error missing'
  Assert-Contains $opencodeOrphanAgents 'old content' 'opencode trailing end marker lost content'
  Assert-Contains $opencodeOrphanAgents 'keep tail' 'opencode trailing end marker lost tail'
  if ($script:Failed -eq $before) { Pass 'opencode marker errors' }

  $before = $script:Failed
  $opencodeDir = New-TestDir 'opencode-agents-dir'
  New-Item -ItemType Directory -Path (Join-Path $opencodeDir 'AGENTS.md') -Force | Out-Null
  $r = Invoke-Installer $copyOpenCodeNoLocal @('opencode', $opencodeDir)
  Assert-True ($r.ExitCode -ne 0) 'opencode AGENTS.md directory should fail'
  Assert-True ($r.Output.Contains('is a directory; OpenCode expects AGENTS.md to be a file')) 'opencode AGENTS.md directory error missing'
  Assert-NoFile (Join-Path $opencodeDir 'skills') 'opencode directory error should not install skills'
  if ($script:Failed -eq $before) { Pass 'opencode AGENTS.md directory error' }

  $before = $script:Failed
  $opencodeReadOnly = New-TestDir 'opencode-readonly'
  $opencodeReadOnlyAgents = Join-Path $opencodeReadOnly 'AGENTS.md'
  [System.IO.File]::WriteAllText($opencodeReadOnlyAgents, "# My rules`r`n")
  Set-ItemProperty -LiteralPath $opencodeReadOnlyAgents -Name IsReadOnly -Value $true
  try {
    $r = Invoke-Installer $copyOpenCodeNoLocal @('opencode', $opencodeReadOnly)
    Assert-True ($r.ExitCode -ne 0) 'opencode read-only AGENTS.md should fail'
    Assert-True ($r.Output.Contains('could not write')) 'opencode read-only AGENTS.md error missing'
    Assert-NotContains $opencodeReadOnlyAgents '<!-- tenacior:start -->' 'opencode read-only AGENTS.md was modified'
  } finally {
    Set-ItemProperty -LiteralPath $opencodeReadOnlyAgents -Name IsReadOnly -Value $false
  }
  if ($script:Failed -eq $before) { Pass 'opencode read-only AGENTS.md error' }

  $before = $script:Failed
  $opencodeCrlf = New-TestDir 'opencode-crlf'
  $opencodeCrlfAgents = Join-Path $opencodeCrlf 'AGENTS.md'
  [System.IO.File]::WriteAllText($opencodeCrlfAgents, "# My rules`r`n")
  $r = Invoke-Installer $copyOpenCodeNoLocal @('opencode', $opencodeCrlf)
  Assert-True ($r.ExitCode -eq 0) "opencode crlf seed exited $($r.ExitCode): $($r.Output)"
  [System.IO.File]::AppendAllText($opencodeCrlfAgents, "# After`r`n")
  $r = Invoke-Installer $copyOpenCodeNoLocal @('opencode', $opencodeCrlf)
  Assert-True ($r.ExitCode -eq 0) "opencode crlf update exited $($r.ExitCode): $($r.Output)"
  Assert-OccurrenceCount $opencodeCrlfAgents '<!-- tenacior:start -->' 1 'opencode crlf start marker count wrong'
  Assert-OccurrenceCount $opencodeCrlfAgents '<!-- tenacior:end -->' 1 'opencode crlf end marker count wrong'
  Assert-Contains $opencodeCrlfAgents '# After' 'opencode crlf after content lost'
  Assert-Contains $opencodeCrlfAgents 'Mandatory workflow, in order:' 'opencode crlf protocol text missing'
  if ($script:Failed -eq $before) { Pass 'opencode updates CRLF AGENTS.md blocks' }

  $before = $script:Failed
  $opencodeSpace = Join-Path $TempRoot 'opencode with space'
  New-Item -ItemType Directory -Path $opencodeSpace -Force | Out-Null
  $r = Invoke-Installer $copyOpenCodeNoLocal @('opencode', $opencodeSpace)
  Assert-True ($r.ExitCode -eq 0) "opencode space path exited $($r.ExitCode): $($r.Output)"
  Assert-Contains (Join-Path $opencodeSpace 'AGENTS.md') '<!-- tenacior:start -->' 'opencode space AGENTS block missing'
  Assert-FileExists (Join-Path $opencodeSpace 'skills\tenacior\SKILL.md') 'opencode space skills missing'
  if ($script:Failed -eq $before) { Pass 'opencode target path with spaces' }

  $before = $script:Failed
  $copyNoLocal = Copy-Repo 'repo-nolocal'
  foreach ($agent in @('devin', 'claude')) {
    $target = New-TestDir "nolocal-$agent"
    $localPath = Join-Path $target 'AGENTS.local.md'
    [System.IO.File]::WriteAllText($localPath, "keep me`r`n")
    $expected = [System.IO.File]::ReadAllText($localPath)
    $r = Invoke-Installer $copyNoLocal @($agent, $target)
    Assert-True ($r.ExitCode -eq 0) "$agent missing-local install exited $($r.ExitCode): $($r.Output)"
    Assert-True ($r.Output.Contains('existing local profile at the target is left untouched')) "$agent missing-local message"
    Assert-True ((Read-Text $localPath) -eq $expected) "$agent target local profile was modified"
  }
  if ($script:Failed -eq $before) { Pass 'missing local profile leaves target untouched' }

  $before = $script:Failed
  $copyPlain = Copy-Repo 'repo-plain'
  foreach ($agent in @('devin', 'claude', 'pi', 'hermes', 'opencode')) {
    $target = New-TestDir "prune-$agent"
    $skills = Join-Path $target 'skills'
    foreach ($name in @('rigiity', 'stale-skill', 'user-skill')) {
      $dir = Join-Path $skills $name
      New-Item -ItemType Directory -Path $dir -Force | Out-Null
      [System.IO.File]::WriteAllText((Join-Path $dir 'SKILL.md'), "stub`r`n")
    }
    [System.IO.File]::WriteAllText((Join-Path $skills '.tenacior-managed'), "rigiity`r`nstale-skill`r`n")
    $r = Invoke-Installer $copyPlain @($agent, $target)
    Assert-True ($r.ExitCode -eq 0) "$agent prune install exited $($r.ExitCode): $($r.Output)"
    Assert-NoFile (Join-Path $skills 'rigiity') "$agent stale rigiity not pruned"
    Assert-NoFile (Join-Path $skills 'stale-skill') "$agent stale skill not pruned"
    Assert-FileExists (Join-Path $skills 'user-skill\SKILL.md') "$agent user skill was removed"
  }
  if ($script:Failed -eq $before) { Pass 'stale skill pruning keeps user skills' }

  $before = $script:Failed
  foreach ($agent in @('devin', 'claude', 'pi', 'hermes', 'opencode')) {
    $target = New-TestDir "migrate-$agent"
    $skills = Join-Path $target 'skills'
    $oldSkill = Join-Path $skills 'rigiity'
    New-Item -ItemType Directory -Path $oldSkill -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $oldSkill 'SKILL.md'), "stub`r`n")
    [System.IO.File]::WriteAllText((Join-Path $skills '.rigiity-managed'), "rigiity`r`n")
    $r = Invoke-Installer $copyPlain @($agent, $target)
    Assert-True ($r.ExitCode -eq 0) "$agent migration install exited $($r.ExitCode): $($r.Output)"
    Assert-NoFile (Join-Path $skills '.rigiity-managed') "$agent old manifest not removed"
    Assert-FileExists (Join-Path $skills '.tenacior-managed') "$agent new manifest missing"
    Assert-NoFile $oldSkill "$agent old rigiity skill not pruned"
    Assert-FileExists (Join-Path $skills 'tenacior\SKILL.md') "$agent tenacior skill missing"
  }
  if ($script:Failed -eq $before) { Pass 'old manifest migration' }

  $before = $script:Failed
  $fakeAppData = New-TestDir 'default-appdata'
  $fakeUserProfile = New-TestDir 'default-userprofile'
  $fakeClaudeConfig = New-TestDir 'default-claude-config'
  $oldAppData = $env:APPDATA
  $oldUserProfile = $env:USERPROFILE
  $oldClaudeConfig = $env:CLAUDE_CONFIG_DIR
  try {
    $env:APPDATA = $fakeAppData
    $env:USERPROFILE = $fakeUserProfile
    Remove-Item Env:CLAUDE_CONFIG_DIR -ErrorAction SilentlyContinue
    $r = Invoke-Installer $copyPlain @('devin')
    Assert-True ($r.ExitCode -eq 0) "devin default target exited $($r.ExitCode): $($r.Output)"
    Assert-FileExists (Join-Path $fakeAppData 'devin\AGENTS.md') 'devin default AGENTS.md missing'
    $r = Invoke-Installer $copyPlain @('claude')
    Assert-True ($r.ExitCode -eq 0) "claude default target exited $($r.ExitCode): $($r.Output)"
    Assert-FileExists (Join-Path $fakeUserProfile '.claude\CLAUDE.md') 'claude default CLAUDE.md missing'
    $env:CLAUDE_CONFIG_DIR = $fakeClaudeConfig
    $fakeUserProfile2 = New-TestDir 'default-userprofile-config'
    $env:USERPROFILE = $fakeUserProfile2
    $r = Invoke-Installer $copyPlain @('claude')
    Assert-True ($r.ExitCode -eq 0) "claude config dir target exited $($r.ExitCode): $($r.Output)"
    Assert-FileExists (Join-Path $fakeClaudeConfig 'CLAUDE.md') 'claude config dir CLAUDE.md missing'
    Assert-NoFile (Join-Path $fakeUserProfile2 '.claude\CLAUDE.md') 'claude should not write to USERPROFILE when CLAUDE_CONFIG_DIR is set'
  } finally {
    if ($null -eq $oldAppData) { Remove-Item Env:APPDATA -ErrorAction SilentlyContinue } else { $env:APPDATA = $oldAppData }
    if ($null -eq $oldUserProfile) { Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue } else { $env:USERPROFILE = $oldUserProfile }
    if ($null -eq $oldClaudeConfig) { Remove-Item Env:CLAUDE_CONFIG_DIR -ErrorAction SilentlyContinue } else { $env:CLAUDE_CONFIG_DIR = $oldClaudeConfig }
  }
  if ($script:Failed -eq $before) { Pass 'default targets' }

  $before = $script:Failed
  $fakeUserProfilePi = New-TestDir 'default-pi-userprofile'
  $fakePiAgentDir = New-TestDir 'default-pi-agent-dir'
  $fakeUserProfilePiTilde = New-TestDir 'default-pi-userprofile-tilde'
  $oldUserProfilePi = $env:USERPROFILE
  $oldPiAgentDir = $env:PI_CODING_AGENT_DIR
  try {
    $env:USERPROFILE = $fakeUserProfilePi
    Remove-Item Env:PI_CODING_AGENT_DIR -ErrorAction SilentlyContinue
    $r = Invoke-Installer $copyPlain @('pi')
    Assert-True ($r.ExitCode -eq 0) "pi default target exited $($r.ExitCode): $($r.Output)"
    Assert-FileExists (Join-Path $fakeUserProfilePi '.pi\agent\AGENTS.md') 'pi default AGENTS.md missing'
    $env:PI_CODING_AGENT_DIR = $fakePiAgentDir
    $r = Invoke-Installer $copyPlain @('pi')
    Assert-True ($r.ExitCode -eq 0) "pi env target exited $($r.ExitCode): $($r.Output)"
    Assert-FileExists (Join-Path $fakePiAgentDir 'AGENTS.md') 'pi env target AGENTS.md missing'
    $env:USERPROFILE = $fakeUserProfilePiTilde
    $env:PI_CODING_AGENT_DIR = '~\pi-tilde'
    $r = Invoke-Installer $copyPlain @('pi')
    Assert-True ($r.ExitCode -eq 0) "pi tilde target exited $($r.ExitCode): $($r.Output)"
    Assert-FileExists (Join-Path $fakeUserProfilePiTilde 'pi-tilde\AGENTS.md') 'pi tilde target AGENTS.md missing'
    Assert-NoFile (Join-Path $fakeUserProfilePiTilde '.pi\agent\AGENTS.md') 'pi tilde target should not write default path'
  } finally {
    if ($null -eq $oldUserProfilePi) { Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue } else { $env:USERPROFILE = $oldUserProfilePi }
    if ($null -eq $oldPiAgentDir) { Remove-Item Env:PI_CODING_AGENT_DIR -ErrorAction SilentlyContinue } else { $env:PI_CODING_AGENT_DIR = $oldPiAgentDir }
  }
  if ($script:Failed -eq $before) { Pass 'pi default targets' }

  $before = $script:Failed
  $fakeHermesLocal = New-TestDir 'default-hermes-localappdata'
  $fakeHermesLocalHome = Join-Path $fakeHermesLocal 'hermes'
  New-Item -ItemType Directory -Path $fakeHermesLocalHome -Force | Out-Null
  [System.IO.File]::WriteAllText((Join-Path $fakeHermesLocalHome 'SOUL.md'), "# My identity`r`n")
  $fakeHermesUser = New-TestDir 'default-hermes-userprofile'
  $oldHermesHome = $env:HERMES_HOME
  $oldHermesLocal = $env:LOCALAPPDATA
  $oldHermesUserProfile = $env:USERPROFILE
  try {
    $env:LOCALAPPDATA = $fakeHermesLocal
    $env:USERPROFILE = $fakeHermesUser
    Remove-Item Env:HERMES_HOME -ErrorAction SilentlyContinue
    $r = Invoke-Installer $copyPlain @('hermes')
    Assert-True ($r.ExitCode -eq 0) "hermes default target exited $($r.ExitCode): $($r.Output)"
    Assert-Contains (Join-Path $fakeHermesLocalHome 'SOUL.md') '<!-- tenacior:start -->' 'hermes default SOUL block missing'
    Assert-FileExists (Join-Path $fakeHermesLocalHome 'skills\tenacior\SKILL.md') 'hermes default skills missing'
    Assert-NoFile (Join-Path $fakeHermesUser '.hermes\SOUL.md') 'hermes default should not use USERPROFILE when LOCALAPPDATA is set'

    $hermesEnvTarget = New-TestDir 'default-hermes-env'
    [System.IO.File]::WriteAllText((Join-Path $hermesEnvTarget 'SOUL.md'), "# My identity`r`n")
    $env:HERMES_HOME = $hermesEnvTarget
    $r = Invoke-Installer $copyPlain @('hermes')
    Assert-True ($r.ExitCode -eq 0) "hermes env target exited $($r.ExitCode): $($r.Output)"
    Assert-Contains (Join-Path $hermesEnvTarget 'SOUL.md') '<!-- tenacior:start -->' 'hermes env SOUL block missing'
    Assert-FileExists (Join-Path $hermesEnvTarget 'skills\tenacior\SKILL.md') 'hermes env skills missing'

    $hermesTildeUser = New-TestDir 'default-hermes-tilde'
    $hermesTildeDir = Join-Path $hermesTildeUser 'hermes-tilde'
    New-Item -ItemType Directory -Path $hermesTildeDir -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $hermesTildeDir 'SOUL.md'), "# My identity`r`n")
    $env:USERPROFILE = $hermesTildeUser
    $env:HERMES_HOME = '~\hermes-tilde'
    $r = Invoke-Installer $copyPlain @('hermes')
    Assert-True ($r.ExitCode -eq 0) "hermes tilde target exited $($r.ExitCode): $($r.Output)"
    Assert-Contains (Join-Path $hermesTildeDir 'SOUL.md') '<!-- tenacior:start -->' 'hermes tilde SOUL block missing'
    Assert-FileExists (Join-Path $hermesTildeDir 'skills\tenacior\SKILL.md') 'hermes tilde skills missing'
    Assert-NoFile (Join-Path $hermesTildeUser '.hermes\SOUL.md') 'hermes tilde should not write default path'

    $hermesFallbackUser = New-TestDir 'default-hermes-fallback'
    $hermesFallbackDir = Join-Path $hermesFallbackUser 'AppData\Local\hermes'
    New-Item -ItemType Directory -Path $hermesFallbackDir -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $hermesFallbackDir 'SOUL.md'), "# My identity`r`n")
    $env:USERPROFILE = $hermesFallbackUser
    Remove-Item Env:LOCALAPPDATA -ErrorAction SilentlyContinue
    Remove-Item Env:HERMES_HOME -ErrorAction SilentlyContinue
    $r = Invoke-Installer $copyPlain @('hermes')
    Assert-True ($r.ExitCode -eq 0) "hermes fallback target exited $($r.ExitCode): $($r.Output)"
    Assert-Contains (Join-Path $hermesFallbackDir 'SOUL.md') '<!-- tenacior:start -->' 'hermes fallback SOUL block missing'
    Assert-FileExists (Join-Path $hermesFallbackDir 'skills\tenacior\SKILL.md') 'hermes fallback skills missing'
  } finally {
    if ($null -eq $oldHermesHome) { Remove-Item Env:HERMES_HOME -ErrorAction SilentlyContinue } else { $env:HERMES_HOME = $oldHermesHome }
    if ($null -eq $oldHermesLocal) { Remove-Item Env:LOCALAPPDATA -ErrorAction SilentlyContinue } else { $env:LOCALAPPDATA = $oldHermesLocal }
    if ($null -eq $oldHermesUserProfile) { Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue } else { $env:USERPROFILE = $oldHermesUserProfile }
  }
  if ($script:Failed -eq $before) { Pass 'hermes default targets' }

  $before = $script:Failed
  $fakeOpenCodeUser = New-TestDir 'default-opencode-userprofile'
  $fakeOpenCodeXdg = New-TestDir 'default-opencode-xdg'
  $fakeOpenCodeXdgUser = New-TestDir 'default-opencode-xdg-userprofile'
  $fakeOpenCodeConfig = New-TestDir 'default-opencode-config'
  $fakeOpenCodeIgnoredXdg = New-TestDir 'default-opencode-ignored-xdg'
  $oldOpenCodeConfigDir = $env:OPENCODE_CONFIG_DIR
  $oldOpenCodeXdg = $env:XDG_CONFIG_HOME
  $oldOpenCodeUserProfile = $env:USERPROFILE
  try {
    $env:USERPROFILE = $fakeOpenCodeUser
    Remove-Item Env:OPENCODE_CONFIG_DIR -ErrorAction SilentlyContinue
    Remove-Item Env:XDG_CONFIG_HOME -ErrorAction SilentlyContinue
    $r = Invoke-Installer $copyPlain @('opencode')
    Assert-True ($r.ExitCode -eq 0) "opencode default target exited $($r.ExitCode): $($r.Output)"
    Assert-FileExists (Join-Path $fakeOpenCodeUser '.config\opencode\AGENTS.md') 'opencode default AGENTS.md missing'
    Assert-FileExists (Join-Path $fakeOpenCodeUser '.config\opencode\skills\tenacior\SKILL.md') 'opencode default skills missing'

    $env:USERPROFILE = $fakeOpenCodeXdgUser
    $env:XDG_CONFIG_HOME = $fakeOpenCodeXdg + '\'
    $r = Invoke-Installer $copyPlain @('opencode')
    Assert-True ($r.ExitCode -eq 0) "opencode xdg target exited $($r.ExitCode): $($r.Output)"
    Assert-FileExists (Join-Path $fakeOpenCodeXdg 'opencode\AGENTS.md') 'opencode xdg AGENTS.md missing'
    Assert-NoFile (Join-Path $fakeOpenCodeXdgUser '.config\opencode\AGENTS.md') 'opencode xdg should not write USERPROFILE fallback'

    $env:XDG_CONFIG_HOME = $fakeOpenCodeIgnoredXdg
    $env:OPENCODE_CONFIG_DIR = $fakeOpenCodeConfig + '\'
    $r = Invoke-Installer $copyPlain @('opencode')
    Assert-True ($r.ExitCode -eq 0) "opencode config dir target exited $($r.ExitCode): $($r.Output)"
    Assert-FileExists (Join-Path $fakeOpenCodeConfig 'AGENTS.md') 'opencode config dir AGENTS.md missing'
    Assert-NoFile (Join-Path $fakeOpenCodeIgnoredXdg 'opencode\AGENTS.md') 'opencode config dir should not write XDG fallback'
  } finally {
    if ($null -eq $oldOpenCodeConfigDir) { Remove-Item Env:OPENCODE_CONFIG_DIR -ErrorAction SilentlyContinue } else { $env:OPENCODE_CONFIG_DIR = $oldOpenCodeConfigDir }
    if ($null -eq $oldOpenCodeXdg) { Remove-Item Env:XDG_CONFIG_HOME -ErrorAction SilentlyContinue } else { $env:XDG_CONFIG_HOME = $oldOpenCodeXdg }
    if ($null -eq $oldOpenCodeUserProfile) { Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue } else { $env:USERPROFILE = $oldOpenCodeUserProfile }
  }
  if ($script:Failed -eq $before) { Pass 'opencode default targets' }

  $before = $script:Failed
  $aliasTarget = New-TestDir 'alias'
  $r = Invoke-Installer $copyPlain @('claude-code', $aliasTarget)
  Assert-True ($r.ExitCode -eq 0) "claude-code alias exited $($r.ExitCode): $($r.Output)"
  Assert-FileExists (Join-Path $aliasTarget 'CLAUDE.md') 'alias CLAUDE.md missing'
  Assert-Contains (Join-Path $aliasTarget 'CLAUDE.md') '@AGENTS.md' 'alias block missing'
  if ($script:Failed -eq $before) { Pass 'claude-code alias' }

  $before = $script:Failed
  $r = Invoke-Installer $copyPlain @('devin', 'C:')
  Assert-True ($r.ExitCode -ne 0) 'drive root should fail'
  Assert-True ($r.Output.Contains('drive root')) 'drive root error missing'
  if ($script:Failed -eq $before) { Pass 'drive-root refusal' }

  $before = $script:Failed
  $spaceTarget = Join-Path $TempRoot 'with space'
  $r = Invoke-Installer $copyPlain @('devin', $spaceTarget)
  Assert-True ($r.ExitCode -eq 0) "path with spaces exited $($r.ExitCode): $($r.Output)"
  Assert-FileExists (Join-Path $spaceTarget 'AGENTS.md') 'space path AGENTS.md missing'
  if ($script:Failed -eq $before) { Pass 'target path with spaces' }

  $before = $script:Failed
  $copyBroken = Copy-Repo 'repo-broken'
  Remove-Item -LiteralPath (Join-Path $copyBroken 'protocol\AGENTS.md') -Force
  $brokenTarget = Join-Path $TempRoot 'broken-target'
  $r = Invoke-Installer $copyBroken @('devin', $brokenTarget)
  Assert-True ($r.ExitCode -ne 0) 'missing source should fail'
  Assert-True ($r.Output.Contains('source file not found')) 'missing source error missing'
  Assert-True ($r.Output.Contains('protocol\AGENTS.md')) 'missing source path missing'
  Assert-NoFile $brokenTarget 'broken source should not create target'
  if ($script:Failed -eq $before) { Pass 'missing source error' }
} finally {
  Remove-Item -LiteralPath $TempRoot -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:Failed -gt 0) {
  Write-Host "$script:Failed assertion(s) failed"
  exit 1
}
Write-Host 'all Windows installer tests passed'
exit 0
