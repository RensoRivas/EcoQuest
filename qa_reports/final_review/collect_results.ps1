$ErrorActionPreference = 'Stop'
function Get-QaCases([string]$relativePath) {
  $qaEvents = @(Get-Content "qa_reports/final_review/$relativePath" | ForEach-Object {
    try { $_ | ConvertFrom-Json } catch { }
  })
  if (-not ($qaEvents | Where-Object { $_.type -eq 'done' })) {
    throw "Ejecución incompleta: $relativePath"
  }
  $qaTests = @{}
  foreach ($qaEvent in $qaEvents) {
    if ($qaEvent.type -eq 'testStart') { $qaTests[$qaEvent.test.id] = $qaEvent.test }
  }
  foreach ($qaEvent in $qaEvents) {
    if ($qaEvent.type -eq 'testDone' -and -not $qaEvent.hidden) {
      [pscustomobject]@{
        log = $relativePath
        name = $qaTests[$qaEvent.testID].name
        result = $qaEvent.result
        skipped = [bool]$qaEvent.skipped
      }
    }
  }
}
$qaLocal = @(Get-QaCases 'tests_final.jsonl')
$qaAndroid = @(
  Get-QaCases 'gps_diagnostic.jsonl'
  Get-QaCases 'native_gps_final.jsonl'
  Get-QaCases 'native_media_network.jsonl'
  Get-QaCases 'native_photo_restart.jsonl'
  Get-QaCases 'native_permissions.jsonl'
)
$qaAll = @($qaLocal) + @($qaAndroid)
$qaApk = Get-Item build/app/outputs/flutter-apk/app-debug.apk
$qaSummary = [ordered]@{
  project = 'E:\EcoQuest\ecoquest'
  date = '2026-12-11'
  executedDistinctCases = $qaAll.Count
  passed = @($qaAll | Where-Object result -eq 'success').Count
  failed = @($qaAll | Where-Object result -ne 'success').Count
  skipped = @($qaAll | Where-Object skipped).Count
  localCases = $qaLocal.Count
  androidCases = $qaAndroid.Count
  pendingManualChecks = @('GPS en teléfono Android físico, fuera del emulador')
  pendingCount = 1
  preservation = (Get-Content qa_reports/final_review/preservation.json -Raw | ConvertFrom-Json)
  originalPhotoIntegrity = (Get-Content qa_reports/final_review/photo_preservation.json -Raw | ConvertFrom-Json)
  backup = 'qa_reports/final_review/emulator_before.tar'
  uninstallPerformed = $false
  apk = [ordered]@{
    path = $qaApk.FullName
    bytes = $qaApk.Length
    sha256 = (Get-FileHash -LiteralPath $qaApk.FullName -Algorithm SHA256).Hash
    entrypoint = 'lib/main.dart'
    buildLog = 'apk_final.log'
  }
}
$qaAll | ConvertTo-Json -Depth 5 | Set-Content qa_reports/final_review/test_inventory.json -Encoding UTF8
$qaSummary | ConvertTo-Json -Depth 8 | Set-Content qa_reports/final_review/summary.json -Encoding UTF8
[pscustomobject]$qaSummary | Select-Object executedDistinctCases,passed,failed,localCases,androidCases,pendingCount | Format-List
