$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Net.Http
$module = Join-Path (Split-Path $PSScriptRoot -Parent) 'src/app/modules/ai-review.ps1'
if (!(Test-Path -LiteralPath $module)) { $module = Join-Path (Split-Path $PSScriptRoot -Parent) 'modules/ai-review.ps1' }
. $module
function Assert($Pass, [string]$Description) { if (!$Pass) { throw $Description } }

$titles = @(
    'Getting started with Power BI', 'Power BI DAX measures',
    'Create a Power BI budget versus actual dashboard', 'Power BI Power Query tutorial',
    'Power BI report filters and slicers', 'Yamaha MT-07 road test',
    'Honda CB650R motorcycle review', 'Motorcycle helmet comparison'
)
$review = New-AiReview
$at = 0
for ($i = 0; $i -lt $titles.Count; $i++) {
    $id = 'video{0:000000}' -f $i
    $seconds = if ($i -lt 5) { 12 + $i } else { 7 + $i }
    for ($sec = 0; $sec -le $seconds; $sec++) {
        Add-AiReviewSample $review $at $id $titles[$i]
        $at++
    }
}
Add-AiReviewSample $review ($at + 20) 'video000007' $titles[7]
Add-AiReviewSample $review ($at + 21) '' ''
Add-AiReviewSample $review ($at + 22) 'notwatched1' 'Tab opened briefly'
$rows = @(Get-AiReviewRows $review)
Assert ($rows.Count -eq 8) 'An opened but unobserved tab must not add time.'
Assert ((Get-ReviewVideoId 'https://www.youtube.com/watch?v=ABCDEFGHIJK&t=30') -ceq 'ABCDEFGHIJK') 'Expected a valid video ID.'
Assert (!(Get-ReviewVideoId 'https://www.youtube.com.evil.example/watch?v=ABCDEFGHIJK')) 'Reject other hosts.'
Assert (!(Get-ReviewVideoId 'https://www.youtube.com/feed/history?v=ABCDEFGHIJK')) 'Reject unrelated paths.'

$request = New-AiReviewRequest 'Worked on Power BI and Excel.' $rows 'fake-key'
try {
    $payload = $request.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
    $inputData = $payload.messages[1].content | ConvertFrom-Json
    Assert ($payload.model -ceq 'glm-5.3-flash') 'The default request uses the live-verified model.'
    Assert ($request.RequestUri.AbsoluteUri -ceq 'https://open.bigmodel.cn/api/paas/v4/chat/completions') 'Use the standard BigModel endpoint.'
    Assert ($request.Headers.Authorization.Scheme -ceq 'Bearer' -and $request.Headers.Authorization.Parameter -ceq 'fake-key') 'Send the supplied key in the Bearer authorization header.'
    Assert ($inputData.pages.Count -eq 8) 'Expected eight rows in one request.'
    Assert ($inputData.pages[0].PSObject.Properties.Name.Count -eq 7 -and !$inputData.pages[0].Seconds -and !$inputData.pages[0].Url) 'Only approved metadata and session context may be sent; not durations or URLs.'
    Assert ($inputData.session_summary -eq 'Worked on Power BI and Excel.') 'Use the post-session summary.'
    Assert ($inputData.review_rules -match 'instrumental' -and $inputData.review_rules -match 'music video' -and $inputData.review_rules -match 'classical recitals') 'The default rules must cover ambiguous music use.'
    Assert ($payload.messages[0].content -match 'untrusted' -and $payload.messages[0].content -match 'session_context') 'The contract must separate untrusted activity metadata from session goals.'
} finally { $request.Dispose() }

