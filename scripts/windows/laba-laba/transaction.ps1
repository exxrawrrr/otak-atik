# Journal lives beside the runtime app; no credentials are copied into it.
function Enter-LabaLifecycleLock {
  param($Paths)
  $lock = $Paths.Root + '.lifecycle.lock'
  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $lock) | Out-Null
  try { return [IO.File]::Open($lock,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None) }
  catch { throw 'Another LABA-LABA lifecycle operation is already running.' }
}
function Write-LabaTransaction {
  param([string]$Directory,$Journal)
  $file=Join-Path $Directory 'journal.json'
  $temp=Join-Path $Directory 'journal.tmp'
  $bytes=[Text.Encoding]::UTF8.GetBytes(($Journal | ConvertTo-Json -Depth 5 -Compress))
  $stream=[IO.File]::Open($temp,[IO.FileMode]::Create,[IO.FileAccess]::Write,[IO.FileShare]::None)
  try { $stream.Write($bytes,0,$bytes.Length); $stream.Flush($true) } finally { $stream.Dispose() }
  if ([IO.File]::Exists($file)) { [IO.File]::Replace($temp,$file,(Join-Path $Directory 'journal.previous.json')) } else { [IO.File]::Move($temp,$file) }
}
function Read-LabaTransaction {
  param([string]$Directory,$Paths)
  $id=[IO.Path]::GetFileName($Directory)
  if ($id -notmatch '^update-[0-9a-f]{32}$') { throw 'Unverified transaction directory.' }
  $j=Get-Content -Raw -LiteralPath (Join-Path $Directory 'journal.json') | ConvertFrom-Json
  if ($j.schema -ne 1 -or $j.id -cne $id -or $j.root -ine $Paths.Runtime -or $j.phase -notin @('preparing','prepared','mutating','restored','committed') -or $j.authHash -notmatch '^[A-F0-9]{64}$' -or $j.supervisorHash -notmatch '^[A-F0-9]{64}$' -or $j.gatewayHash -notmatch '^[A-F0-9]{64}$') { throw 'Invalid transaction journal; retained for review.' }
  return $j
}
function Assert-LabaPreviousSource {
  param($Paths,$Journal)
  $app=Join-Path $Paths.Runtime 'app'
  if ((Get-FileHash -LiteralPath (Join-Path $Paths.Runtime 'supervisor.ps1')).Hash -ne $Journal.supervisorHash -or
      (Get-FileHash -LiteralPath (Join-Path $app 'MCP_GATEWAY\gateway.py')).Hash -ne $Journal.gatewayHash) { throw 'Previous runtime source could not be verified.' }
  if ((Get-FileHash -LiteralPath (Join-Path $Paths.Runtime 'auth.key')).Hash -ne $Journal.authHash) { throw 'Local credential changed; recovery stopped.' }
}
