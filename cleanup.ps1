# FlareSolverr cleanup for Windows. Runs every 15 minutes and after Windows starts.
# Closes only FlareSolverr and the hidden Chromes it opened, and only when too many pile up,
# then starts FlareSolverr again. What it did is in cleanup_log.txt next to this file.
param([int]$MaxProcs=60,[int]$MaxMB=3000)
$ErrorActionPreference='SilentlyContinue'
$exe='@@EXE@@'        # filled in by install.bat
$kind='@@KIND@@'      # how FlareSolverr is started here: task, service or none
$name='@@NAME@@'      # the name of that task or service
$dir=(Split-Path $exe)+'\'
$log=Join-Path $PSScriptRoot 'cleanup_log.txt'
function Log($t){
  if((Test-Path $log) -and (Get-Item $log).Length -gt 500KB){Get-Content $log -Tail 500|Set-Content "$log.tmp";Move-Item "$log.tmp" $log -Force}
  "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $t"|Add-Content $log
}
function Get-Targets($all){
  $by=@{};$kids=@{}
  foreach($p in $all){$by[[int]$p.ProcessId]=$p}
  foreach($p in $all){$k=[int]$p.ParentProcessId;if(-not $kids.ContainsKey($k)){$kids[$k]=New-Object Collections.ArrayList};[void]$kids[$k].Add($p)}
  $hit=@{};$q=New-Object Collections.Queue
  foreach($p in $all){
    $own=$p.ExecutablePath -and $p.ExecutablePath.StartsWith($dir,[StringComparison]::OrdinalIgnoreCase)
    # leftover hidden Chrome whose opener is gone: temp profile + remote control switch
    $lost=$p.Name -eq 'chrome.exe' -and -not $by.ContainsKey([int]$p.ParentProcessId) -and $p.CommandLine -match '--remote-debugging-port' -and $p.CommandLine -match '--user-data-dir="?[^"]*\\Temp\\tmp\w{6,10}\b'
    if($own -or $lost){$q.Enqueue($p)}
  }
  while($q.Count){
    $p=$q.Dequeue();$id=[int]$p.ProcessId
    if($hit.ContainsKey($id)){continue}
    $hit[$id]=$p
    if($kids.ContainsKey($id)){foreach($c in $kids[$id]){
      # a child must be newer than its parent (Windows reuses process numbers)
      if($c.CreationDate -ge $p.CreationDate -and $c.Name -match '^(chrome|chromedriver|undetected_chromedriver|flaresolverr|conhost)\.exe$'){$q.Enqueue($c)}}}
  }
  ,@($hit.Values)
}
function Snap{Get-CimInstance Win32_Process -Property ProcessId,ParentProcessId,Name,ExecutablePath,CommandLine,CreationDate,PrivatePageCount}
function FreeGB{'{0:n1}' -f ((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB)}
function Run-Tool($a){ # schtasks with a time limit, so a stuck Task Scheduler can't hang us
  $x=Start-Process "$env:SystemRoot\System32\schtasks.exe" -ArgumentList $a -WindowStyle Hidden -PassThru
  if(-not $x.WaitForExit(20000)){$x.Kill();Log "schtasks $a timed out"}
}
function Kill-All($t){
  # FlareSolverr first so it can't open more, then its Chromes
  foreach($p in ($t|Sort-Object @{e={$_.Name -ne 'flaresolverr.exe'}})){try{[Diagnostics.Process]::GetProcessById([int]$p.ProcessId).Kill()}catch{}}
}
Log "check started by $env:USERNAME"
$t=Get-Targets (Snap)
if($kind -eq 'none'){
  # Nothing here can start FlareSolverr again, so leave it running and close only Chromes older than 15 minutes.
  $old=(Get-Date).AddMinutes(-15)
  $c=@($t|Where-Object{$_.Name -ne 'flaresolverr.exe' -and $_.CreationDate -lt $old})
  $mb=[int](($t|Measure-Object PrivatePageCount -Sum).Sum/1MB)
  if($t.Count -le $MaxProcs -and $mb -le $MaxMB){Log "ok: $($t.Count) processes, $mb MB";exit}
  $before=FreeGB
  Kill-All $c
  Start-Sleep 3
  Log "closed $($c.Count) old Chrome processes; free memory $before GB -> $(FreeGB) GB"
  exit
}
$n=$t.Count;$mb=[int](($t|Measure-Object PrivatePageCount -Sum).Sum/1MB)
$up=@($t|Where-Object{$_.Name -eq 'flaresolverr.exe'}).Count -gt 0
if($up -and $n -le $MaxProcs -and $mb -le $MaxMB){Log "ok: $n processes, $mb MB";exit}
if($n){
  $before=FreeGB
  Log "too many or leftovers: $n processes, $mb MB; closing"
  foreach($i in 1..5){
    Kill-All $t
    Start-Sleep 3
    $t=Get-Targets (Snap)
    if($t.Count -eq 0){break}
  }
  Log "closed; $($t.Count) still open; free memory $before GB -> $(FreeGB) GB"
}
if($kind -eq 'task'){
  Run-Tool "/End /TN `"$name`""
  Start-Sleep 2
  Run-Tool "/Run /TN `"$name`""
}else{
  # Windows may already have restarted the service by itself
  try{if((Get-Service -Name $name -ErrorAction Stop).Status -ne 'Running'){Start-Service -Name $name -ErrorAction Stop}}catch{Log "could not start the service: $($_.Exception.Message)"}
}
Start-Sleep 12
if(Get-Process flaresolverr){Log 'FlareSolverr started'}else{Log 'FlareSolverr did not start; trying again next time'}
