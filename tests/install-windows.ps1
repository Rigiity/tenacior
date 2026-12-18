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
  foreach ($agent in @('devin', 'claude', 'pi')) {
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
  foreach ($agent in @('devin', 'claude', 'pi')) {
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
