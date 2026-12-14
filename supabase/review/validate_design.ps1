# Static file checks only. Does not connect to Supabase or execute SQL.
$ErrorActionPreference = 'Stop'
$eqRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$eqFiles = @(Get-ChildItem -LiteralPath (Join-Path $eqRoot 'supabase/migrations') -Filter '*.sql' | Sort-Object Name)
if ($eqFiles.Count -ne 7) { throw 'Expected seven ordered migrations.' }
$eqAll = ($eqFiles | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n"
$eqChecks = [ordered]@{}
$eqChecks['ordered_filenames'] = @($eqFiles | Where-Object Name -NotMatch '^20261213000[1-7]00_[a-z_]+\.sql$').Count -eq 0
$eqChecks['no_unresolved_placeholder'] = -not $eqAll.Contains('__GUIDE_DEFAULTS_JSON__')
$eqChecks['transaction_wrappers'] = @($eqFiles | Where-Object {
  $eqBody = [IO.File]::ReadAllText($_.FullName)
  -not ($eqBody -match '(?im)^begin;' -and $eqBody -match '(?im)^commit;\s*$')
}).Count -eq 0
$eqChecks['paired_dollar_quote_tags'] = $true
foreach ($eqFile in $eqFiles) {
  $eqTags = [regex]::Matches([IO.File]::ReadAllText($eqFile.FullName), '\$(?:[A-Za-z_][A-Za-z_0-9]*)?\$') | ForEach-Object Value
  foreach ($eqGroup in ($eqTags | Group-Object)) {
    if ($eqGroup.Count % 2 -ne 0) { $eqChecks['paired_dollar_quote_tags'] = $false }
  }
}
$eqTables = @([regex]::Matches($eqAll,'(?im)^create table ([a-z_]+\.[a-z_]+)') | ForEach-Object { $_.Groups[1].Value })
$eqFunctions = @([regex]::Matches($eqAll,'(?im)^create function ([a-z_]+\.[a-z_]+)') | ForEach-Object { $_.Groups[1].Value })
$eqChecks['unique_table_names'] = @($eqTables | Select-Object -Unique).Count -eq $eqTables.Count
$eqChecks['unique_function_names_no_overloads'] = @($eqFunctions | Select-Object -Unique).Count -eq $eqFunctions.Count
$eqChecks['rls_enabled_before_first_commit'] = $eqAll.Contains("alter table %I.%I enable row level security") -and $eqAll.Contains("schemaname in ('ecoquest','ecoquest_private')")
$eqChecks['all_views_invoker'] = [regex]::Matches($eqAll,'(?im)^create view ').Count -eq [regex]::Matches($eqAll,'(?im)^create view [\w.]+ with \(security_invoker=true,security_barrier=true\)').Count
$eqChecks['no_anon_public_service_role_grants'] = -not [regex]::IsMatch($eqAll,'(?im)^grant [^;]*\bto\s+(public|anon|service_role)\b')
$eqChecks['no_broad_grants'] = -not [regex]::IsMatch($eqAll,'(?im)^grant all\b')
$eqChecks['no_storage_record_mutation'] = -not [regex]::IsMatch($eqAll,'(?im)^\s*(insert\s+into|update|delete\s+from)\s+storage\.')
$eqChecks['api_functions_authorize_and_pin_path'] = $true
$eqApiBodies = @([regex]::Matches($eqAll,'(?is)create function (ecoquest\.\w+)\((.*?)\)\s*returns\s+(.*?)\bas \$\$(.*?)\$\$;'))
foreach ($eqMatch in $eqApiBodies) {
  if ($eqMatch.Value -notmatch "security definer set search_path = ''" -or $eqMatch.Groups[4].Value -notmatch 'ecoquest_private\.actor\(') {
    $eqChecks['api_functions_authorize_and_pin_path'] = $false
  }
}
$eqChecks['admin_functions_require_admin_actor'] = $true
foreach ($eqMatch in [regex]::Matches($eqAll,'(?is)create function (ecoquest\.admin_\w+)\((.*?)\)\s*returns\s+(.*?)\bas \$\$(.*?)\$\$;')) {
  if ($eqMatch.Groups[4].Value -notmatch 'ecoquest_private\.actor\(true\)') { $eqChecks['admin_functions_require_admin_actor'] = $false }
}
$eqApiNames = @($eqFunctions | Where-Object { $_ -like 'ecoquest.*' })
$eqChecks['all_api_function_bodies_scanned'] = $eqApiBodies.Count -eq $eqApiNames.Count
$eqGrantLines = [regex]::Matches($eqAll,'(?im)^grant execute on function ecoquest\.[^;]+;')
$eqGrantedNames = @($eqGrantLines | ForEach-Object {
  [regex]::Matches($_.Value,'ecoquest\.\w+(?=\()') | ForEach-Object Value
})
$eqChecks['api_execute_whitelist_complete'] = @(Compare-Object $eqApiNames $eqGrantedNames).Count -eq 0
$eqKnown = @{}
foreach ($eqFunction in $eqFunctions) { $eqKnown[$eqFunction] = $true }
$eqChecks['qualified_function_calls_resolved'] = $true
foreach ($eqCall in [regex]::Matches($eqAll,'\b(ecoquest(?:_private)?\.\w+)\s*\(')) {
  # Column lists/type names/table INSERTs are not function calls. Check private helpers only.
  if ($eqCall.Groups[1].Value -like 'ecoquest_private.*' -and -not $eqKnown.ContainsKey($eqCall.Groups[1].Value)) {
    if ($eqTables -notcontains $eqCall.Groups[1].Value) { $eqChecks['qualified_function_calls_resolved'] = $false }
  }
}
$eqBaseline = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'source_baseline.json') -Raw | ConvertFrom-Json
$eqChanged = @()
foreach ($eqOriginal in $eqBaseline) {
  if (-not (Test-Path -LiteralPath $eqOriginal.Path) -or
      (Get-FileHash -LiteralPath $eqOriginal.Path -Algorithm SHA256).Hash -ne $eqOriginal.Hash) { $eqChanged += $eqOriginal.Path }
}
$eqChecks['flutter_and_android_unchanged'] = $eqChanged.Count -eq 0
$eqResult = [ordered]@{
  date = '2026-12-13'
  scope = 'static checks only; NOT a PostgreSQL grammar compiler or runtime validation'
  sqlExecuted = $false
  connectedToSupabaseProject = $false
  migrations = $eqFiles.Count
  domainTables = @($eqTables | Where-Object { $_ -like 'ecoquest.*' }).Count
  internalTables = @($eqTables | Where-Object { $_ -like 'ecoquest_private.*' }).Count
  views = [regex]::Matches($eqAll,'(?im)^create view ').Count
  apiFunctions = $eqApiNames.Count
  totalFunctions = $eqFunctions.Count
  sourceFilesCompared = @($eqBaseline).Count
  sourceFilesChanged = $eqChanged
  checks = $eqChecks
  tables = $eqTables
  migrationHashes = @($eqFiles | Get-FileHash -Algorithm SHA256 | Select-Object Path,Hash)
}
$eqResult | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'static_review.json') -Encoding UTF8
if (@($eqChecks.Values | Where-Object { -not $_ }).Count -gt 0) { throw 'Static review failed; inspect static_review.json.' }
Write-Output "Static checks passed. Compared $(@($eqBaseline).Count) source/configuration files; no SQL executed."