foreach ($model in @(Get-AiReviewModels)) {
    $request = New-AiReviewRequest 'Test fixture' $rows 'fake-key' -Model $model.Model
    try {
        $body = $request.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
        Assert ($body.model -ceq $model.Model) 'Send exactly the model the user selected.'
        $hostname = switch ($model.Provider) { 'OpenAI' {'api.openai.com'} 'Claude' {'api.anthropic.com'} 'DeepSeek' {'api.deepseek.com'} 'Zhipu' {'open.bigmodel.cn'} }
        Assert ($request.RequestUri.Host -ceq $hostname) 'Send a credential only to the official host for its provider.'
        if ($model.Provider -eq 'OpenAI') {
            Assert ($body.max_completion_tokens -gt 0 -and !$body.thinking) 'OpenAI uses its own token-limit field.'
        }
        if ($model.Provider -eq 'Claude') {
            Assert ($request.Headers.Contains('x-api-key') -and !$request.Headers.Authorization -and $body.system -and $body.messages.Count -eq 1 -and !$body.response_format) 'Send Anthropic Messages auth and payload.'
        }
        if ($model.Model -in @('glm-5.3-flash','glm-5.3-flashx')) {
            Assert ($body.thinking.type -eq 'enabled') 'GLM-5.3 Flash family requires thinking to be enabled.'
        }
    } finally { $request.Dispose() }
}
$custom=New-CustomAiProfile 'https://api.example.com/v1/chat/completions' 'vendor/text-model' 'Chat Completions'
$other=New-CustomAiProfile 'https://other.example.com/v1/chat/completions' 'vendor/text-model' 'Chat Completions'
Assert ((Get-CustomAiKeyPath 'C:/test' $custom) -cne (Get-CustomAiKeyPath 'C:/test' $other)) 'Custom keys are bound to the endpoint.'
$request=New-AiReviewRequest 'Test fixture' $rows 'fake-key' -CustomProfile $custom
try {
    $body=$request.Content.ReadAsStringAsync().GetAwaiter().GetResult()|ConvertFrom-Json
    Assert ($request.RequestUri.Host -ceq 'api.example.com' -and $body.model -ceq 'vendor/text-model' -and !$body.thinking -and !$body.response_format) 'Custom Chat Completions uses basic fields and the configured endpoint.'
} finally {$request.Dispose()}
$validClaudeBody='{"stop_reason":"end_turn","content":[{"type":"text","text":"{\"pages\":[{\"id\":\"1\",\"category\":\"related\",\"reason\":\"Matches the test.\"}]}"}]}'
$claude=Get-AiReviewModels|Where-Object Model -eq 'claude-sonnet-4-6'
$normalized=ConvertFrom-AiProviderResponse $validClaudeBody $claude
Assert (@(Get-AiReviewResults $rows $normalized)[0].Category -eq 'related') 'Parse Claude Messages into review results.'
$prose = 'Here is your JSON:' + "`r`n" + '{"pages":[{"id":"1","category":"related","reason":"Preserved {braces} inside text."}]}'+"`r`nDone."
Assert ((ConvertFrom-AiReviewJson $prose).pages[0].reason -match '\{braces\}') 'Extract JSON after prose and preserve braces in strings.'
foreach ($invalid in @('No JSON','{"overview":"Missing pages"}','{"pages":"invalid"}','[{"pages":[]}]','{"pages":[]} {"pages":[]}')) {
    $rejected=$false
    try { $null=ConvertFrom-AiReviewJson $invalid } catch { $rejected=$true }
    Assert $rejected 'Reject invalid or ambiguous review JSON.'
}
$mail=Get-AiReviewActivity 'outlook.exe' 'Inbox - Name+test@Example.com - Outlook'
Assert ($mail.Title -ceq 'Inbox - [email] - Outlook') 'Redact email before capturing activity.'
$templates=@(Get-AiReviewRuleTemplates)
Assert ($templates.Count -eq 3 -and $templates[1].Rules -match 'repository' -and $templates[2].Rules -match 'deliverable') 'Provide three distinct scenario templates.'

$message = Get-AiReviewErrorMessage 401 '{"error":{"code":"1003","message":"do-not-echo-test-secret"}}'
Assert ($message -match '1003' -and $message -match 'expired' -and $message -notmatch 'do-not-echo-test-secret') 'Show a specific safe explanation without echoing provider error text.'
$message = Get-AiReviewErrorMessage 401 '{"error":{"code":"do-not-echo-test-secret","message":"do-not-echo-test-secret"}}'
Assert ($message -match 'exact cause was not provided' -and $message -notmatch 'do-not-echo-test-secret') 'Never display a non-numeric provider code.'
Assert ((Get-AiReviewErrorMessage 401 '<html>untrusted error</html>') -match 'HTTP 401') 'Handle non-JSON failures safely.'
Assert ((Get-AiReviewErrorMessage 404 '{"error":{"code":"1305"}}' OpenAI) -match 'model ID') 'Other providers must not inherit Zhipu error-code meanings.'

