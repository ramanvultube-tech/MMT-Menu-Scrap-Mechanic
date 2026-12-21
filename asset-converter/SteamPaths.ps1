function Find-ScrapMechanic([string]$SteamRoot) {
    $rootFolders = if ($SteamRoot) { @($SteamRoot) } else {
        @(
            (Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath,
            (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam' -ErrorAction SilentlyContinue).InstallPath,
            (Join-Path ${env:ProgramFiles(x86)} 'Steam')
        ) | Where-Object { $_ } | Select-Object -Unique
    }

    foreach ($root in $rootFolders) {
        $libraries = @($root)
        $list = Join-Path $root 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $list -PathType Leaf) {
            foreach ($match in [regex]::Matches([IO.File]::ReadAllText($list), '(?m)^\s*"(?:path|\d+)"\s+"([^"\r\n]+)"')) {
                $path = $match.Groups[1].Value.Replace('\\', '\')
                if ([IO.Path]::IsPathRooted($path)) { $libraries += $path }
            }
        }
        foreach ($library in ($libraries | Select-Object -Unique)) {
            $apps = Join-Path $library 'steamapps'
            $manifest = Join-Path $apps 'appmanifest_387990.acf'
            if (!(Test-Path -LiteralPath $manifest -PathType Leaf)) { continue }
            $install = [regex]::Match([IO.File]::ReadAllText($manifest), '"installdir"\s+"([^"]+)"')
            if (!$install.Success) { continue }
            $folder = Join-Path (Join-Path $apps 'common') $install.Groups[1].Value
            if (Test-Path -LiteralPath (Join-Path $folder 'Release\ScrapMechanic.exe') -PathType Leaf) {
                return (Get-Item -LiteralPath $folder).FullName
            }
        }
    }
    throw 'Scrap Mechanic was not found in the registered Steam libraries.'
}
