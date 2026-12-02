Add-BuildTask PSModuleBuild @{
    If      = $PSModuleSourcePath
    Inputs  = { Get-ChildItem -Path $PSModuleSourceRoot -Recurse -Filter *.ps* }
    Outputs = { Join-Path $OutputRoot $PSModuleName "$PSModuleName.psm1" } # don't take off the script block, need to resolve AFTER init
    Jobs    = "PSModuleRestore", "GitVersion", {
        $InformationPreference = "Continue"

        $SemVer = $GitVersion.$PSModuleName.InformationalVersion

        $SourcePathsToBuild = @(
            "[Ee]num", "[Cc]lasses", "[Pp]rivate", "[Pp]ublic", "[Vv]iews"
        )
        Write-Information "Build-Module -SourcePath $PSModuleSourcePath -SourceDirectories $SourcePathsToBuild -Destination $PSModuleOutputPath -SemVer $SemVer"
        $Module = Build-Module -SourcePath $PSModuleSourcePath -SourceDirectories $SourcePathsToBuild -Destination $PSModuleOutputPath -SemVer $SemVer -Verbose:$Verbose -Debug:$Debug -Passthru

        # The built manifest must carry the version GitVersion computed (same check as johnso515/tasks). If -SemVer
        # is lost on the way, ModuleBuilder silently falls back to the source manifest's ModuleVersion.
        $Expected = $GitVersion.$PSModuleName.MajorMinorPatch
        $BuiltManifest = Join-Path $Module.ModuleBase "$PSModuleName.psd1"
        $Built = (Import-PowerShellDataFile -Path $BuiltManifest).ModuleVersion
        if ($Expected -and [version]$Built -ne [version]$Expected) {
            throw "Built manifest '$BuiltManifest' has ModuleVersion $Built, but GitVersion computed $Expected."
        }
        Write-Information "ModuleVersion $Built matches GitVersion"

        if ($DotNetPublishRoot -and (Test-Path $DotNetPublishRoot)) {
            $Libraries = New-Item (Join-Path $Module.ModuleBase lib) -Type Directory -Force | Convert-Path
            Get-ChildItem $DotNetPublishRoot
            | Where-Object { $_.BaseName -notmatch "System.*" -and $_.Extension -notin ".nupkg" }
            | Copy-Item -Destination $Libraries -Recurse
        }
    }
}
