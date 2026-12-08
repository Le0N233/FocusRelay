# Presentation layer only. Original planner, accounting and monitoring remain in FocusRelay.ps1.

function Desk-Color($hex) { [Drawing.ColorTranslator]::FromHtml($hex) }
function Desk-Place($c,$x,$y,$w,$h) { $c.SetBounds($x,$y,$w,$h) }
function Desk-Label($text,$x,$y,$w,$h,$size=10,$bold=$false) {
 $l=New-Object Windows.Forms.Label
 $l.Text=$text; $l.BackColor=[Drawing.Color]::Transparent; $l.ForeColor=Desk-Color '#345442'
 $l.Font=New-Object Drawing.Font('Segoe UI',$size,$(if($bold){[Drawing.FontStyle]::Bold}else{[Drawing.FontStyle]::Regular}))
 Desk-Place $l $x $y $w $h; $form.Controls.Add($l); $l.BringToFront(); return $l
}
$form.SuspendLayout()
$form.AutoScaleMode='None'; $form.Text='FocusRelay | The Quiet Desk'
$form.ClientSize=New-Object Drawing.Size(1080,790)
$form.BackColor=Desk-Color '#F5F5EC'
$form.Font=New-Object Drawing.Font('Segoe UI',9)
$form.AutoScroll=$true
# Move low-frequency tools into a separate settings window.
$script:deskSettings=[RelayWindow]::new()
$script:deskSettings.AddCaptionStrip()
$settingsSurface=$script:deskSettings.ContentPanel
$script:deskSettings.Text='FocusRelay · Settings'
$script:deskSettings.ClientSize=New-Object Drawing.Size(650,550)
$script:deskSettings.BackColor=$form.BackColor
$script:deskSettings.Font=$form.Font; $script:deskSettings.StartPosition='CenterParent'
$script:deskSettings.ShowInTaskbar=$false
$script:deskSettings.Add_FormClosing({param($sender,$e) if($e.CloseReason -eq 'UserClosing'){$e.Cancel=$true;$sender.Hide()}})
$all=@($form.Controls)
$settingsButtons=@('Test desktop alert','Edit rules','Chrome extension','Activity dashboard','Diagnostic log','Save phone settings','Test phone','Get ntfy app')
foreach($c in $all) {
 if($c -is [Windows.Forms.Button] -and $settingsButtons -contains $c.Text) { $settingsSurface.Controls.Add($c) }
 elseif($c -eq $phoneCheck -or $c -eq $phoneTopic -or $c -eq $phoneStatus) {$settingsSurface.Controls.Add($c)}
 elseif($c -is [Windows.Forms.Label] -and $c -notin @($preview,$status,$health,$notice,$statsLabel,$dailyLabel)) {$c.Visible=$false}
}
foreach($c in @($form.Controls)+@($settingsSurface.Controls)) {
 $c.ForeColor=Desk-Color '#345442'
 if($c -is [Windows.Forms.Button]) {
  $c.Tone='Soft'
 }
}
function Add-DeskField($textbox,$x,$y,$width,$height,$size,$surface) {
 $owner=$textbox.Parent
 $frame=[RelayField]::new($textbox)
 $frame.Font=[Drawing.Font]::new('Segoe UI',[single]$size)
 $frame.BackColor=$surface
 Desk-Place $frame $x $y $width $height
 $owner.Controls.Add($frame)
 $frame.BringToFront()
}
function Add-SettingsHeading($text,$x,$y,$width) {
 $heading=[Windows.Forms.Label]::new()
 $heading.Text=$text
 $heading.ForeColor=Desk-Color '#214333'
 $heading.Font=[Drawing.Font]::new($form.Font.FontFamily,12,[Drawing.FontStyle]::Bold)
 Desk-Place $heading $x $y $width 25
 $settingsSurface.Controls.Add($heading)
}
Add-SettingsHeading 'Session review' 24 18 300
Add-SettingsHeading 'Focus rules' 24 121 285
Add-SettingsHeading 'Activity tracking' 334 121 285
Add-SettingsHeading 'Reminders' 24 276 300
$settingsPositions = @{
 'Edit rules'=@(24,155,285)
 'Activity dashboard'=@(334,155,285)
 'Chrome extension'=@(334,199,136)
 'Diagnostic log'=@(481,199,138)
 'Test desktop alert'=@(24,311,182)
 'Get ntfy app'=@(218,500,182)
 'Test phone'=@(412,500,207)
 'Save phone settings'=@(24,500,182)
}
foreach($button in @($settingsSurface.Controls | Where-Object {$_ -is [Windows.Forms.Button]})) {
 $position=$settingsPositions[$button.Text]
 Desk-Place $button $position[0] $position[1] $position[2] 36
 $button.Tone='Neutral'
}
Desk-Place $phoneCheck 24 358 290 28
$phoneTopicLabel=[Windows.Forms.Label]::new()
$phoneTopicLabel.Text='Phone push topic (ntfy.sh)'
$phoneTopicLabel.ForeColor=Desk-Color '#345442'
Desk-Place $phoneTopicLabel 24 395 385 19
$settingsSurface.Controls.Add($phoneTopicLabel)
$phoneTopic.AccessibleName=$phoneTopicLabel.Text
Add-DeskField $phoneTopic 24 418 507 31 9 $script:deskSettings.BackColor
Desk-Place $phoneStatus 24 455 595 40
$copyTopic=[RelayButton]::new()
$copyTopic.Text='Copy'; $copyTopic.AccessibleName='Copy phone push topic'; $copyTopic.Tone='Neutral'
Desk-Place $copyTopic 541 418 78 31
$settingsSurface.Controls.Add($copyTopic)
$copyTopic.Add_Click({
 $topic=$phoneTopic.Text.Trim()
 if (!(Test-PhoneTopic $topic)) {$phoneStatus.Text='Enter a valid phone push topic before copying.'; return}
 try {[Windows.Forms.Clipboard]::SetText($topic); $phoneStatus.Text='Phone push topic copied.'}
 catch {$phoneStatus.Text='Could not copy the topic. Try again.'}
})
$aiSettings=New-Object RelayButton
$aiSettings.Tone='Soft'
$aiSettings.Text=if($script:aiReviewEnabled){'AI settings (On)'}else{'AI settings (Off)'}
Desk-Place $aiSettings 428 53 191 38
$settingsSurface.Controls.Add($aiSettings)
$aiSettings.Add_Click({
 Show-AiReviewSettings $script:deskSettings
 $aiSettings.Text=if($script:aiReviewEnabled){'AI settings (On)'}else{'AI settings (Off)'}
})
$lastReview=New-Object RelayButton
$lastReview.Tone='Quiet'
$lastReview.Text='Review last session'
Desk-Place $lastReview 226 53 190 38
$settingsSurface.Controls.Add($lastReview)
$lastReview.Add_Click({
 if ($script:running) {
  $null=[Windows.Forms.MessageBox]::Show($script:deskSettings,'Stop the current session before reviewing.','Session review')
  return
 }
 Open-LastAiReview $script:deskSettings
})
$historyReview=New-Object RelayButton
$historyReview.Tone='Primary'
$historyReview.Text='Session history'
Desk-Place $historyReview 24 53 190 38
$settingsSurface.Controls.Add($historyReview)
$openHistory = {
 param($sender,$eventArgs)
 $owner=$sender.FindForm()
 if ($script:running) {
  $null=[Windows.Forms.MessageBox]::Show($owner,'Stop the current session before reviewing history.','Session history')
  return
 }
 Show-AiReviewHistory $owner
}
$historyReview.Add_Click($openHistory)

