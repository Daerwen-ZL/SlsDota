# Verification for A + B in a normal (non-Bypass) shell
$machine = (Get-ItemProperty 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' -Name Path).Path
$user    = [Environment]::GetEnvironmentVariable('Path','User')
$env:Path = $machine + ';' + $user

Write-Output "=== A. ExecutionPolicy ==="
Get-ExecutionPolicy -List | Format-Table -AutoSize
Write-Output ("Effective (LocalMachine scope) = " + (Get-ExecutionPolicy -Scope LocalMachine))
Write-Output ("Effective (CurrentUser  scope) = " + (Get-ExecutionPolicy -Scope CurrentUser))

Write-Output "`n=== B. 命令解析顺序 ==="
foreach($c in @('bash','sh','ls','grep','find','sort','timeout','git','node','npm','code')){
    $r = & where.exe $c 2>$null
    if($r){ "{0,-8} -> {1}" -f $c, ($r -join '  |  ') } else { "{0,-8} -> 未找到" -f $c }
}

Write-Output "`n=== 版本 / 可用性 ==="
& bash --version | Select-Object -First 1
& ls --version | Select-Object -First 1
& grep --version | Select-Object -First 1
& npm --version
& git --version
& node --version
(& code --version) -join ' | '

Write-Output "`n=== bash 内部可用性 ==="
& bash -c 'echo "BASH=$BASH_VERSION"; ls / >/dev/null && echo "ls OK"; echo abc | grep b && echo "grep OK"; pwd'

Write-Output "`n=== System32 工具未被顶替 ==="
& cmd /c "echo test | find /i `"test`" && echo FIND_OK"