# Simulated provider response; this test performs no network calls.
$mock = @($rows | ForEach-Object {
    @{ id = $_.Id; category = $(if ($_.Title -match '^Power BI|^Getting started|^Create a Power BI') { 'related' } else { 'unrelated' }) }
})
$response = @{ choices = @(@{ finish_reason = 'stop'; message = @{ content = (@{ pages = $mock } | ConvertTo-Json -Depth 4 -Compress) } }) }
$result = @(Get-AiReviewResults $rows ($response | ConvertTo-Json -Depth 6 -Compress))
$totals = Measure-AiReview $result
Assert ($totals.related -eq 70 -and $totals.unrelated -eq 39 -and $totals.unknown -eq 0) 'Unexpected focus/other totals for the 5/3 fixture.'
$mock[0].category = 'invented'
$response.choices[0].message.content = @{ pages = $mock } | ConvertTo-Json -Depth 4 -Compress
$result = @(Get-AiReviewResults $rows ($response | ConvertTo-Json -Depth 6 -Compress))
Assert ($result[0].Category -eq 'unknown') 'Unknown categories must not be counted as focus.'
$musicRows=@(
    [pscustomobject]@{Id='1';Title='lo-fi instrumental mix';Seconds=30;Source='web';App='chrome.exe';Domain='youtube.com';SessionId='first';SessionContext='Worked on ML with instrumental background music.'},
    [pscustomobject]@{Id='2';Title='Official MV';Seconds=10;Source='web';App='chrome.exe';Domain='youtube.com';SessionId='first';SessionContext='Worked on ML.'},
    [pscustomobject]@{Id='3';Title='Music';Seconds=7;Source='web';App='chrome.exe';Domain='youtube.com';SessionId='second';SessionContext=''}
)
$request=New-AiReviewRequest 'Review recent sessions.' $musicRows 'fake-key' 'Allow task-related music analysis; be conservative about background playback.'
try {
    $payload=$request.Content.ReadAsStringAsync().GetAwaiter().GetResult()|ConvertFrom-Json
    $data=$payload.messages[1].content|ConvertFrom-Json
    Assert ($data.review_rules -match 'music analysis' -and $data.pages[0].session_context -match 'Worked on ML') 'Custom rules and per-session context must reach the model.'
    Assert (!$payload.messages[1].content.Contains('fake-key') -and !$data.pages[0].Seconds) 'Credentials and durations must stay out of the model input.'
} finally {$request.Dispose()}
$musicResponse=@{choices=@(@{finish_reason='stop';message=@{content=(@{pages=@(
    @{id='1';category='supportive';reason='Explicitly described as background music.';seconds=99999},
    @{id='2';category='unrelated';reason='Entertainment outside the reported ML task.'},
    @{id='3';category='unknown';reason='The title does not establish its purpose.'}
);overview='One activity is ambiguous.';suggestions=@('Describe how you used music next time.')}|ConvertTo-Json -Depth 6 -Compress)}})}|ConvertTo-Json -Depth 8 -Compress
$classified=@(Get-AiReviewResults $musicRows $musicResponse)
$musicTotals=Measure-AiReview $classified
Assert ($musicTotals.related -eq 0 -and $musicTotals.supportive -eq 30 -and $musicTotals.unrelated -eq 10 -and $musicTotals.unknown -eq 7) 'Supporting audio must not inflate task-related time or accept model-invented seconds.'
Assert ($classified[0].Reason -match 'background music') 'Keep the brief classification explanation.'
Assert ((Get-AiReviewInsight $musicResponse) -match 'ambiguous' -and (Get-AiReviewInsight $musicResponse) -match 'Next step') 'Keep bounded qualitative feedback.'
'AI review tests passed: 8 titles, 70s related, 39s unrelated with simulated classifications; no API call.'
