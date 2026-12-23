param(
	[Parameter(Mandatory = $true)]
	[string]$RequestFile
)

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

if (-not (Test-Path -LiteralPath $RequestFile)) {
	Write-Error "Request file not found: $RequestFile"
	exit 2
}

$raw = [System.IO.File]::ReadAllText($RequestFile, [System.Text.Encoding]::UTF8)
$req = $raw | ConvertFrom-Json

if ($req.work_dir -and (Test-Path -LiteralPath $req.work_dir)) {
	Set-Location -LiteralPath $req.work_dir
}

$cliArgs = @()
if ($req.continue -eq $true) {
	$cliArgs += "-c"
}
if ($req.auto_approve -eq $true) {
	$cliArgs += "--dangerously-skip-permissions"
}
if ($req.extra_args) {
	foreach ($a in $req.extra_args) {
		$cliArgs += [string]$a
	}
}
$cliArgs += "-p"
$cliArgs += [string]$req.prompt

$global:LASTEXITCODE = 0
$lines = & $req.agy_exe @cliArgs 2>&1 | ForEach-Object {
	if ($_ -is [System.Management.Automation.ErrorRecord]) {
		$_.ToString()
	} else {
		[string]$_
	}
}
$exitCode = $LASTEXITCODE
$text = ($lines -join "`n").Trim()

if ($req.output_file) {
	[System.IO.File]::WriteAllText([string]$req.output_file, $text, [System.Text.UTF8Encoding]::new($false))
} else {
	if ($text -ne "") {
		Write-Output $text
	}
}
exit $exitCode
