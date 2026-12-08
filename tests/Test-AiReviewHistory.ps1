$ErrorActionPreference='Stop'
$module=Join-Path (Split-Path $PSScriptRoot -Parent) 'src/app/modules/ai-review.ps1'
if(!(Test-Path $module)){$module=Join-Path (Split-Path $PSScriptRoot -Parent) 'modules/ai-review.ps1'}
. $module
function Assert($Pass,[string]$Why){if(!$Pass){throw $Why}}
$folder=Join-Path ([IO.Path]::GetTempPath()) ('FocusRelay-history-test-'+[Guid]::NewGuid().ToString('N'))
$null=[IO.Directory]::CreateDirectory($folder)
$path=Join-Path $folder 'review-history.json'
try {
    Assert (!(Get-AiReviewActivity 'chrome.exe' 'Private lesson' 'https://example.com/lesson' $true)) 'Private browser activity must be excluded.'
    Assert (!(Get-AiReviewActivity 'chrome.exe' 'Unknown privacy' 'https://example.com/lesson')) 'Unknown browser privacy must be excluded.'
    Assert (!(Get-AiReviewActivity 'chrome.exe' 'Local page' 'file:///C:/private.txt' $false)) 'Local browser files must be excluded.'
    Assert (!(Get-AiReviewActivity '1password.exe' 'Vault')) 'Credential tools must be excluded.'
    $web=Get-AiReviewActivity 'chrome.exe' 'ML lesson' 'https://example.com/lesson?token=must-not-persist' $false
    Assert ($web.Domain -eq 'example.com' -and !$web.PSObject.Properties['Url'] -and $web.Id -notmatch 'must-not-persist') 'Store only domain/title, not full URLs or query strings.'
    $app=Get-AiReviewActivity 'C:\Program Files\Microsoft Office\EXCEL.EXE' 'Budget practice.xlsx - Excel'
    Assert ($app.Source -eq 'app' -and $app.App -eq 'excel.exe') 'Capture a foreground desktop app without its executable path.'
    for($i=1;$i -le 7;$i++){
        $review=New-AiReview
        $review.StartedAt=[DateTimeOffset]::Parse('2026-01-01T00:00:00Z').AddDays($i).ToString('o')
        $review.EndedAt=[DateTimeOffset]::Parse($review.StartedAt).AddMinutes(25).ToString('o')
        $review['ApiKey']='must-not-persist-key'
        Add-AiReviewSample $review 0 $app.Id $app.Title $app.Source $app.App $app.Domain
        Add-AiReviewSample $review 1 $app.Id $app.Title $app.Source $app.App $app.Domain
        Add-AiReviewSample $review 2 $web.Id $web.Title $web.Source $web.App $web.Domain
        Add-AiReviewSample $review 3 $web.Id $web.Title $web.Source $web.App $web.Domain
        Save-AiReviewHistory $path $review
    }
    $history=@(Read-AiReviewHistory $path)
    Assert ($history.Count -eq 5 -and $history[0].StartedAt -match '2026-01-08' -and $history[4].StartedAt -match '2026-01-04') 'Only retain the latest five sessions in newest-first order.'
    $saved=[IO.File]::ReadAllText($path)
    Assert ($saved -notmatch 'must-not-persist|https://|Program Files') 'History must not persist a key, URL query or executable path.'
    $lastRows=@(Get-AiHistoryRows @($history[0]))
    $decisions=@{}
    $decisions[$lastRows[0].Id]='Yes'
    $decisions[$lastRows[1].Id]='No'
    Save-AiReviewDecisions $path $lastRows $decisions
    Save-AiReviewContext $path $lastRows 'Worked on Excel and ML.' 'Instrumental music was background support.'
    $history=@(Read-AiReviewHistory $path)
    Assert ($history[0].Summary -eq 'Worked on Excel and ML.') 'A session note must survive reloading from disk.'
    Save-AiReviewHistory $path $review
    $history=@(Read-AiReviewHistory $path)
    Assert ($history.Count -eq 5 -and $history[0].Summary -eq 'Worked on Excel and ML.') 'Saving the same session must update it without duplicating it or losing its context.'
    Assert (@($history[0].Rows | Where-Object Decision -eq 'Yes').Count -eq 1 -and @($history[0].Rows | Where-Object Decision -eq 'No').Count -eq 1) 'Confirmed answers must survive reload and resaving the same session.'
    $combined=@(Get-AiHistoryRows $history)
    Assert (@($combined|Group-Object Id|Where-Object Count -gt 1).Count -eq 0) 'Request row IDs must be unique across sessions.'
    Assert (@($combined|Where-Object InitiallySelected).Count -le 40) 'Default selection must fit one bounded request.'
    Save-AiReviewContext $path $combined 'Do not overwrite separate goals.' ''
    $history=@(Read-AiReviewHistory $path)
    Assert ($history[0].Summary -eq 'Worked on Excel and ML.' -and !$history[1].Summary) 'A combined review must not overwrite each session with one shared goal.'
    [IO.File]::WriteAllText($path,'not JSON')
    $failed=$false
    try{$null=Read-AiReviewHistory $path}catch{$failed=$true}
    Assert ($failed -and [IO.File]::ReadAllText($path) -eq 'not JSON') 'Unreadable history must be reported without modifying it.'
    'History tests passed: app/web metadata, privacy exclusions, five-session rotation, reload, notes, unique IDs and no credentials.'
} finally {
    if([IO.File]::Exists($path)){[IO.File]::Delete($path)}
    [IO.Directory]::Delete($folder)
}
