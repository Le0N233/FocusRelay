# Runs inside the disposable EXE smoke test, using its real start/timer/stop
# handlers with synthetic ActivityWatch events. No browsing history or API call.
$savedLatest=${function:Get-Latest}
$savedRest=${function:Invoke-RestMethod}
try {
    function Invoke-RestMethod {
        param($Uri,$TimeoutSec)
        if($Uri -like '*/info'){return [pscustomobject]@{hostname='test'}}
        if($Uri -like '*/buckets/'){
            return [pscustomobject]@{
                window=[pscustomobject]@{id='window';type='currentwindow';hostname='test'}
                web=[pscustomobject]@{id='aw-watcher-web-chrome_test';type='web.tab.current';hostname='test'}
            }
        }
        throw 'Unexpected review fixture endpoint'
    }
    function Get-Latest($Bucket) {
        if($Bucket.type -eq 'web.tab.current'){
            $stamp=[DateTimeOffset]::UtcNow.AddSeconds($(if($script:reviewFixtureStale){-300}else{0})).ToString('o')
            return [pscustomobject]@{timestamp=$stamp;duration=0;data=@{url='https://example.com/ml-lesson?token=not-for-storage';title='ML lesson';incognito=$script:reviewFixturePrivacy}}
        }
        $title=if($script:testApp -eq 'chrome.exe'){'ML lesson - Google Chrome'}else{'ML notes.py - editor'}
        [pscustomobject]@{timestamp=[DateTimeOffset]::UtcNow.ToString('o');duration=0;data=@{app=$script:testApp;title=$title;url=''}}
    }
    $script:aiReviewEnabled=$true;$script:aiReviewKey=$null
    $script:testIdle=0;$script:testElapsed=0;$script:testExtraElapsed=0;$script:testApp='code.exe'
    $script:reviewFixturePrivacy=$false;$script:reviewFixtureStale=$false
    $null=$click.Invoke($start,@([EventArgs]::Empty))
    for($sec=0;$sec -le 4;$sec++){$script:testElapsed=$sec;$null=$tick.Invoke($timer,@([EventArgs]::Empty))}
    $script:testApp='chrome.exe'
    for($sec=5;$sec -le 9;$sec++){$script:testElapsed=$sec;$null=$tick.Invoke($timer,@([EventArgs]::Empty))}
    $rows=@(Get-AiReviewRows $script:aiReview)
    if($rows.Count -ne 2 -or ($rows|Measure-Object Seconds -Sum).Sum -ne 8){throw 'App/web review capture must credit only consecutive matching foreground samples.'}
    if(@($rows|Where-Object Source -eq 'app').Count -ne 1 -or @($rows|Where-Object Source -eq 'web').Count -ne 1){throw 'Both app and webpage sources must be represented.'}
    $script:reviewFixturePrivacy=$true
    for($sec=10;$sec -le 13;$sec++){$script:testElapsed=$sec;$null=$tick.Invoke($timer,@([EventArgs]::Empty))}
    $script:reviewFixturePrivacy=$null
    for($sec=14;$sec -le 17;$sec++){$script:testElapsed=$sec;$null=$tick.Invoke($timer,@([EventArgs]::Empty))}
    $script:reviewFixturePrivacy=$false;$script:reviewFixtureStale=$true
    for($sec=18;$sec -le 21;$sec++){$script:testElapsed=$sec;$null=$tick.Invoke($timer,@([EventArgs]::Empty))}
    $script:testApp='excel.exe';$script:testIdle=120
    for($sec=22;$sec -le 25;$sec++){$script:testElapsed=$sec;$null=$tick.Invoke($timer,@([EventArgs]::Empty))}
    if((@(Get-AiReviewRows $script:aiReview)|Measure-Object Seconds -Sum).Sum -ne 8){throw 'Private/unknown browser privacy, stale pages and idle apps must not add review time.'}
    Stop-Session
    Save-AiReviewHistory $script:aiReviewHistoryPath $script:aiReview
    $saved=@(Read-AiReviewHistory $script:aiReviewHistoryPath)
    if(!$saved.Count -or $saved[0].Rows.Count -ne 2 -or ($saved[0].Rows|Measure-Object Seconds -Sum).Sum -ne 8){throw 'The stopped session must reload with its original local app/web estimates.'}
    'AI review integration tested: real app/timer handlers, app+web metadata, private/stale/idle exclusions and local history reload (synthetic events, no API call).'
} finally {
    $script:aiReviewEnabled=$false
    Set-Item Function:Get-Latest -Value $savedLatest
    Set-Item Function:Invoke-RestMethod -Value $savedRest
}
