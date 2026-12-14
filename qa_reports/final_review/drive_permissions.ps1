$ErrorActionPreference = 'Stop'
$qaAdb = Join-Path $env:LOCALAPPDATA 'Android\sdk\platform-tools\adb.exe'
$qaRun = (Get-Content qa_reports/final_review/run_id.txt -Raw).Trim()
$qaLog = 'qa_reports/final_review/native_permissions.jsonl'
function Invoke-QaAdb { & $qaAdb -s emulator-5554 @args }
function Wait-QaLog([string]$pattern, [bool]$inject = $false) {
  for ($qaIndex = 0; $qaIndex -lt 120; $qaIndex++) {
    if ((Test-Path $qaLog) -and (Select-String -Path $qaLog -Pattern $pattern -Quiet)) { return }
    if ($inject) { Invoke-QaAdb emu geo fix -71.97 -13.52 | Out-Null }
    Start-Sleep -Milliseconds 500
  }
  throw "No llegó la fase: $pattern"
}
function Send-QaSignal([string]$name) {
  Invoke-QaAdb shell run-as com.example.ecoquest touch "files/qa_${qaRun}_$name"
}
try {
  Wait-QaLog 'QA_DENY_PERMISSION_WAIT'
  for ($qaDialog = 0; $qaDialog -lt 10; $qaDialog++) {
    if (Select-String -Path $qaLog -Pattern 'QA_PERMISSION_DENIED_HANDLED' -Quiet) { break }
    Invoke-QaAdb shell uiautomator dump /sdcard/ecoquest_permission.xml | Out-Null
    Invoke-QaAdb pull /sdcard/ecoquest_permission.xml qa_reports/final_review/permission_dialog.xml | Out-Null
    [xml]$qaXml = Get-Content qa_reports/final_review/permission_dialog.xml -Raw
    $qaButton = $qaXml.SelectNodes('//node') | Where-Object { $_.'resource-id' -match 'permission_deny_button$' } | Select-Object -First 1
    if ($qaButton) {
      $qaBounds = [regex]::Matches($qaButton.bounds, '\d+') | ForEach-Object { [int]$_.Value }
      $qaX = [int](($qaBounds[0] + $qaBounds[2]) / 2)
      $qaY = [int](($qaBounds[1] + $qaBounds[3]) / 2)
      Invoke-QaAdb shell input tap $qaX $qaY
      break
    }
    Start-Sleep -Milliseconds 500
  }
  Wait-QaLog 'QA_HOST_WAIT:grantcoarse'
  Invoke-QaAdb shell pm grant com.example.ecoquest android.permission.ACCESS_COARSE_LOCATION
  Invoke-QaAdb shell dumpsys package com.example.ecoquest | Select-String 'ACCESS_FINE_LOCATION|ACCESS_COARSE_LOCATION' | Out-File qa_reports/final_review/coarse_permissions.txt
  Send-QaSignal 'grantcoarse'
  Wait-QaLog 'QA_HOST_WAIT:grantlocation' $true
  Invoke-QaAdb shell pm grant com.example.ecoquest android.permission.ACCESS_FINE_LOCATION
  Send-QaSignal 'grantlocation'
  Wait-QaLog 'QA_HOST_WAIT:disablelocation' $true
  Invoke-QaAdb shell cmd location set-location-enabled false
  Send-QaSignal 'disablelocation'
  Wait-QaLog 'QA_HOST_WAIT:restorelocation'
  Invoke-QaAdb shell svc wifi disable
  Invoke-QaAdb shell svc data disable
  Invoke-QaAdb shell cmd location set-location-enabled true
  Send-QaSignal 'restorelocation'
  Wait-QaLog 'QA_GPS_OFFLINE:' $true
  'Denegación, solo aproximada, precisa, GPS desactivado y GPS sin red: fases completadas.' | Set-Content qa_reports/final_review/permissions_procedure.log
} finally {
  Invoke-QaAdb shell pm grant com.example.ecoquest android.permission.ACCESS_COARSE_LOCATION
  Invoke-QaAdb shell pm grant com.example.ecoquest android.permission.ACCESS_FINE_LOCATION
  Invoke-QaAdb shell cmd location set-location-enabled true
  Invoke-QaAdb shell svc wifi enable
  Invoke-QaAdb shell svc data enable
}
