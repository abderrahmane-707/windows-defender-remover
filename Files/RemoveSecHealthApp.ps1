$remove_appx = @("SecHealthUI")
$skip = @()
$provisioned = Get-AppxProvisionedPackage -Online
$appxpackage = Get-AppxPackage -AllUsers
$store = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\AppxAllUserStore'
$users = @('S-1-5-18')
if (Test-Path $store) {
    $users += $((Get-ChildItem $store -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like '*S-1-5-21*' }).PSChildName)
}

foreach ($choice in $remove_appx) {
    if ('' -eq $choice.Trim()) { continue }

    foreach ($appx in $($provisioned | Where-Object { $_.PackageName -like "*$choice*" })) {
        $skipPackage = $false
        foreach ($no in $skip) {
            if ($appx.PackageName -like "*$no*") { $skipPackage = $true }
        }
        if ($skipPackage) { continue }

        $PackageName = $appx.PackageName
        $PackageFamilyName = $appx.PackageFamilyName
        if ([string]::IsNullOrWhiteSpace($PackageFamilyName)) {
            $parts = $PackageName -split '_'
            if ($parts.Count -ge 2) { $PackageFamilyName = '{0}_{1}' -f $parts[0], $parts[-1] }
        }
        if ([string]::IsNullOrWhiteSpace($PackageFamilyName)) { continue }

        New-Item "$store\Deprovisioned\$PackageFamilyName" -Force | Out-Null
        foreach ($sid in $users) {
            New-Item "$store\EndOfLife\$sid\$PackageName" -Force | Out-Null
        }
        dism /online /set-nonremovableapppolicy /packagefamily:$PackageFamilyName /nonremovable:0 | Out-Null
        Remove-AppxProvisionedPackage -PackageName $PackageName -Online -AllUsers | Out-Null
    }

    foreach ($appx in $($appxpackage | Where-Object { $_.PackageFullName -like "*$choice*" })) {
        $skipPackage = $false
        foreach ($no in $skip) {
            if ($appx.PackageFullName -like "*$no*") { $skipPackage = $true }
        }
        if ($skipPackage) { continue }

        $PackageFullName = $appx.PackageFullName
        $PackageFamilyName = $appx.PackageFamilyName
        if ([string]::IsNullOrWhiteSpace($PackageFamilyName)) {
            $parts = $PackageFullName -split '_'
            if ($parts.Count -ge 2) { $PackageFamilyName = '{0}_{1}' -f $parts[0], $parts[-1] }
        }
        if ([string]::IsNullOrWhiteSpace($PackageFamilyName)) { continue }

        New-Item "$store\Deprovisioned\$PackageFamilyName" -Force | Out-Null
        foreach ($sid in $users) {
            New-Item "$store\EndOfLife\$sid\$PackageFullName" -Force | Out-Null
        }
        dism /online /set-nonremovableapppolicy /packagefamily:$PackageFamilyName /nonremovable:0 | Out-Null
        Remove-AppxPackage -Package $PackageFullName -AllUsers | Out-Null
    }
}
