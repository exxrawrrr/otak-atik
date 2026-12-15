function Set-TunnelProfileAuthReference {
  param([Parameter(Mandatory)][string]$ProfileText,[Parameter(Mandatory)][string]$RuntimePlain,[string]$McpAuthorizationFile='')
  $ProfileText = $ProfileText.Replace("`r`n","`n")
  # The official init command writes an environment reference; do not repair an unexpected profile silently.
  if ($ProfileText -notmatch '(?m)^  api_key: ["'']?env:CONTROL_PLANE_API_KEY["'']?\s*$') { throw 'Tunnel profile lacks the expected environment reference.' }
  if ($ProfileText.Contains($RuntimePlain)) { throw 'Unexpected literal runtime credential in generated profile.' }
  if ($McpAuthorizationFile) {
    if ([regex]::Matches($ProfileText,'(?m)^mcp:\s*$').Count -ne 1) { throw 'Unexpected MCP profile structure.' }
    if ($ProfileText -match '(?m)^  (?:extra_headers|discovery_extra_headers|oauth_discovery):') { throw 'Unexpected existing MCP authentication settings.' }
    $authRef = 'file:' + ([IO.Path]::GetFullPath($McpAuthorizationFile)).Replace('\','/')
    if ($authRef -match '["\r\n]') { throw 'Unsupported authorization file path.' }
    $mcpBlock = "mcp:`n  oauth_discovery: disabled`n  extra_headers:`n    Authorization: `"$authRef`"`n  discovery_extra_headers:`n    Authorization: `"$authRef`""
    $ProfileText = [regex]::Replace($ProfileText, '(?m)^mcp:[ \t]*$', [System.Text.RegularExpressions.MatchEvaluator]{param($m) $mcpBlock})
  }
  return $ProfileText
}

function Protect-TunnelCredentialFile {
  param([Parameter(Mandatory)][string]$Path)
  $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
  $acl = [IO.File]::GetAccessControl($Path,[Security.AccessControl.AccessControlSections]::Access)
  $acl.SetAccessRuleProtection($true,$false)
  foreach ($rule in @($acl.GetAccessRules($true,$false,[Security.Principal.SecurityIdentifier]))) { [void]$acl.RemoveAccessRuleSpecific($rule) }
  $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule($sid,'FullControl','Allow')))
  [IO.File]::SetAccessControl($Path,$acl)
}
