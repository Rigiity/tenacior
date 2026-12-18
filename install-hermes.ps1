$ErrorActionPreference = 'Stop'

function Write-WarnLine([string]$Message) {
  [Console]::Error.WriteLine('warning: ' + $Message)
}

function Write-ErrLine([string]$Message) {
  [Console]::Error.WriteLine('error: ' + $Message)
}

function Read-TextFile([string]$Path) {
  try {
    return [System.IO.File]::ReadAllText($Path)
  } catch {
    throw ('could not read ' + $Path + ' (check permissions)')
  }
}

function Upsert-Block {
  param(
    [string]$Text,
    [string]$StartMarker,
    [string]$EndMarker,
    [string]$SourcePath,
    [string]$Label,
    [string]$DisplayPath
  )

  if (-not (Test-Path -LiteralPath $SourcePath -PathType Leaf)) {
    throw ('could not read ' + $SourcePath + ' (check permissions)')
  }

  $source = Read-TextFile $SourcePath

  $anyStart = ([regex]::Matches($Text, [regex]::Escape($StartMarker))).Count
  $anyEnd = ([regex]::Matches($Text, [regex]::Escape($EndMarker))).Count
  $lineStart = ([regex]::Matches($Text, '(?m)^' + [regex]::Escape($StartMarker) + '\r?$')).Count
  $lineEnd = ([regex]::Matches($Text, '(?m)^' + [regex]::Escape($EndMarker) + '\r?$')).Count

  if ($anyStart -gt 1 -or $anyEnd -gt 1) {
    throw ($DisplayPath + ' has multiple Tenacior ' + $Label + ' markers; keep one block and re-run the installer')
  }
  if ($anyStart -eq 1 -and $anyEnd -eq 0) {
    throw ($DisplayPath + ' has a Tenacior ' + $Label + ' start marker but no end marker; fix or remove the block and re-run the installer')
  }
  if ($anyEnd -eq 1 -and $anyStart -eq 0) {
    throw ($DisplayPath + ' has a Tenacior ' + $Label + ' end marker but no start marker; fix or remove the block and re-run the installer')
  }
  if ($anyStart -eq 1 -and $lineStart -ne 1) {
    throw ($DisplayPath + ' has a Tenacior ' + $Label + ' start marker that is not on its own line; fix the block and re-run the installer')
  }
  if ($anyEnd -eq 1 -and $lineEnd -ne 1) {
    throw ($DisplayPath + ' has a Tenacior ' + $Label + ' end marker that is not on its own line; fix the block and re-run the installer')
  }

  $nl = [Environment]::NewLine
  $block = $StartMarker + $nl + $source
  if (-not $block.EndsWith($nl)) {
    $block += $nl
  }
  $block += $EndMarker

  if ($anyStart -eq 1) {
    $startIdx = $Text.IndexOf($StartMarker, [System.StringComparison]::Ordinal)
    $endIdx = $Text.IndexOf($EndMarker, $startIdx, [System.StringComparison]::Ordinal)
    if ($endIdx -lt 0) {
      throw ($DisplayPath + ' has a Tenacior ' + $Label + ' end marker before the start marker; fix or remove the block and re-run the installer')
    }
    $before = $Text.Substring(0, $startIdx)
    $after = $Text.Substring($endIdx + $EndMarker.Length)
    return [pscustomobject]@{ Text = ($before + $block + $after); Action = 'updated' }
  }

  if ($Text.EndsWith([string][char]10)) {
    $result = $Text + $nl + $block + $nl
  } else {
    $result = $Text + $nl + $nl + $block + $nl
  }
  return [pscustomobject]@{ Text = $result; Action = 'added' }
}

$soul = $env:TENACIOR_SOUL_MD
$agents = $env:TENACIOR_AGENTS_SRC
$local = $env:TENACIOR_LOCAL_SRC

if ([string]::IsNullOrEmpty($soul) -or [string]::IsNullOrEmpty($agents)) {
  Write-ErrLine 'missing TENACIOR_SOUL_MD or TENACIOR_AGENTS_SRC environment variables'
  exit 1
}

if (Test-Path -LiteralPath $soul -PathType Container) {
  Write-WarnLine ($soul + ' is a directory; Hermes expects a file there, so the Tenacior protocol was not installed')
  exit 0
}
if ((Test-Path -LiteralPath $soul) -and -not (Test-Path -LiteralPath $soul -PathType Leaf)) {
  Write-WarnLine ($soul + ' exists but is not a regular file; the Tenacior protocol was not installed')
  exit 0
}
if (-not (Test-Path -LiteralPath $soul -PathType Leaf)) {
  Write-WarnLine ($soul + ' not found; Hermes seeds SOUL.md on first run, so start Hermes once and re-run the installer to add the Tenacior protocol')
  exit 0
}

try {
  $content = Read-TextFile $soul
} catch {
  Write-ErrLine $_.Exception.Message
  exit 1
}

if ($content.Trim().Length -eq 0) {
  Write-WarnLine ($soul + ' is empty; Hermes falls back to its default identity. Add your identity text or delete the file and let Hermes seed it, then re-run the installer to add the Tenacior protocol')
  exit 0
}

try {
  $protocolStart = '<!-- tenacior:start -->'
  $protocolEnd = '<!-- tenacior:end -->'
  $localStart = '<!-- tenacior:local:start -->'
  $localEnd = '<!-- tenacior:local:end -->'

  $protocolResult = Upsert-Block -Text $content -StartMarker $protocolStart -EndMarker $protocolEnd -SourcePath $agents -Label 'protocol' -DisplayPath $soul
  $content = $protocolResult.Text
  $protocolAction = $protocolResult.Action
  $localAction = ''

  if (-not [string]::IsNullOrEmpty($local) -and (Test-Path -LiteralPath $local -PathType Leaf)) {
    $localResult = Upsert-Block -Text $content -StartMarker $localStart -EndMarker $localEnd -SourcePath $local -Label 'local profile' -DisplayPath $soul
    $content = $localResult.Text
    $localAction = $localResult.Action
  }

  $utf8NoBom = New-Object -TypeName System.Text.UTF8Encoding -ArgumentList $false
  try {
    [System.IO.File]::WriteAllText($soul, $content, $utf8NoBom)
  } catch {
    throw ('could not write ' + $soul + ' (check permissions, or a read-only flag on the target file)')
  }
} catch {
  Write-ErrLine $_.Exception.Message
  exit 1
}

[Console]::Out.WriteLine('  SOUL.md  Tenacior protocol block ' + $protocolAction)
if ($localAction -ne '') {
  [Console]::Out.WriteLine('  SOUL.md  local profile block ' + $localAction)
} else {
  [Console]::Out.WriteLine('  AGENTS.local.md  not present in repo; any existing local profile block in SOUL.md is left untouched')
}
exit 0
