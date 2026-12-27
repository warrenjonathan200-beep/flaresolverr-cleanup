# Installs the cleanup. Run it through install.bat.
$ErrorActionPreference='Stop'
$task='FlareSolverr cleanup'
$dest="$env:ProgramFiles\FlareCleanup"
try{
  $p=Get-CimInstance Win32_Process -Filter "Name='flaresolverr.exe'"|Where-Object ExecutablePath|Select-Object -First 1
  if(-not $p){throw 'FlareSolverr is not running. Start it the way you normally do, then run this again.'}
  $exe=$p.ExecutablePath
  # How is it started here? A scheduled task or a service can be restarted; anything else is left running.
  $kind='none';$name=''
  $t=Get-ScheduledTask|Where-Object{$_.TaskName -ne $task -and ($_.Actions|Where-Object{$_.Execute -and [Environment]::ExpandEnvironmentVariables($_.Execute).Trim('"') -eq $exe})}|Select-Object -First 1
  if($t){$kind='task';$name=($t.TaskPath+$t.TaskName)}
  else{
    $s=Get-CimInstance Win32_Service|Where-Object{$_.ProcessId -and ($_.ProcessId -eq $p.ProcessId -or $_.ProcessId -eq $p.ParentProcessId)}|Select-Object -First 1
    if($s -and $s.Name -ne 'Schedule'){$kind='service';$name=$s.Name}
  }
  Write-Host "FlareSolverr: $exe"
  Write-Host "Started by:   $(if($kind -eq 'none'){'not a task or service, so only its old Chromes will be closed'}else{"$kind '$name'"})"
  New-Item -ItemType Directory $dest -Force|Out-Null
  $q={param($x)$x.Replace("'","''")}
  $c=(Get-Content "$PSScriptRoot\cleanup.ps1" -Raw).Replace('@@EXE@@',(& $q $exe)).Replace('@@KIND@@',$kind).Replace('@@NAME@@',(& $q $name))
  Set-Content "$dest\cleanup.ps1" $c -Encoding UTF8
  $a=New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$dest\cleanup.ps1`""
  $every=New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(15) -RepetitionInterval (New-TimeSpan -Minutes 15)
  $boot=New-ScheduledTaskTrigger -AtStartup;$boot.Delay='PT3M'
  $o=New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 10)
  $w=New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest
  Register-ScheduledTask -TaskName $task -Action $a -Trigger $every,$boot -Settings $o -Principal $w -Description 'Closes hidden Chromes FlareSolverr leaves behind. Every 15 minutes and after Windows starts.' -Force|Out-Null
  Write-Host 'Running the first cleanup...'
  & "$dest\cleanup.ps1"
  Write-Host ''
  Get-Content "$dest\cleanup_log.txt" -Tail 5
  Write-Host "`nInstalled. It now runs every 15 minutes."
}catch{Write-Host "Not installed: $($_.Exception.Message)" -ForegroundColor Red}