$card=New-Object Windows.Forms.Panel; $card.BackColor=Desk-Color '#FFFFFF';Desk-Place $card 24 105 284 492;$form.Controls.Add($card);$card.SendToBack()
$scene=New-Object DeskScene;Desk-Place $scene 346 115 696 387;$form.Controls.Add($scene);$scene.SendToBack()
$base=New-Object Windows.Forms.Panel;$base.BackColor=Desk-Color '#E6EEDC';Desk-Place $base 332 105 724 492;$form.Controls.Add($base);$base.SendToBack()
$footer=New-Object Windows.Forms.Panel;$footer.BackColor=Desk-Color '#EAEDE1';Desk-Place $footer 24 618 1032 148;$form.Controls.Add($footer);$footer.SendToBack()
$titleLabel=Desk-Label 'FocusRelay' 28 22 260 36 22 $true
$tagline=Desk-Label 'Your time, made visible. One quiet page at a time.' 30 65 580 25 10
$form.AddDragSurface($titleLabel); $form.AddDragSurface($tagline)
$form.HeaderDragHeight=96
$deskMinimize=[RelayChromeButton]::new('Minimize')
$deskClose=[RelayChromeButton]::new('Close')
Desk-Place $deskMinimize 980 10 36 28
Desk-Place $deskClose 1020 10 36 28
$form.Controls.Add($deskMinimize); $form.Controls.Add($deskClose)
$setting=New-Object RelayButton;$setting.Text='Settings  ···';$setting.Tone='Soft';Desk-Place $setting 900 49 156 38;$form.Controls.Add($setting)
$openDeskSettings={param($sender,$eventArgs) $null=$script:deskSettings.ShowDialog($sender.FindForm())}
$setting.Add_Click($openDeskSettings)
$health.Add_Click({param($sender,$eventArgs) if ($sender.OpensSettings) {& $openDeskSettings $sender $eventArgs}})
$homeHistory=[RelayButton]::new()
$homeHistory.Text='Session history'
$homeHistory.Tone='Neutral'
Desk-Place $homeHistory 730 49 156 38
$form.Controls.Add($homeHistory)
$homeHistory.Add_Click($openHistory)
$null=Desk-Label 'One step at a time.' 44 126 245 30 15 $true
$null=Desk-Label 'Start small. Stay with this moment.' 44 164 245 25 9
$null=Desk-Label 'Focus goal · excluding breaks' 44 205 244 23 9
$null=Desk-Label 'Hours' 44 228 116 17 8
$null=Desk-Label 'Minutes' 172 228 116 17 8
Add-DeskField $totalHours 44 247 116 34 12 ([Drawing.Color]::White)
Add-DeskField $totalMinutes 172 247 116 34 12 ([Drawing.Color]::White)
$fields=@(@($session,'Focus session · minutes (auto)',292),@($recess,'Each break · minutes',357),@($breaks,'Number of breaks (auto)',422))
foreach($f in $fields){$null=Desk-Label $f[1] 44 $f[2] 240 24 9;Add-DeskField $f[0] 44 ($f[2]+24) 244 34 12 ([Drawing.Color]::White)}
$null=Desk-Label 'Session length and breaks update together.' 44 485 244 18 8
Desk-Place $preview 44 508 240 70;$preview.Font=New-Object Drawing.Font('Segoe UI',9)
Desk-Place $start 394 533 188 42;$start.Text='Start focus  →';$start.Tone='Primary'
Desk-Place $pause 594 533 100 42
foreach($c in @($form.Controls)) {if($c -is [Windows.Forms.Button] -and $c.Text -eq 'Stop'){Desk-Place $c 706 533 100 42}}
Desk-Place $beginBreak 818 533 188 42;$beginBreak.Text='Start break';$beginBreak.Tone='Soft'
foreach ($button in @($form.Controls | Where-Object {$_ -is [RelayButton] -and $_.Top -eq 533})) {
 $button.SurfaceColor=$base.BackColor
}
Desk-Place $status 354 503 682 26;$status.BackColor=Desk-Color '#E6EEDC';$status.Font=New-Object Drawing.Font('Segoe UI',9)
$status.TextAlign='MiddleCenter'
$status.Text='Ready. A small beginning is enough.'
Desk-Place $dailyLabel 44 635 500 28;$dailyLabel.Font=New-Object Drawing.Font('Segoe UI',12,[Drawing.FontStyle]::Bold);$dailyLabel.BackColor=$footer.BackColor
Desk-Place $statsLabel 44 678 670 43;$statsLabel.BackColor=$footer.BackColor;$statsLabel.Font=New-Object Drawing.Font('Segoe UI',9)
Desk-Place $focusBar 44 735 660 8;$focusBar.BackColor=$footer.BackColor
Desk-Place $health 740 637 290 36;$health.BackColor=$footer.BackColor;$health.Font=New-Object Drawing.Font('Segoe UI',9)
Desk-Place $notice 740 698 290 58;$notice.BackColor=$footer.BackColor;$notice.Font=New-Object Drawing.Font('Segoe UI',9)
$hint=Desk-Label 'Rest, stretch, drink some water. Return with one small step.' 336 602 720 16 8
$hint.Visible=$false
function Update-DeskView {
 $scene.PhaseText='MAKE ROOM FOR FOCUS';$scene.Progress=0
 $scene.Resting=$false;$scene.Paused=[bool]$script:paused
 $totals=Get-CombinedTotals
 $seconds=if($script:plan){$script:plan.Sessions[0]}else{1500}
 if($script:running) {
  if($script:waitingBreak){$scene.PhaseText='A MOMENT TO RESET';$scene.Progress=1;$seconds=0}
  else {
   $p=Get-PlanPhase $script:plan (Get-SessionElapsed)
   $seconds=$p.Remaining
   if($p.Kind -eq 'break'){
    $scene.Resting=$true;$scene.PhaseText='REST IS PART OF THE WORK';$length=$script:plan.BreakSeconds
   }else{
    $scene.PhaseText=('FOCUS  {0} / {1}' -f ($p.Index+1),$script:plan.Sessions.Count)
    $length=$script:plan.Sessions[$p.Index]
    $key=$script:sessionId+':'+$p.Index
    if($script:deskPhaseKey -ne $key){
     $script:deskFocusBaseline=if($p.Index -eq 0){0}else{[double]$script:deskLastTotal}
     $script:deskPhaseKey=$key
    }
    $script:deskIntervalSeconds=$length
   }
   if($length -gt 0){$scene.Progress=1-$seconds/$length}
  }
  if($script:paused){$scene.PhaseText='PAUSED · PICK UP WHERE YOU LEFT OFF'}
 }
 if($script:deskIntervalSeconds -gt 0){$scene.NoteProgress=[math]::Max(0.0,[math]::Min(1.0,($totals.focusSeconds-$script:deskFocusBaseline)/$script:deskIntervalSeconds))}
 $script:deskLastTotal=$totals.focusSeconds
 $seconds=[math]::Max(0,[math]::Ceiling($seconds))
 $scene.TimeText=('{0:00}:{1:00}' -f [int][math]::Floor($seconds/60),[int]($seconds%60))
 $scene.Invalidate()
}
$timer.Add_Tick({Update-DeskView})
$session.Add_TextChanged({Update-DeskView})
$totalHours.Add_TextChanged({Update-DeskView})
$totalMinutes.Add_TextChanged({Update-DeskView})
Update-DeskView
Update-StatsView
# All geometry is retained in 96-DPI logical units. Reflow at native display DPI.
foreach($panel in @($card,$base,$footer)) {$form.Controls.Remove($panel);$panel.Dispose()}
foreach($c in @($form.Controls)) {
 if($c -is [Windows.Forms.Label] -and $c.Left -ge 40 -and $c.Left -lt 308 -and $c.Top -ge 105 -and $c.Top -lt 597){$c.BackColor=[Drawing.Color]::White}
}
$script:deskBounds=@{}
foreach($surface in @($form,$settingsSurface)){
 foreach($c in @($surface.Controls)){
  $script:deskBounds[$c]=@{Bounds=$c.Bounds; Font=$c.Font}
 }
}
function Set-DeskDpi($window,$width,$height){
 $dpi=[GuardDpi]::GetDpiForWindow($window.Handle)
 if($dpi -le 0){$dpi=96}
 $factor=$dpi/96.0
 if(($SmokeTest -or $DeskPreview) -and $env:FOCUSRELAY_TEST_SCALE){$factor=[double]$env:FOCUSRELAY_TEST_SCALE}
 $surface=if($window -eq $form){$form}else{$window.ContentPanel}
 $window.SuspendLayout();$surface.SuspendLayout();$surface.AutoScrollPosition=New-Object Drawing.Point(0,0)
 foreach($c in @($surface.Controls)){
  $b=$script:deskBounds[$c]
  if(!$b){continue}
  $r=$b.Bounds
  if($c -is [RelayField] -or $c -is [RelayFocusBar]){$c.LayoutScale=[single]$factor}
  $c.SetBounds([int]($r.X*$factor),[int]($r.Y*$factor),[int]($r.Width*$factor),[int]($r.Height*$factor))
  $font=$b.Font
  $c.Font=New-Object Drawing.Font($font.FontFamily,([single]($font.Size*$factor/($dpi/96.0))),$font.Style)
 }
 if($window -eq $form){$form.LayoutScale=[single]$factor;$form.HeaderDragHeight=[int](96*$factor)}
 else {$window.SetCaptionScale([single]$factor)}
 $area=[Windows.Forms.Screen]::FromHandle($window.Handle).WorkingArea
 $surface.AutoScroll=$true
 $surface.AutoScrollMinSize=New-Object Drawing.Size([int]($width*$factor),[int]($height*$factor))
 $window.ClientSize=New-Object Drawing.Size([int][math]::Min($width*$factor+$window.Padding.Horizontal,$area.Width-48),[int][math]::Min($height*$factor+$window.CaptionHeight+$window.Padding.Vertical,$area.Height-80))
 if($window -eq $form){
  $deskClose.Left=[int]([Math]::Min(1080*$factor,$window.ClientSize.Width)-60*$factor)
  $deskMinimize.Left=$deskClose.Left-[int](40*$factor)
 }
 $window.Left=[int][math]::Max($area.Left,[math]::Min($window.Left,$area.Right-$window.Width))
 $window.Top=[int][math]::Max($area.Top,[math]::Min($window.Top,$area.Bottom-$window.Height))
 $surface.ResumeLayout($true);$window.ResumeLayout($true);$window.Invalidate($true)
}
$form.Add_Shown({Set-DeskDpi $form 1080 790})
$form.Add_DpiChanged({Set-DeskDpi $form 1080 790})
$script:deskSettings.AutoScaleMode='None'
$script:deskSettings.Add_Shown({Set-DeskDpi $script:deskSettings 650 550})
$script:deskSettings.Add_DpiChanged({Set-DeskDpi $script:deskSettings 650 550})
$form.Add_FormClosed({$script:deskSettings.Dispose()})
$form.ResumeLayout($false)
