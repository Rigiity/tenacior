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

function Invoke-InstructionBlockAgentSuite {
  param(
    [string]$Agent,
    [string]$Banner,
    [string]$TargetFile,
    [string]$ErrorName,
    [bool]$UseHome
  )

  $oldUserProfile = $null
  $oldCodexHome = $null
  $userProfile = $null
  if ($UseHome) {
    $oldUserProfile = $env:USERPROFILE
    $oldCodexHome = $env:CODEX_HOME
    $userProfile = New-TestDir "$Agent-userprofile"
    $env:USERPROFILE = $userProfile
    Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue
  }

  try {
    $before = $script:Failed
    $copy = Copy-Repo "repo-$Agent"
    $target = New-TestDir $Agent
    $r = Invoke-Installer $copy @($Agent, $target)
    Assert-True ($r.ExitCode -eq 0) "$Agent install exited $($r.ExitCode): $($r.Output)"
    Assert-True ($r.Output.Contains("agent:  $Banner")) "$Agent banner missing"
    if ($UseHome) {
      $skillsRoot = Join-Path $userProfile '.agents\skills'
      Assert-True ($r.Output.Contains('skills: ' + $skillsRoot)) "$Agent skills line missing"
    } else {
      $skillsRoot = Join-Path $target 'skills'
    }
    Assert-True ($r.Output.Contains("$TargetFile  Tenacior protocol block added")) "$Agent protocol block message missing"
    Assert-True ($r.Output.Contains("not present in repo; any existing local profile block in $TargetFile is left untouched")) "$Agent missing-local message missing"
    $targetPath = Join-Path $target $TargetFile
    Assert-FileExists $targetPath "$Agent $TargetFile missing"
    Assert-NoFile (Join-Path $target 'AGENTS.local.md') "$Agent AGENTS.local.md should be absent"
    Assert-NoFile (Join-Path $target 'CLAUDE.md') "$Agent target should not get CLAUDE.md"
    if ($TargetFile -ne 'AGENTS.md') {
      Assert-NoFile (Join-Path $target 'AGENTS.md') "$Agent AGENTS.md should be absent"
    }
    if ($UseHome) {
      Assert-NoFile (Join-Path $target 'skills') "$Agent skills should not be in target"
    }
    Assert-FileExists (Join-Path $skillsRoot 'tenacior\SKILL.md') "$Agent tenacior skill missing"
    Assert-FileExists (Join-Path $skillsRoot '.tenacior-managed') "$Agent manifest missing"
    Assert-Contains $targetPath '<!-- tenacior:start -->' "$Agent protocol start marker missing"
    Assert-Contains $targetPath '<!-- tenacior:end -->' "$Agent protocol end marker missing"
    Assert-Contains $targetPath 'Mandatory workflow, in order:' "$Agent protocol text missing"
    Assert-NotContains $targetPath '<!-- tenacior:local:start -->' "$Agent local block should be absent"
    Assert-OccurrenceCount $targetPath '<!-- tenacior:start -->' 1 "$Agent start marker count wrong"
    Assert-OccurrenceCount $targetPath '<!-- tenacior:end -->' 1 "$Agent end marker count wrong"
    $targetContent = Read-Text $targetPath
    Assert-True ($null -ne $targetContent -and $targetContent.StartsWith('<!-- tenacior:start -->')) "$Agent $TargetFile does not start with the protocol block"
    if ($script:Failed -eq $before) { Pass "$Agent fresh install" }

    $before = $script:Failed
    $empty = New-TestDir "$Agent-empty"
    $emptyPath = Join-Path $empty $TargetFile
    [System.IO.File]::WriteAllText($emptyPath, '')
    $r = Invoke-Installer $copy @($Agent, $empty)
    Assert-True ($r.ExitCode -eq 0) "$Agent empty $TargetFile exited $($r.ExitCode): $($r.Output)"
    $emptyContent = Read-Text $emptyPath
    Assert-True ($null -ne $emptyContent -and $emptyContent.StartsWith('<!-- tenacior:start -->')) "$Agent empty $TargetFile does not start with the protocol block"
    Assert-Contains $emptyPath 'Mandatory workflow, in order:' "$Agent empty $TargetFile protocol text missing"
    Assert-OccurrenceCount $emptyPath '<!-- tenacior:start -->' 1 "$Agent empty start marker count wrong"
    if ($script:Failed -eq $before) { Pass "$Agent writes blocks into empty $TargetFile" }

    $before = $script:Failed
    $copy = Copy-Repo "repo-$Agent-profile" -WithLocalProfile -ProfileText "unique $Agent profile marker"
    $profile = New-TestDir "$Agent-profile"
    $r = Invoke-Installer $copy @($Agent, $profile)
    Assert-True ($r.ExitCode -eq 0) "$Agent profile install exited $($r.ExitCode): $($r.Output)"
    Assert-True ($r.Output.Contains("$TargetFile  local profile block added")) "$Agent local profile block message missing"
    $profilePath = Join-Path $profile $TargetFile
    Assert-FileExists $profilePath "$Agent profile $TargetFile missing"
    Assert-NoFile (Join-Path $profile 'AGENTS.local.md') "$Agent AGENTS.local.md should be absent"
    Assert-Contains $profilePath "unique $Agent profile marker" "$Agent local profile marker missing"
    Assert-Contains $profilePath '<!-- tenacior:local:start -->' "$Agent local profile start marker missing"
    Assert-Contains $profilePath '<!-- tenacior:local:end -->' "$Agent local profile end marker missing"
    Assert-OccurrenceCount $profilePath "unique $Agent profile marker" 1 "$Agent local profile marker count wrong"
    [System.IO.File]::WriteAllText((Join-Path $copy 'protocol\AGENTS.local.md'), "updated $Agent profile marker`r`n")
    $r = Invoke-Installer $copy @($Agent, $profile)
    Assert-True ($r.ExitCode -eq 0) "$Agent profile update exited $($r.ExitCode): $($r.Output)"
    Assert-True ($r.Output.Contains("$TargetFile  local profile block updated")) "$Agent local profile update message missing"
    Assert-Contains $profilePath "updated $Agent profile marker" "$Agent updated profile marker missing"
    Assert-NotContains $profilePath "unique $Agent profile marker" "$Agent old profile marker remains"
    Assert-OccurrenceCount $profilePath "updated $Agent profile marker" 1 "$Agent updated profile marker count wrong"
    Assert-OccurrenceCount $profilePath '<!-- tenacior:local:start -->' 1 "$Agent local profile start marker duplicated"
    if ($script:Failed -eq $before) { Pass "$Agent writes and updates local profile block in $TargetFile" }

    $before = $script:Failed
    $existing = New-TestDir "$Agent-existing"
    $existingPath = Join-Path $existing $TargetFile
    [System.IO.File]::WriteAllText($existingPath, "# My rules`r`n`r`nStay calm.`r`n")
    $r = Invoke-Installer $copy @($Agent, $existing)
    Assert-True ($r.ExitCode -eq 0) "$Agent existing install exited $($r.ExitCode): $($r.Output)"
    Assert-Contains $existingPath '# My rules' "$Agent existing content lost"
    Assert-Contains $existingPath 'Stay calm.' "$Agent existing content lost"
    Assert-Contains $existingPath "updated $Agent profile marker" "$Agent existing profile missing"
    Assert-OccurrenceCount $existingPath '<!-- tenacior:start -->' 1 "$Agent existing start marker count wrong"
    $content = Read-Text $existingPath
    Assert-True ($content.IndexOf('# My rules') -lt $content.IndexOf('<!-- tenacior:start -->')) "$Agent protocol block was not appended after existing content"
    [System.IO.File]::AppendAllText($existingPath, "`r`n# After block`r`nkeep after`r`n")
    $r = Invoke-Installer $copy @($Agent, $existing)
    Assert-True ($r.ExitCode -eq 0) "$Agent second install exited $($r.ExitCode): $($r.Output)"
    Assert-OccurrenceCount $existingPath '<!-- tenacior:start -->' 1 "$Agent second run duplicated start marker"
    Assert-OccurrenceCount $existingPath '<!-- tenacior:end -->' 1 "$Agent second run duplicated end marker"
    Assert-OccurrenceCount $existingPath '<!-- tenacior:local:start -->' 1 "$Agent second run duplicated local start marker"
    Assert-OccurrenceCount $existingPath '<!-- tenacior:local:end -->' 1 "$Agent second run duplicated local end marker"
    Assert-OccurrenceCount $existingPath "updated $Agent profile marker" 1 "$Agent second run duplicated profile"
    Assert-OccurrenceCount $existingPath 'Mandatory workflow, in order:' 1 "$Agent second run duplicated protocol"
    Assert-Contains $existingPath '# My rules' "$Agent second run lost existing content"
    Assert-Contains $existingPath 'keep after' "$Agent second run lost after content"
    $content = Read-Text $existingPath
    Assert-True ($content.IndexOf('<!-- tenacior:local:end -->') -lt $content.IndexOf('keep after')) "$Agent block was not replaced in place"
    Assert-True ($r.Output.Contains("$TargetFile  Tenacior protocol block updated")) "$Agent update message missing"
    Assert-True ($r.Output.Contains("$TargetFile  local profile block updated")) "$Agent local update message missing"
    if ($script:Failed -eq $before) { Pass "$Agent preserves existing $TargetFile and updates blocks in place" }

    $before = $script:Failed
    $copyNoLocal = Copy-Repo "repo-$Agent-nolocal"
    $noLocal = New-TestDir "$Agent-nolocal"
    $noLocalPath = Join-Path $noLocal $TargetFile
    $r = Invoke-Installer $copy @($Agent, $noLocal)
    Assert-True ($r.ExitCode -eq 0) "$Agent nolocal seed exited $($r.ExitCode): $($r.Output)"
    $r = Invoke-Installer $copyNoLocal @($Agent, $noLocal)
    Assert-True ($r.ExitCode -eq 0) "$Agent nolocal install exited $($r.ExitCode): $($r.Output)"
    Assert-True ($r.Output.Contains("not present in repo; any existing local profile block in $TargetFile is left untouched")) "$Agent nolocal message missing"
    Assert-Contains $noLocalPath "updated $Agent profile marker" "$Agent nolocal local profile lost"
    Assert-OccurrenceCount $noLocalPath '<!-- tenacior:local:start -->' 1 "$Agent nolocal local marker count wrong"
    Assert-OccurrenceCount $noLocalPath '<!-- tenacior:start -->' 1 "$Agent nolocal protocol marker count wrong"
    if ($script:Failed -eq $before) { Pass "$Agent missing local profile leaves existing local block untouched" }

    $before = $script:Failed
    $orphan = New-TestDir "$Agent-orphan"
    $orphanPath = Join-Path $orphan $TargetFile
    [System.IO.File]::WriteAllText($orphanPath, "<!-- tenacior:start -->`r`n")
    $r = Invoke-Installer $copyNoLocal @($Agent, $orphan)
    Assert-True ($r.ExitCode -ne 0) "$Agent orphan start marker should fail"
    Assert-True ($r.Output.Contains('Tenacior protocol start marker but no end marker')) "$Agent orphan start error missing"
    Assert-NotContains $orphanPath 'Mandatory workflow, in order:' "$Agent orphan start wrote protocol"
    [System.IO.File]::WriteAllText($orphanPath, "<!-- tenacior:end -->`r`n")
    $r = Invoke-Installer $copyNoLocal @($Agent, $orphan)
    Assert-True ($r.ExitCode -ne 0) "$Agent orphan end marker should fail"
    Assert-True ($r.Output.Contains('Tenacior protocol end marker but no start marker')) "$Agent orphan end error missing"
    [System.IO.File]::WriteAllText($orphanPath, "<!-- tenacior:end -->`r`n<!-- tenacior:start -->`r`n")
    $r = Invoke-Installer $copyNoLocal @($Agent, $orphan)
    Assert-True ($r.ExitCode -ne 0) "$Agent end-before-start should fail"
    Assert-True ($r.Output.Contains('end marker before the start marker')) "$Agent end-before-start error missing"
    [System.IO.File]::WriteAllText($orphanPath, "# Rules`r`n<!-- tenacior:local:start -->`r`n")
    $r = Invoke-Installer $copy @($Agent, $orphan)
    Assert-True ($r.ExitCode -ne 0) "$Agent local orphan marker should fail"
    Assert-True ($r.Output.Contains('Tenacior local profile start marker but no end marker')) "$Agent local orphan error missing"
    [System.IO.File]::WriteAllText($orphanPath, "# Rules`r`nfoo <!-- tenacior:start --> bar`r`nbaz <!-- tenacior:end --> qux`r`n")
    $r = Invoke-Installer $copyNoLocal @($Agent, $orphan)
    Assert-True ($r.ExitCode -ne 0) "$Agent inline markers should fail"
    Assert-True ($r.Output.Contains('not on its own line')) "$Agent inline marker error missing"
    [System.IO.File]::WriteAllText($orphanPath, "<!-- tenacior:start -->`r`nold content`r`n<!-- tenacior:end --> trailing`r`nkeep tail`r`n")
    $r = Invoke-Installer $copyNoLocal @($Agent, $orphan)
    Assert-True ($r.ExitCode -ne 0) "$Agent trailing end marker should fail"
    Assert-True ($r.Output.Contains('not on its own line')) "$Agent trailing end marker error missing"
    Assert-Contains $orphanPath 'old content' "$Agent trailing end marker lost content"
    Assert-Contains $orphanPath 'keep tail' "$Agent trailing end marker lost tail"
    if ($script:Failed -eq $before) { Pass "$Agent marker errors" }

    $before = $script:Failed
    $dir = New-TestDir "$Agent-context-dir"
    New-Item -ItemType Directory -Path (Join-Path $dir $TargetFile) -Force | Out-Null
    $r = Invoke-Installer $copyNoLocal @($Agent, $dir)
    Assert-True ($r.ExitCode -ne 0) "$Agent $TargetFile directory should fail"
    Assert-True ($r.Output.Contains("is a directory; $ErrorName expects $TargetFile to be a file")) "$Agent $TargetFile directory error missing"
    Assert-True (Test-Path -LiteralPath (Join-Path $dir $TargetFile) -PathType Container) "$Agent $TargetFile directory was modified"
    if (-not $UseHome) {
      Assert-NoFile (Join-Path $dir 'skills') "$Agent directory error should not install skills"
    }
    if ($script:Failed -eq $before) { Pass "$Agent $TargetFile directory error" }

    $before = $script:Failed
    $readOnly = New-TestDir "$Agent-readonly"
    $readOnlyPath = Join-Path $readOnly $TargetFile
    [System.IO.File]::WriteAllText($readOnlyPath, "# My rules`r`n")
    Set-ItemProperty -LiteralPath $readOnlyPath -Name IsReadOnly -Value $true
    try {
      $r = Invoke-Installer $copyNoLocal @($Agent, $readOnly)
      Assert-True ($r.ExitCode -ne 0) "$Agent read-only $TargetFile should fail"
      Assert-True ($r.Output.Contains('could not write')) "$Agent read-only error missing"
      Assert-NotContains $readOnlyPath '<!-- tenacior:start -->' "$Agent read-only $TargetFile was modified"
    } finally {
      Set-ItemProperty -LiteralPath $readOnlyPath -Name IsReadOnly -Value $false
    }
    if ($script:Failed -eq $before) { Pass "$Agent read-only $TargetFile error" }

    $before = $script:Failed
    $crlf = New-TestDir "$Agent-crlf"
    $crlfPath = Join-Path $crlf $TargetFile
    [System.IO.File]::WriteAllText($crlfPath, "# My rules`r`n")
    $r = Invoke-Installer $copyNoLocal @($Agent, $crlf)
    Assert-True ($r.ExitCode -eq 0) "$Agent crlf seed exited $($r.ExitCode): $($r.Output)"
    [System.IO.File]::AppendAllText($crlfPath, "# After`r`n")
    $r = Invoke-Installer $copyNoLocal @($Agent, $crlf)
    Assert-True ($r.ExitCode -eq 0) "$Agent crlf update exited $($r.ExitCode): $($r.Output)"
    Assert-OccurrenceCount $crlfPath '<!-- tenacior:start -->' 1 "$Agent crlf start marker count wrong"
    Assert-OccurrenceCount $crlfPath '<!-- tenacior:end -->' 1 "$Agent crlf end marker count wrong"
    Assert-Contains $crlfPath '# After' "$Agent crlf after content lost"
    Assert-Contains $crlfPath 'Mandatory workflow, in order:' "$Agent crlf protocol text missing"
    if ($script:Failed -eq $before) { Pass "$Agent updates CRLF $TargetFile blocks" }

    $before = $script:Failed
    $space = Join-Path $TempRoot "$Agent with space"
    New-Item -ItemType Directory -Path $space -Force | Out-Null
    $r = Invoke-Installer $copyNoLocal @($Agent, $space)
    Assert-True ($r.ExitCode -eq 0) "$Agent space path exited $($r.ExitCode): $($r.Output)"
    Assert-Contains (Join-Path $space $TargetFile) '<!-- tenacior:start -->' "$Agent space $TargetFile block missing"
    if (-not $UseHome) {
      Assert-FileExists (Join-Path $space 'skills\tenacior\SKILL.md') "$Agent space skills missing"
    }
    if ($script:Failed -eq $before) { Pass "$Agent target path with spaces" }

    if ($Agent -eq 'codex') {
      $before = $script:Failed
      $override = New-TestDir "$Agent-override"
      $overridePath = Join-Path $override 'AGENTS.override.md'
      [System.IO.File]::WriteAllText($overridePath, "my override`r`n")
      $r = Invoke-Installer $copyNoLocal @($Agent, $override)
      Assert-True ($r.ExitCode -eq 0) "$Agent override exited $($r.ExitCode): $($r.Output)"
      Assert-True ($r.Output.Contains('AGENTS.override.md exists; Codex reads it instead of AGENTS.md')) "$Agent override warning missing"
      Assert-Contains $overridePath 'my override' "$Agent override content lost"
      Assert-FileExists (Join-Path $override 'AGENTS.md') "$Agent override target AGENTS.md missing"
      if ($script:Failed -eq $before) { Pass "$Agent AGENTS.override.md warning" }
    }
  } finally {
    if ($UseHome) {
      if ($null -eq $oldUserProfile) { Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue } else { $env:USERPROFILE = $oldUserProfile }
      if ($null -eq $oldCodexHome) { Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue } else { $env:CODEX_HOME = $oldCodexHome }
    }
  }

  if ($Agent -eq 'codex') {
    $before = $script:Failed
    $oldNoHomeUser = $env:USERPROFILE
    $oldNoHomeDir = $env:CODEX_HOME
    try {
      Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue
      Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue
      $noHome = Join-Path $TempRoot "$Agent-no-home"
      $r = Invoke-Installer $copyNoLocal @($Agent, $noHome)
      Assert-True ($r.ExitCode -ne 0) "$Agent without USERPROFILE should fail"
      Assert-True ($r.Output.Contains('USERPROFILE is not set, so the Codex skills directory cannot be resolved')) "$Agent missing USERPROFILE skills error missing"
      Assert-NoFile $noHome "$Agent missing USERPROFILE should not create target"
      $r = Invoke-Installer $copyNoLocal @($Agent)
      Assert-True ($r.ExitCode -ne 0) "$Agent default target without USERPROFILE should fail"
      Assert-True ($r.Output.Contains('neither CODEX_HOME nor USERPROFILE is set')) "$Agent default target error missing"
    } finally {
      if ($null -eq $oldNoHomeUser) { Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue } else { $env:USERPROFILE = $oldNoHomeUser }
      if ($null -eq $oldNoHomeDir) { Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue } else { $env:CODEX_HOME = $oldNoHomeDir }
    }
    if ($script:Failed -eq $before) { Pass "$Agent HOME errors" }
  }

  if ($Agent -eq 'gemini') {
    $before = $script:Failed
    $oldNoHomeCli = $env:GEMINI_CLI_HOME
    $oldNoHomeUser = $env:USERPROFILE
    try {
      Remove-Item Env:GEMINI_CLI_HOME -ErrorAction SilentlyContinue
      Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue
      $noHome = Join-Path $TempRoot "$Agent-no-home"
      $r = Invoke-Installer $copyNoLocal @($Agent, $noHome)
      Assert-True ($r.ExitCode -eq 0) "$Agent explicit target without USERPROFILE exited $($r.ExitCode): $($r.Output)"
      Assert-FileExists (Join-Path $noHome 'GEMINI.md') "$Agent no-home GEMINI.md missing"
      Assert-FileExists (Join-Path $noHome 'skills\tenacior\SKILL.md') "$Agent no-home skills missing"
      $r = Invoke-Installer $copyNoLocal @($Agent)
      Assert-True ($r.ExitCode -ne 0) "$Agent default target without USERPROFILE should fail"
      Assert-True ($r.Output.Contains('neither GEMINI_CLI_HOME nor USERPROFILE is set')) "$Agent default target error missing"
    } finally {
      if ($null -eq $oldNoHomeCli) { Remove-Item Env:GEMINI_CLI_HOME -ErrorAction SilentlyContinue } else { $env:GEMINI_CLI_HOME = $oldNoHomeCli }
      if ($null -eq $oldNoHomeUser) { Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue } else { $env:USERPROFILE = $oldNoHomeUser }
    }
    if ($script:Failed -eq $before) { Pass "$Agent HOME errors" }
  }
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
  Assert-True ($r.Output.Contains('Codex CLI')) 'help missing codex'
  Assert-True ($r.Output.Contains('Gemini CLI')) 'help missing gemini'
  Assert-True ($r.Output.Contains('--skip <skill[,skill...]>')) 'help missing --skip'
  Assert-True ($r.Output.Contains('cannot be skipped')) 'help missing tenacior unskippable note'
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
  Assert-True ($r.Output.Contains('Tenacior protocol start marker but no end marker')) 'orphan start error missing'
  Assert-NotContains $orphanMd '@AGENTS.md' 'orphan start error should not write the block'
  [System.IO.File]::WriteAllText($orphanMd, "<!-- tenacior:end -->`r`n")
  $r = Invoke-Installer $copy @('claude', $orphan)
  Assert-True ($r.ExitCode -ne 0) 'orphan end marker should fail'
  Assert-True ($r.Output.Contains('Tenacior protocol end marker but no start marker')) 'orphan end error missing'
  if ($script:Failed -eq $before) { Pass 'claude orphan marker errors' }

  $before = $script:Failed
  $malformed = New-TestDir 'claude-malformed-markers'
  $malformedMd = Join-Path $malformed 'CLAUDE.md'

  [System.IO.File]::WriteAllText($malformedMd, "<!-- tenacior:start -->`r`n@AGENTS.md`r`n@AGENTS.local.md`r`n<!-- tenacior:end -->`r`n<!-- tenacior:start -->`r`n@AGENTS.md`r`n@AGENTS.local.md`r`n<!-- tenacior:end -->`r`n")
  $expectedMalformed = Read-Text $malformedMd
  $r = Invoke-Installer $copy @('claude', $malformed)
  Assert-True ($r.ExitCode -ne 0) 'claude duplicate markers should fail'
  Assert-True ($r.Output.Contains('multiple Tenacior protocol markers')) 'claude duplicate marker error missing'
  Assert-True ((Read-Text $malformedMd) -eq $expectedMalformed) 'claude duplicate marker error modified CLAUDE.md'

  [System.IO.File]::WriteAllText($malformedMd, "<!-- tenacior:end -->`r`n<!-- tenacior:start -->`r`n")
  $expectedMalformed = Read-Text $malformedMd
  $r = Invoke-Installer $copy @('claude', $malformed)
  Assert-True ($r.ExitCode -ne 0) 'claude end-before-start should fail'
  Assert-True ($r.Output.Contains('end marker before the start marker')) 'claude end-before-start error missing'
  Assert-True ((Read-Text $malformedMd) -eq $expectedMalformed) 'claude end-before-start error modified CLAUDE.md'

  [System.IO.File]::WriteAllText($malformedMd, "# Rules`r`nfoo <!-- tenacior:start --> bar`r`nbaz <!-- tenacior:end --> qux`r`n")
  $expectedMalformed = Read-Text $malformedMd
  $r = Invoke-Installer $copy @('claude', $malformed)
  Assert-True ($r.ExitCode -ne 0) 'claude inline markers should fail'
  Assert-True ($r.Output.Contains('not on its own line')) 'claude inline marker error missing'
  Assert-True ((Read-Text $malformedMd) -eq $expectedMalformed) 'claude inline marker error modified CLAUDE.md'

  [System.IO.File]::WriteAllText($malformedMd, "<!-- tenacior:start -->`r`n@AGENTS.md`r`n@AGENTS.local.md`r`n<!-- tenacior:end --> trailing`r`n")
  $expectedMalformed = Read-Text $malformedMd
  $r = Invoke-Installer $copy @('claude', $malformed)
  Assert-True ($r.ExitCode -ne 0) 'claude trailing end marker should fail'
  Assert-True ($r.Output.Contains('not on its own line')) 'claude trailing end marker error missing'
  Assert-True ((Read-Text $malformedMd) -eq $expectedMalformed) 'claude trailing end marker error modified CLAUDE.md'
  if ($script:Failed -eq $before) { Pass 'claude malformed marker errors' }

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

  Invoke-InstructionBlockAgentSuite -Agent 'opencode' -Banner 'OpenCode' -TargetFile 'AGENTS.md' -ErrorName 'OpenCode' -UseHome $false

  Invoke-InstructionBlockAgentSuite -Agent 'codex' -Banner 'Codex CLI' -TargetFile 'AGENTS.md' -ErrorName 'Codex' -UseHome $true

  Invoke-InstructionBlockAgentSuite -Agent 'gemini' -Banner 'Gemini CLI' -TargetFile 'GEMINI.md' -ErrorName 'Gemini CLI' -UseHome $false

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
  foreach ($agent in @('devin', 'claude', 'pi', 'hermes', 'opencode', 'gemini')) {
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
  $oldCodexPruneUser = $env:USERPROFILE
  $oldCodexPruneHome = $env:CODEX_HOME
  $codexPruneUser = New-TestDir 'prune-codex-userprofile'
  try {
    $env:USERPROFILE = $codexPruneUser
    Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue
    $codexPruneTarget = New-TestDir 'prune-codex'
    $codexPruneSkills = Join-Path $codexPruneUser '.agents\skills'
    foreach ($name in @('rigiity', 'stale-skill', 'user-skill')) {
      $dir = Join-Path $codexPruneSkills $name
      New-Item -ItemType Directory -Path $dir -Force | Out-Null
      [System.IO.File]::WriteAllText((Join-Path $dir 'SKILL.md'), "stub`r`n")
    }
    [System.IO.File]::WriteAllText((Join-Path $codexPruneSkills '.tenacior-managed'), "rigiity`r`nstale-skill`r`n")
    $r = Invoke-Installer $copyPlain @('codex', $codexPruneTarget)
    Assert-True ($r.ExitCode -eq 0) "codex prune install exited $($r.ExitCode): $($r.Output)"
    Assert-NoFile (Join-Path $codexPruneSkills 'rigiity') 'codex stale rigiity not pruned'
    Assert-NoFile (Join-Path $codexPruneSkills 'stale-skill') 'codex stale skill not pruned'
    Assert-FileExists (Join-Path $codexPruneSkills 'user-skill\SKILL.md') 'codex user skill was removed'
  } finally {
    if ($null -eq $oldCodexPruneUser) { Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue } else { $env:USERPROFILE = $oldCodexPruneUser }
    if ($null -eq $oldCodexPruneHome) { Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue } else { $env:CODEX_HOME = $oldCodexPruneHome }
  }
  if ($script:Failed -eq $before) { Pass 'stale skill pruning keeps user skills' }

  $before = $script:Failed
  foreach ($agent in @('devin', 'claude', 'pi', 'hermes', 'opencode', 'gemini')) {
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
  $oldCodexMigrateUser = $env:USERPROFILE
  $oldCodexMigrateHome = $env:CODEX_HOME
  $codexMigrateUser = New-TestDir 'migrate-codex-userprofile'
  try {
    $env:USERPROFILE = $codexMigrateUser
    Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue
    $codexMigrateTarget = New-TestDir 'migrate-codex'
    $codexMigrateSkills = Join-Path $codexMigrateUser '.agents\skills'
    $codexOldSkill = Join-Path $codexMigrateSkills 'rigiity'
    New-Item -ItemType Directory -Path $codexOldSkill -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $codexOldSkill 'SKILL.md'), "stub`r`n")
    [System.IO.File]::WriteAllText((Join-Path $codexMigrateSkills '.rigiity-managed'), "rigiity`r`n")
    $r = Invoke-Installer $copyPlain @('codex', $codexMigrateTarget)
    Assert-True ($r.ExitCode -eq 0) "codex migration install exited $($r.ExitCode): $($r.Output)"
    Assert-NoFile (Join-Path $codexMigrateSkills '.rigiity-managed') 'codex old manifest not removed'
    Assert-FileExists (Join-Path $codexMigrateSkills '.tenacior-managed') 'codex new manifest missing'
    Assert-NoFile $codexOldSkill 'codex old rigiity skill not pruned'
    Assert-FileExists (Join-Path $codexMigrateSkills 'tenacior\SKILL.md') 'codex tenacior skill missing'
  } finally {
    if ($null -eq $oldCodexMigrateUser) { Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue } else { $env:USERPROFILE = $oldCodexMigrateUser }
    if ($null -eq $oldCodexMigrateHome) { Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue } else { $env:CODEX_HOME = $oldCodexMigrateHome }
  }
  if ($script:Failed -eq $before) { Pass 'old manifest migration' }

  $before = $script:Failed
  $readonlyManifestTarget = New-TestDir 'manifest-readonly'
  $readonlyManifestSkills = Join-Path $readonlyManifestTarget 'skills'
  New-Item -ItemType Directory -Path $readonlyManifestSkills -Force | Out-Null
  $readonlyManifest = Join-Path $readonlyManifestSkills '.tenacior-managed'
  [System.IO.File]::WriteAllText($readonlyManifest, '')
  Set-ItemProperty -LiteralPath $readonlyManifest -Name IsReadOnly -Value $true
  try {
    $r = Invoke-Installer $copyPlain @('devin', $readonlyManifestTarget)
    Assert-True ($r.ExitCode -ne 0) 'read-only manifest should fail'
    Assert-True ($r.Output.Contains('could not write manifest file')) 'read-only manifest error missing'
  } finally {
    Set-ItemProperty -LiteralPath $readonlyManifest -Name IsReadOnly -Value $false
  }
  if ($script:Failed -eq $before) { Pass 'read-only manifest error' }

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
  $oldCodexDefaultUser = $env:USERPROFILE
  $oldCodexDefaultHome = $env:CODEX_HOME
  $codexDefaultUser = New-TestDir 'default-codex-userprofile'
  $codexDefaultOtherUser = New-TestDir 'default-codex-other-userprofile'
  $codexDefaultHomeDir = New-TestDir 'default-codex-home'
  try {
    $env:USERPROFILE = $codexDefaultUser
    Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue
    $r = Invoke-Installer $copyPlain @('codex')
    Assert-True ($r.ExitCode -eq 0) "codex default target exited $($r.ExitCode): $($r.Output)"
    Assert-FileExists (Join-Path $codexDefaultUser '.codex\AGENTS.md') 'codex default AGENTS.md missing'
    Assert-FileExists (Join-Path $codexDefaultUser '.agents\skills\tenacior\SKILL.md') 'codex default skills missing'
    Assert-True ($r.Output.Contains('skills: ' + (Join-Path $codexDefaultUser '.agents\skills'))) 'codex default skills line missing'

    $env:USERPROFILE = $codexDefaultOtherUser
    $env:CODEX_HOME = $codexDefaultHomeDir + '\'
    $r = Invoke-Installer $copyPlain @('codex')
    Assert-True ($r.ExitCode -eq 0) "codex env target exited $($r.ExitCode): $($r.Output)"
    Assert-True ($r.Output.Contains('target: ' + $codexDefaultHomeDir)) 'codex env target missing'
    Assert-True (-not $r.Output.Contains('target: ' + $codexDefaultHomeDir + '\')) 'codex env target kept a trailing slash'
    Assert-FileExists (Join-Path $codexDefaultHomeDir 'AGENTS.md') 'codex env AGENTS.md missing'
    Assert-NoFile (Join-Path $codexDefaultHomeDir 'skills') 'codex env target should not get skills'
    Assert-FileExists (Join-Path $codexDefaultOtherUser '.agents\skills\tenacior\SKILL.md') 'codex env skills missing'
  } finally {
    if ($null -eq $oldCodexDefaultUser) { Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue } else { $env:USERPROFILE = $oldCodexDefaultUser }
    if ($null -eq $oldCodexDefaultHome) { Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue } else { $env:CODEX_HOME = $oldCodexDefaultHome }
  }
  if ($script:Failed -eq $before) { Pass 'codex default targets' }

  $before = $script:Failed
  $oldGeminiDefaultUser = $env:USERPROFILE
  $oldGeminiDefaultCli = $env:GEMINI_CLI_HOME
  $geminiDefaultUser = New-TestDir 'default-gemini-userprofile'
  $geminiDefaultOtherUser = New-TestDir 'default-gemini-other-userprofile'
  $geminiCliHome = New-TestDir 'default-gemini-cli-home'
  try {
    $env:USERPROFILE = $geminiDefaultUser
    Remove-Item Env:GEMINI_CLI_HOME -ErrorAction SilentlyContinue
    $r = Invoke-Installer $copyPlain @('gemini')
    Assert-True ($r.ExitCode -eq 0) "gemini default target exited $($r.ExitCode): $($r.Output)"
    Assert-FileExists (Join-Path $geminiDefaultUser '.gemini\GEMINI.md') 'gemini default GEMINI.md missing'
    Assert-FileExists (Join-Path $geminiDefaultUser '.gemini\skills\tenacior\SKILL.md') 'gemini default skills missing'

    $env:USERPROFILE = $geminiDefaultOtherUser
    $env:GEMINI_CLI_HOME = $geminiCliHome + '\'
    $r = Invoke-Installer $copyPlain @('gemini')
    Assert-True ($r.ExitCode -eq 0) "gemini env target exited $($r.ExitCode): $($r.Output)"
    Assert-True ($r.Output.Contains('target: ' + (Join-Path $geminiCliHome '.gemini'))) 'gemini env target missing'
    Assert-True (-not $r.Output.Contains($geminiCliHome + '\\.gemini')) 'gemini env target kept a trailing slash'
    Assert-FileExists (Join-Path $geminiCliHome '.gemini\GEMINI.md') 'gemini env GEMINI.md missing'
    Assert-FileExists (Join-Path $geminiCliHome '.gemini\skills\tenacior\SKILL.md') 'gemini env skills missing'
    Assert-NoFile (Join-Path $geminiDefaultOtherUser '.gemini\GEMINI.md') 'gemini env target should not write USERPROFILE fallback'
  } finally {
    if ($null -eq $oldGeminiDefaultUser) { Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue } else { $env:USERPROFILE = $oldGeminiDefaultUser }
    if ($null -eq $oldGeminiDefaultCli) { Remove-Item Env:GEMINI_CLI_HOME -ErrorAction SilentlyContinue } else { $env:GEMINI_CLI_HOME = $oldGeminiDefaultCli }
  }
  if ($script:Failed -eq $before) { Pass 'gemini default targets' }

  $before = $script:Failed
  $aliasTarget = New-TestDir 'alias'
  $r = Invoke-Installer $copyPlain @('claude-code', $aliasTarget)
  Assert-True ($r.ExitCode -eq 0) "claude-code alias exited $($r.ExitCode): $($r.Output)"
  Assert-FileExists (Join-Path $aliasTarget 'CLAUDE.md') 'alias CLAUDE.md missing'
  Assert-Contains (Join-Path $aliasTarget 'CLAUDE.md') '@AGENTS.md' 'alias block missing'
  if ($script:Failed -eq $before) { Pass 'claude-code alias' }

  $before = $script:Failed
  $oldCodexAliasUser = $env:USERPROFILE
  $oldCodexAliasHome = $env:CODEX_HOME
  $codexAliasUser = New-TestDir 'alias-codex-userprofile'
  $codexAliasTarget = New-TestDir 'alias-codex'
  $geminiAliasTarget = New-TestDir 'alias-gemini'
  try {
    $env:USERPROFILE = $codexAliasUser
    Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue
    $r = Invoke-Installer $copyPlain @('codex-cli', $codexAliasTarget)
    Assert-True ($r.ExitCode -eq 0) "codex-cli alias exited $($r.ExitCode): $($r.Output)"
    Assert-FileExists (Join-Path $codexAliasTarget 'AGENTS.md') 'codex alias AGENTS.md missing'
    Assert-FileExists (Join-Path $codexAliasUser '.agents\skills\tenacior\SKILL.md') 'codex alias skills missing'
  } finally {
    if ($null -eq $oldCodexAliasUser) { Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue } else { $env:USERPROFILE = $oldCodexAliasUser }
    if ($null -eq $oldCodexAliasHome) { Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue } else { $env:CODEX_HOME = $oldCodexAliasHome }
  }
  $r = Invoke-Installer $copyPlain @('gemini-cli', $geminiAliasTarget)
  Assert-True ($r.ExitCode -eq 0) "gemini-cli alias exited $($r.ExitCode): $($r.Output)"
  Assert-FileExists (Join-Path $geminiAliasTarget 'GEMINI.md') 'gemini alias GEMINI.md missing'
  Assert-FileExists (Join-Path $geminiAliasTarget 'skills\tenacior\SKILL.md') 'gemini alias skills missing'
  if ($script:Failed -eq $before) { Pass 'codex-cli and gemini-cli aliases' }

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
  $copySkip = Copy-Repo 'repo-skip'
  $skipTarget = New-TestDir 'skip-basic'
  $r = Invoke-Installer $copySkip @('devin', $skipTarget, '--skip', 'math,review')
  Assert-True ($r.ExitCode -eq 0) "skip install exited $($r.ExitCode): $($r.Output)"
  Assert-NoFile (Join-Path $skipTarget 'skills\math') 'skip math not omitted'
  Assert-NoFile (Join-Path $skipTarget 'skills\review') 'skip review not omitted'
  Assert-FileExists (Join-Path $skipTarget 'skills\tenacior\SKILL.md') 'skip tenacior missing'
  Assert-FileExists (Join-Path $skipTarget 'skills\steps\SKILL.md') 'skip steps missing'
  Assert-Contains (Join-Path $skipTarget 'skills\.tenacior-managed') 'tenacior' 'skip manifest missing tenacior'
  Assert-Contains (Join-Path $skipTarget 'skills\.tenacior-managed') 'steps' 'skip manifest missing steps'
  Assert-NotContains (Join-Path $skipTarget 'skills\.tenacior-managed') 'math' 'skip manifest contains math'
  Assert-NotContains (Join-Path $skipTarget 'skills\.tenacior-managed') 'review' 'skip manifest contains review'
  Assert-True ($r.Output.Contains('2 skipped')) 'skip summary count missing'
  Assert-True ($r.Output.Contains('skipped: math, review')) 'skip summary list missing'
  if ($script:Failed -eq $before) { Pass 'skip comma list omits skills and manifest entries' }

  $before = $script:Failed
  $skipAfter = New-TestDir 'skip-after'
  $r = Invoke-Installer $copySkip @('devin', '--skip', 'math,review', $skipAfter)
  Assert-True ($r.ExitCode -eq 0) "skip before target exited $($r.ExitCode): $($r.Output)"
  Assert-NoFile (Join-Path $skipAfter 'skills\math') 'skip before target math not omitted'
  Assert-NoFile (Join-Path $skipAfter 'skills\review') 'skip before target review not omitted'
  Assert-FileExists (Join-Path $skipAfter 'skills\tenacior\SKILL.md') 'skip before target tenacior missing'
  if ($script:Failed -eq $before) { Pass 'unquoted comma list before target' }

  $before = $script:Failed
  $skipRepeat = New-TestDir 'skip-repeat'
  $r = Invoke-Installer $copySkip @('--skip', 'math', '--skip', 'review', 'devin', $skipRepeat)
  Assert-True ($r.ExitCode -eq 0) "repeatable skip exited $($r.ExitCode): $($r.Output)"
  Assert-NoFile (Join-Path $skipRepeat 'skills\math') 'repeatable skip math not omitted'
  Assert-NoFile (Join-Path $skipRepeat 'skills\review') 'repeatable skip review not omitted'
  Assert-FileExists (Join-Path $skipRepeat 'skills\tenacior\SKILL.md') 'repeatable skip tenacior missing'
  Assert-NotContains (Join-Path $skipRepeat 'skills\.tenacior-managed') 'math' 'repeatable skip manifest contains math'
  Assert-NotContains (Join-Path $skipRepeat 'skills\.tenacior-managed') 'review' 'repeatable skip manifest contains review'
  if ($script:Failed -eq $before) { Pass 'repeatable --skip before agent' }

  $before = $script:Failed
  $skipEquals = New-TestDir 'skip-equals'
  $r = Invoke-Installer $copySkip @('devin', '--skip=math,review', $skipEquals)
  Assert-True ($r.ExitCode -eq 0) "--skip= exited $($r.ExitCode): $($r.Output)"
  Assert-NoFile (Join-Path $skipEquals 'skills\math') '--skip= math not omitted'
  Assert-NoFile (Join-Path $skipEquals 'skills\review') '--skip= review not omitted'
  if ($script:Failed -eq $before) { Pass '--skip=value form' }

  $before = $script:Failed
  $skipSpaces = New-TestDir 'skip-spaces'
  $r = Invoke-Installer $copySkip @('devin', $skipSpaces, '--skip', ' math , review ')
  Assert-True ($r.ExitCode -eq 0) "skip whitespace exited $($r.ExitCode): $($r.Output)"
  Assert-NoFile (Join-Path $skipSpaces 'skills\math') 'skip whitespace math not omitted'
  Assert-NoFile (Join-Path $skipSpaces 'skills\review') 'skip whitespace review not omitted'
  if ($script:Failed -eq $before) { Pass 'skip list trims whitespace' }

  $before = $script:Failed
  $skipDup = New-TestDir 'skip-dup'
  $r = Invoke-Installer $copySkip @('devin', $skipDup, '--skip', 'math,math', '--skip', 'math')
  Assert-True ($r.ExitCode -eq 0) "duplicate skip exited $($r.ExitCode): $($r.Output)"
  Assert-NoFile (Join-Path $skipDup 'skills\math') 'duplicate skip math not omitted'
  Assert-True ($r.Output.Contains('1 skipped')) 'duplicate skip count wrong'
  Assert-True ($r.Output.Contains('skipped: math')) 'duplicate skip list wrong'
  if ($script:Failed -eq $before) { Pass 'duplicate skip names are deduplicated' }

  $before = $script:Failed
  $r = Invoke-Installer $copySkip @('devin', $skipTarget)
  Assert-True ($r.ExitCode -eq 0) "restore install exited $($r.ExitCode): $($r.Output)"
  Assert-FileExists (Join-Path $skipTarget 'skills\math\SKILL.md') 'restore math missing'
  Assert-FileExists (Join-Path $skipTarget 'skills\review\SKILL.md') 'restore review missing'
  Assert-Contains (Join-Path $skipTarget 'skills\.tenacior-managed') 'math' 'restore manifest missing math'
  Assert-Contains (Join-Path $skipTarget 'skills\.tenacior-managed') 'review' 'restore manifest missing review'
  if ($script:Failed -eq $before) { Pass 'rerun without --skip restores skipped skills' }

  $before = $script:Failed
  $r = Invoke-Installer $copySkip @('devin', $skipTarget, '--skip', 'math')
  Assert-True ($r.ExitCode -eq 0) "managed skip prune exited $($r.ExitCode): $($r.Output)"
  Assert-NoFile (Join-Path $skipTarget 'skills\math') 'managed skip math not removed'
  Assert-FileExists (Join-Path $skipTarget 'skills\review\SKILL.md') 'managed skip removed review'
  Assert-NotContains (Join-Path $skipTarget 'skills\.tenacior-managed') 'math' 'managed skip manifest contains math'
  Assert-Contains (Join-Path $skipTarget 'skills\.tenacior-managed') 'review' 'managed skip manifest missing review'
  if ($script:Failed -eq $before) { Pass 'skipping managed skill removes it and manifest entry' }

  $before = $script:Failed
  $userMath = Join-Path $skipTarget 'skills\math'
  New-Item -ItemType Directory -Path $userMath -Force | Out-Null
  [System.IO.File]::WriteAllText((Join-Path $userMath 'SKILL.md'), "user math`r`n")
  $r = Invoke-Installer $copySkip @('devin', $skipTarget, '--skip', 'math')
  Assert-True ($r.ExitCode -eq 0) "user-owned skip exited $($r.ExitCode): $($r.Output)"
  Assert-Contains (Join-Path $userMath 'SKILL.md') 'user math' 'user-owned skill modified'
  Assert-NotContains (Join-Path $skipTarget 'skills\.tenacior-managed') 'math' 'user-owned skip manifest contains math'
  if ($script:Failed -eq $before) { Pass 'skipping leaves user-owned skill directory untouched' }

  $before = $script:Failed
  $skipUnknownTarget = Join-Path $TempRoot 'skip-unknown'
  $r = Invoke-Installer $copySkip @('devin', $skipUnknownTarget, '--skip', 'nope')
  Assert-True ($r.ExitCode -ne 0) 'unknown skip skill should fail'
  Assert-True ($r.Output.Contains("unknown skill 'nope' in --skip")) 'unknown skip error missing'
  Assert-True ($r.Output.Contains('available skills:')) 'unknown skip available skills missing'
  Assert-True ($r.Output.Contains('tenacior')) 'unknown skip list missing tenacior'
  Assert-NoFile $skipUnknownTarget 'unknown skip target should not exist'
  if ($script:Failed -eq $before) { Pass 'unknown skip skill fails before writing' }

  $before = $script:Failed
  $skipTenaciorTarget = Join-Path $TempRoot 'skip-tenacior'
  $r = Invoke-Installer $copySkip @('devin', $skipTenaciorTarget, '--skip', 'math,tenacior')
  Assert-True ($r.ExitCode -ne 0) 'skipping tenacior should fail'
  Assert-True ($r.Output.Contains("the 'tenacior' skill cannot be skipped")) 'tenacior unskippable error missing'
  Assert-True ($r.Output.Contains('required for the pack to function')) 'tenacior unskippable reason missing'
  Assert-NoFile $skipTenaciorTarget 'tenacior skip target should not exist'
  if ($script:Failed -eq $before) { Pass 'tenacior skill cannot be skipped' }

  $before = $script:Failed
  $badSkipCases = @(
    @{ Name = 'empty'; Args = @('--skip', '') },
    @{ Name = 'missing'; Args = @('--skip') },
    @{ Name = 'equals'; Args = @('--skip=') },
    @{ Name = 'whitespace'; Args = @('--skip', ' ') },
    @{ Name = 'commas'; Args = @('--skip', ',') }
  )
  foreach ($skipCase in $badSkipCases) {
    $badSkipTarget = Join-Path $TempRoot ('skip-bad-' + $skipCase.Name)
    $installArgs = @('devin', $badSkipTarget) + $skipCase.Args
    $r = Invoke-Installer $copySkip $installArgs
    Assert-True ($r.ExitCode -ne 0) "empty skip ($($skipCase.Name)) should fail"
    Assert-True ($r.Output.Contains('requires a comma-separated list of skill names')) "empty skip error missing ($($skipCase.Name))"
    Assert-NoFile $badSkipTarget "empty skip target created ($($skipCase.Name))"
  }
  if ($script:Failed -eq $before) { Pass 'empty or missing --skip value fails' }

  $before = $script:Failed
  $oldSkipCodexUser = $env:USERPROFILE
  $oldSkipCodexHome = $env:CODEX_HOME
  $skipCodexUser = New-TestDir 'skip-codex-userprofile'
  $skipCodexTarget = New-TestDir 'skip-codex-target'
  try {
    $env:USERPROFILE = $skipCodexUser
    Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue
    $r = Invoke-Installer $copySkip @('codex', $skipCodexTarget, '--skip', 'math')
    Assert-True ($r.ExitCode -eq 0) "codex skip exited $($r.ExitCode): $($r.Output)"
    Assert-FileExists (Join-Path $skipCodexTarget 'AGENTS.md') 'codex skip AGENTS.md missing'
    Assert-FileExists (Join-Path $skipCodexUser '.agents\skills\tenacior\SKILL.md') 'codex skip tenacior missing'
    Assert-NoFile (Join-Path $skipCodexUser '.agents\skills\math') 'codex skip math not omitted'
    Assert-NotContains (Join-Path $skipCodexUser '.agents\skills\.tenacior-managed') 'math' 'codex skip manifest contains math'
  } finally {
    if ($null -eq $oldSkipCodexUser) { Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue } else { $env:USERPROFILE = $oldSkipCodexUser }
    if ($null -eq $oldSkipCodexHome) { Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue } else { $env:CODEX_HOME = $oldSkipCodexHome }
  }
  if ($script:Failed -eq $before) { Pass 'skip works with codex skills directory' }

  $before = $script:Failed
  $r = Invoke-Installer $copySkip @('--skip', 'math', '--help')
  Assert-True ($r.ExitCode -eq 0) "--skip --help exited $($r.ExitCode)"
  Assert-True ($r.Output.Contains('Usage: install.bat')) '--skip --help missing usage'
  if ($script:Failed -eq $before) { Pass '--skip does not break --help' }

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
