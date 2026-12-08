param([switch]$Preview,[switch]$HistoryPreview,[string]$CapturePath)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms,System.Drawing,System.Net.Http
$app = Join-Path (Split-Path $PSScriptRoot -Parent) 'src/app'
if (!(Test-Path $app)) { $app = Split-Path $PSScriptRoot -Parent }
. (Join-Path $app 'ui/dpi.ps1')
. (Join-Path $app 'modules/ai-review.ps1')
. (Join-Path $app 'ui/ai-review-dialog.ps1')
[Windows.Forms.Application]::EnableVisualStyles()
$form = [Windows.Forms.Form]::new()
$form.Font = [Drawing.Font]::new('Segoe UI',9)
$script:aiReviewKey = $null
$rows = @(1..40 | ForEach-Object {
    [pscustomobject]@{Id=[string]$_;Seconds=16;Title=('Sample Power BI lesson {0}: a deliberately long public test title for horizontal scrolling and window resizing' -f $_);Source='app';App='code.exe';Domain=''}
})
$sampleSessions=@(1..5|ForEach-Object{
    [pscustomobject]@{Id=[Guid]::NewGuid().ToString();StartedAt=[DateTimeOffset]::UtcNow.AddDays(-$_).ToString('o');EndedAt=[DateTimeOffset]::UtcNow.AddDays(-$_).AddMinutes(25).ToString('o');Summary=('Sample session {0}: worked on Excel and ML; instrumental music was background support.' -f $_);Rules='';Rows=$rows}
})
function Assert($Pass,[string]$Reason) { if (!$Pass) { throw $Reason } }
function Check-ReviewLayout($View,[string]$Label) {
    $w = $View.Window
    $w.PerformLayout()
    [Windows.Forms.Application]::DoEvents()
    $line = $w.Font.Height
    Assert (!$w.HorizontalScroll.Visible -and !$w.VerticalScroll.Visible) "$Label`: unexpected whole-window scrollbar."
    Assert ($View.Summary.Height -ge $line*3) "$Label`: summary is clipped."
    Assert ($View.Result.Height -ge $line*6) "$Label`: result is clipped."
    if ($View.List.Height -lt $line*3) {
        [pscustomobject]@{Client=$w.ClientSize.ToString();Font=$w.Font.ToString();Layout=$View.Layout.Bounds.ToString();Controls=@($View.Layout.Controls | ForEach-Object {@{Type=$_.GetType().Name;Text=$_.AccessibleName;Bounds=$_.Bounds.ToString();Preferred=$_.PreferredSize.ToString()}})} | ConvertTo-Json -Depth 5 -Compress | Write-Output
        throw "$Label`: list has no usable viewport."
    }
    $ordered = @($View.Layout.Controls | Sort-Object Top)
    for ($i=1;$i -lt $ordered.Count;$i++) {
        Assert ($ordered[$i].Top -ge $ordered[$i-1].Bottom) "$Label`: neighboring regions overlap."
    }
    foreach ($control in $View.Layout.Controls) {
        Assert ($control.Right -le $View.Layout.ClientSize.Width -and $control.Bottom -le $View.Layout.ClientSize.Height) "$Label`: content falls outside the window."
    }
    foreach ($button in @($View.Send,$View.Close,$View.ResetRules)) {
        Assert ($button.Width -ge $button.PreferredSize.Width) "$Label`: button text is clipped."
    }
    $View.Result.SelectionStart = $View.Result.TextLength
    $View.Result.ScrollToCaret()
    $View.Result.SelectionStart = 0
    $View.Result.SelectionLength = 0
    $View.Result.ScrollToCaret()
    Assert ($View.Result.GetPositionFromCharIndex(0).Y -ge 0) "$Label`: result cannot scroll back to its first line."
    $View.Summary.SelectionStart = $View.Summary.TextLength
    $View.Summary.ScrollToCaret()
    $View.Summary.SelectionStart = 0
    $View.Summary.SelectionLength = 0
    $View.Summary.ScrollToCaret()
    Assert ($View.Summary.GetPositionFromCharIndex(0).Y -ge 0) "$Label`: summary cannot scroll back to its first line."
    $View.List.TopIndex = 30
    $View.List.TopIndex = 0
    Assert ($View.List.TopIndex -eq 0) "$Label`: video list cannot return to its first row."
    $View.ContextTabs.SelectedIndex=1
    $View.Instructions.Text='Custom music-use rules.'
    $View.ResetRules.PerformClick()
    Assert ($View.Instructions.Text -match 'instrumental' -and $View.ContextTabs.SelectedIndex -eq 1) "$Label`: editable AI rules cannot be reset."
    $View.Templates.SelectedIndex=2
    Assert ($View.Instructions.Text -match 'repository') "$Label`: coding template must load as editable rules."
    $View.Templates.SelectedIndex=3
    Assert ($View.Instructions.Text -match 'deliverable') "$Label`: admin template must load as editable rules."
    $View.Templates.SelectedIndex=1
    $View.ContextTabs.SelectedIndex=0
}
if ($HistoryPreview) {
    $historyView=New-AiHistoryView $sampleSessions
    $historyView.Window.Text='FocusRelay - Recent sessions preview (sample data)'
    $historyView.Note.Text='Sample data only. Preview the five sessions and AI rules; this window sends no API requests.'
    $historyView.Forget.Enabled=$false
    $historyView.Close.Add_Click({param($sender,$eventArgs)$sender.FindForm().Close()})
    $historyView.Open.Add_Click({param($sender,$eventArgs)
        $dialog=$sender.FindForm();$h=$dialog.Tag
        $chosen=@($h.Cards.Controls | Where-Object Checked | ForEach-Object Tag)
        if(!$chosen.Count){return}
        $child=New-AiSessionReviewView @(Get-AiHistoryRows $chosen)
        $child.Window.Text='FocusRelay - Multi-session review preview (sample data)'
        $child.ResultLabel.Text='Sample preview - no AI request'
        $child.Result.Text='This is a layout preview with sample sessions. Check AI prompt / rules for music, MV and other grey areas. Supporting media stays separate from task-related time. No API request has been sent.'
        $child.Close.Add_Click({param($sender,$eventArgs)$sender.FindForm().Close()})
        try{$null=$child.Window.ShowDialog($dialog)}finally{$child.Window.Dispose()}
    })
    try{$null=$historyView.Window.ShowDialog()}finally{$historyView.Window.Dispose();$form.Dispose()}
    return
}
if ($Preview) {
    $script:aiProviderKeys = @{Custom=$true}
    $script:customAiProfile = New-CustomAiProfile 'https://api.openai.com/v1/chat/completions' 'gpt-5.4-mini' 'Chat Completions'
    $sample=@('Unit tests for a CSV import','Data validation documentation','Fix duplicate-row handling','Instrumental piano mix','Console launch trailer')
    $previewRows=@(0..4 | ForEach-Object { [pscustomobject]@{Id=[string]$_;Seconds=20+$_*11;Title=$sample[$_];Source='web';Domain='example.com'} })
    $view = New-AiSessionReviewView $previewRows
    $view.Window.Text = 'FocusRelay - Review preview (sample data)'
    $view.Summary.Text = 'Fixed duplicate records in a CSV importer and added regression tests.'
    $view.Templates.SelectedIndex=2
    $view.ResultLabel.Text = 'Sample data · No API request'
    $view.Result.Text = 'The provider receives checked activity metadata, notes and review rules. Foreground durations stay local.'
    $view.Send.Enabled=$false
    $view.Close.Add_Click({$view.Window.Close()})
    try {
        if ($CapturePath) {
            $view.Window.Show()
            [Windows.Forms.Application]::DoEvents()
            $bitmap=[Drawing.Bitmap]::new($view.Layout.Width,$view.Layout.Height)
            try {
                $view.Layout.DrawToBitmap($bitmap,[Drawing.Rectangle]::new(0,0,$bitmap.Width,$bitmap.Height))
                $bitmap.Save($CapturePath,[Drawing.Imaging.ImageFormat]::Png)
            } finally {$bitmap.Dispose()}
        } else { $null=$view.Window.ShowDialog() }
    } finally { $view.Window.Dispose(); $form.Dispose() }
    return
}
foreach ($factor in @(1.0,1.25,1.5,2.0)) {
    $view = New-AiSessionReviewView $rows
    try {
        $view.Window.Show()
        $nativeScale = [GuardDpi]::GetDpiForWindow($view.Window.Handle)/96.0
        # Avoid multiplying the monitor's existing DPI a second time.
        $view.Window.Font = [Drawing.Font]::new('Segoe UI',[single](9*$factor/$nativeScale))
        $view.Window.ClientSize = [Drawing.Size]::new([int](680*$factor),[int](620*$factor))
        $view.Summary.Text = ('A long test summary that can be scrolled in its own input field. '*6).Substring(0,390)
        $view.Result.Text = (1..40 | ForEach-Object {"Result line $_ - public layout fixture."}) -join "`r`n"
        Check-ReviewLayout $view "Font/layout scale $factor"
        $view.Window.Size = $view.Window.MinimumSize
        Check-ReviewLayout $view "Minimum window at scale $factor"
        'Review layout passed at scale {0}: separate regions, resize, and scroll down/back up.' -f $factor
    } finally { $view.Window.Dispose() }
}
$historyView=New-AiHistoryView $sampleSessions
try {
    $historyView.Window.Show();[Windows.Forms.Application]::DoEvents()
    $cards=@($historyView.Cards.Controls)
    Assert ($cards.Count -eq 5 -and @($cards | Where-Object Checked).Count -eq 5) 'All five saved sessions must be selectable.'
    foreach($card in $cards){$card.Checked=$false}
    Assert (!$historyView.Open.Enabled) 'An empty selection cannot be previewed.'
    $cards[0].Checked=$true
    Assert ($historyView.Open.Enabled -and $historyView.Open.Text -eq 'Preview 1 session') 'The preview action reflects the selected session count.'
    Assert ($historyView.Open.Visible -and $historyView.Open.Width -ge $historyView.Open.PreferredSize.Width) 'The multi-session preview action must fit.'
}finally{$historyView.Window.Dispose()}
$checkRows = @($rows | Select-Object -First 4)
$labels = @('related','unrelated','supportive','unknown')
$advice = @(0..3 | ForEach-Object { [pscustomobject]@{Id=$checkRows[$_].Id;Category=$labels[$_];Reason='Layout fixture'} })
$decisions = @{'1'='No'}
$confirmation = New-AiReviewConfirmation $checkRows $advice 'Example AI note.' $decisions
try {
    $confirmation.Window.Show(); [Windows.Forms.Application]::DoEvents()
    Assert (!$confirmation.Next.Enabled -and $confirmation.Scroll.Visible) 'Unresolved activities require a decision.'
    Assert ($confirmation.Decisions['1'] -eq 'No' -and $confirmation.Decisions['2'] -eq 'No' -and $confirmation.Decisions['3'] -eq 'Choose' -and $confirmation.Decisions['4'] -eq 'Choose') 'Autofill only clear suggestions without overwriting an existing answer.'
    Assert ($confirmation.Stack.Controls[0] -eq $confirmation.Cards['3'].Panel -and $confirmation.Stack.Controls[1] -eq $confirmation.Cards['4'].Panel) 'Put ambiguous items first.'
    foreach ($size in @($confirmation.Window.MinimumSize,$confirmation.Window.Size)) {
        $confirmation.Window.Size=$size
        $confirmation.Window.PerformLayout()
        [Windows.Forms.Application]::DoEvents()
        foreach ($card in $confirmation.Cards.Values) {
            Assert ($card.Yes.Right -le $card.No.Left -and $card.No.Right -le $card.Panel.ClientSize.Width) 'Decision actions fit their card.'
            Assert ($card.Note.Top -ge $card.Title.Bottom -and $card.Note.Bottom -le $card.Panel.ClientSize.Height) 'The AI reason fits below the activity title.'
        }
    }
    $confirmation.Cards['2'].Yes.PerformClick()
    $confirmation.Cards['3'].No.PerformClick()
    $confirmation.Cards['4'].Yes.PerformClick()
    Assert ($confirmation.Next.Enabled) 'An answer for each activity unlocks the summary.'
    $confirmation.Next.PerformClick()
    Assert ($confirmation.Summary.Visible -and !$confirmation.Scroll.Visible -and $confirmation.Duration.Text -eq '0 min 32 s') 'The summary counts confirmed Yes regardless of the AI suggestion.'
    $confirmation.Back.PerformClick()
    Assert (!$confirmation.Summary.Visible -and $confirmation.Scroll.Visible -and $decisions['2'] -eq 'Yes') 'The user can revise an AI No to Yes.'
} finally { $confirmation.Window.Dispose() }
$confirmation = New-AiReviewConfirmation @($checkRows[0..1]) @($advice[0..1]) '' @{}
try {
    Assert ($confirmation.Next.Enabled -and $confirmation.Decisions['1'] -eq 'Yes' -and $confirmation.Decisions['2'] -eq 'No') 'Clear suggestions alone are ready for summary.'
} finally { $confirmation.Window.Dispose() }
$form.Dispose()
