param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet("status", "tree", "open", "save", "reload", "create", "update", "delete", "screenshot", "play", "stop")]
    [string]$Command,

    [Parameter(Position = 1)]
    [string]$PayloadJson = "{}",

    [int]$Port = 6060
)

$base = "http://127.0.0.1:$Port"
$routes = @{
    "status"     = @{ Method = "GET";  Path = "/status" }
    "tree"       = @{ Method = "GET";  Path = "/scene/tree" }
    "open"       = @{ Method = "POST"; Path = "/scene/open" }
    "save"       = @{ Method = "POST"; Path = "/scene/save" }
    "reload"     = @{ Method = "POST"; Path = "/scene/reload" }
    "create"     = @{ Method = "POST"; Path = "/node/create" }
    "update"     = @{ Method = "POST"; Path = "/node/update" }
    "delete"     = @{ Method = "POST"; Path = "/node/delete" }
    "screenshot" = @{ Method = "POST"; Path = "/editor/screenshot" }
    "play"       = @{ Method = "POST"; Path = "/editor/play" }
    "stop"       = @{ Method = "POST"; Path = "/editor/stop" }
}

$route = $routes[$Command]
try {
    if ($route.Method -eq "GET") {
        $resp = Invoke-RestMethod -Uri "$base$($route.Path)" -Method Get -TimeoutSec 5
    } else {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($PayloadJson)
        $resp = Invoke-RestMethod -Uri "$base$($route.Path)" -Method Post -Body $bytes -ContentType "application/json; charset=utf-8" -TimeoutSec 8
    }
    $resp | ConvertTo-Json -Depth 12
} catch {
    Write-Error "AGY Editor Bridge unreachable at $base ($($_.Exception.Message)). Open the project in Godot Editor with 'AGY Editor Bridge' enabled."
    exit 1
}
