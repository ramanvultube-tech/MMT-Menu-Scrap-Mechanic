function New-MMTLocalResources([string]$GameRoot){
    $ErrorActionPreference='Stop'
    if(!('MMTLocalResources' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'LocalResources.cs')}
    $mode=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'playtest/Mode/description.json') -Raw|ConvertFrom-Json
    $work=Join-Path $PSScriptRoot ('generated-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($work)
    $resources=@{
        'EmptyPlaytest.db'='playtest/EmptyPlaytest.db'
        'Blank.tile'='asset-converter/Blank.tile'
        'Gui/IconMap.xml'='playtest/RenderedIcons/IconMap.xml'
        'Gui/IconMap.png'='playtest/RenderedIcons/IconMap.png'
    }
    try{
        [MMTLocalResources]::Save((Join-Path $GameRoot 'Release/ScrapMechanic.exe'),$mode.localId,(Join-Path $work 'EmptyPlaytest.db'))
        [MMTLocalResources]::Blank((Join-Path $work 'Blank.tile'))
        . (Join-Path $PSScriptRoot 'playtest/CreativeContent.ps1')
        $kit=Get-CreativeKit
        $count=Export-CreativeIcons @($kit.Keys) '' $work -StockOnly
        if($count -ne $kit.Count){throw "Only $count of $($kit.Count) playtest icons found. Verify the game files in Steam."}
        foreach($file in $resources.Keys){
            $target=Join-Path $PSScriptRoot $resources[$file]
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
            [IO.File]::Copy((Join-Path $work $file),$target,$true)
        }
    } finally {
        foreach($file in $resources.Keys){
            $temp=Join-Path $work $file
            if(Test-Path -LiteralPath $temp -PathType Leaf){Remove-Item -LiteralPath $temp -Force}
        }
        foreach($dir in @((Join-Path $work 'Gui'),$work)){
            if([IO.Directory]::Exists($dir) -and ![IO.Directory]::GetFileSystemEntries($dir).Length){[IO.Directory]::Delete($dir)}
        }
    }
}
