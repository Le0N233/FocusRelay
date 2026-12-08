function Convert-RuleEntry([string]$Kind,[string]$Text) {
 $value=$Text.Trim()
 if (!$value) {throw 'Enter a value first.'}
 switch ($Kind) {
  'blockedDomains' {
   $uri=$null
   if ($value -notmatch '^https?://') {$value='https://'+$value}
   if (![Uri]::TryCreate($value,[UriKind]::Absolute,[ref]$uri) -or !$uri.Host.Contains('.') -or $uri.HostNameType -ne 'Dns') {throw 'Enter a website domain, e.g. bilibili.com.'}
   return $uri.Host.ToLowerInvariant()
  }
  'blockedApps' {
   $value=[IO.Path]::GetFileName($value).ToLowerInvariant()
   if ($value -notmatch '^[^\\/:*?"<>|]+\.exe$') {throw 'Enter an app filename such as discord.exe, or select an .exe file.'}
   return $value
  }
  'allowedYouTubeVideoIds' {
   if ($value -cmatch '^[a-zA-Z0-9_-]{11}$') {return $value}
   $uri=$null; $id=''
   if ([Uri]::TryCreate($value,[UriKind]::Absolute,[ref]$uri) -and $uri.Scheme -in @('http','https')) {
    if ($uri.Host -eq 'youtu.be') {$id=$uri.AbsolutePath.Trim('/')}
    elseif ($uri.Host -in @('youtube.com','www.youtube.com','m.youtube.com') -and $uri.AbsolutePath -eq '/watch') {
     foreach ($part in $uri.Query.TrimStart('?').Split('&')) {$pair=$part.Split('=',2); if ($pair.Length -eq 2 -and $pair[0] -ceq 'v') {$id=[Uri]::UnescapeDataString($pair[1]); break}}
    }
   }
   if ($id -cnotmatch '^[a-zA-Z0-9_-]{11}$') {throw 'Paste a YouTube watch link, youtu.be link, or 11-character video ID.'}
   return $id
  }
  'allowedUrlPrefixes' {
   $uri=$null
   if (![Uri]::TryCreate($value,[UriKind]::Absolute,[ref]$uri) -or $uri.Scheme -notin @('http','https')) {throw 'Enter a full URL starting with https:// or http://.'}
   return $uri.AbsoluteUri
  }
  'allowedTitlePatterns' {
   try {$null=[regex]::new($value)} catch {throw 'Invalid regular expression. Check the title pattern.'}
   return $value
  }
 }
 throw 'Unknown rule type.'
}

function Write-ReminderRulesConfig([string]$Path,$Config) {
 $temp=$Path+'.'+[Guid]::NewGuid().ToString('N')+'.rules-tmp'
 try {
  [IO.File]::WriteAllText($temp,($Config | ConvertTo-Json -Depth 8),[Text.UTF8Encoding]::new($false))
  [IO.File]::Replace($temp,$Path,$Path+'.before-rules.bak')
 } finally {if ([IO.File]::Exists($temp)) {[IO.File]::Delete($temp)}}
}

function Get-ReviewDistractionRule($Row) {
 $kind = switch ($Row.Source) { 'web' {'blockedDomains'} 'app' {'blockedApps'} default {return} }
 $target = if ($kind -eq 'blockedDomains') {$Row.Domain} else {$Row.App}
 if (!$target) {return}
 try {$value=Convert-RuleEntry $kind $target} catch {return}
 [pscustomobject]@{Kind=$kind;Value=$value}
}

function Add-ReviewDistractionRule([string]$Path,$Rule) {
 if ($Rule.Kind -notin @('blockedDomains','blockedApps')) {throw 'Unknown distraction rule type.'}
 $value=Convert-RuleEntry $Rule.Kind $Rule.Value
 $saved=Get-Content -Raw -LiteralPath $Path | ConvertFrom-Json -ErrorAction Stop
 $entries=@($saved.($Rule.Kind) | Where-Object {$_})
 if ($entries -notcontains $value) {
  $saved | Add-Member -NotePropertyName $Rule.Kind -NotePropertyValue @($entries + $value) -Force
  Write-ReminderRulesConfig $Path $saved
 }
 return $saved
}

function New-RulesEditor($Config,[string]$ConfigPath) {
 $dialog=New-Object RelayWindow
 $dialog.SuspendLayout()
 $dialog.AutoScaleDimensions=New-Object Drawing.SizeF(96,96)
 $dialog.AutoScaleMode='Dpi'
 $dialog.Text='FocusRelay - Rules & reminders'
 $dialog.ClientSize=New-Object Drawing.Size(820,625)
 $dialog.BackColor=[Drawing.ColorTranslator]::FromHtml('#F5F5EC')
 $dialog.Font=New-Object Drawing.Font('Segoe UI',9.5)
 $dialog.StartPosition='CenterParent'
 $dialog.ShowInTaskbar=$false
 $dialog.AddCaptionStrip()
 $dialog.ContentPanel.AutoScroll=$false

 $root=New-Object Windows.Forms.TableLayoutPanel
 $root.Dock='Fill'; $root.ColumnCount=1; $root.RowCount=4
 $root.Padding=New-Object Windows.Forms.Padding(22,6,22,18)
 $null=$root.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent',100)))
 $null=$root.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
 $null=$root.RowStyles.Add((New-Object Windows.Forms.RowStyle('Percent',100)))
 $null=$root.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
 $null=$root.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
 $dialog.ContentPanel.Controls.Add($root)

 $heading=New-Object Windows.Forms.Label
 $heading.Text='Focus rules & reminders'
 $heading.UseMnemonic=$false
 $heading.Font=New-Object Drawing.Font('Segoe UI',17,[Drawing.FontStyle]::Bold)
 $heading.ForeColor=[Drawing.ColorTranslator]::FromHtml('#214333')
 $heading.AutoSize=$true; $heading.Dock='Fill'
 $heading.Margin=New-Object Windows.Forms.Padding(0,0,0,10)
 $root.Controls.Add($heading,0,0)

 $numbers=@{}; $lists=@{}
 $tabNames=New-Object System.Collections.Generic.List[string]
 $tabPages=New-Object System.Collections.Generic.List[Windows.Forms.Control]

 $timing=New-Object RelayReviewCard
 $timing.BackColor=[Drawing.Color]::White
 $timing.Padding=New-Object Windows.Forms.Padding(24,20,24,18)
 $timing.ColumnCount=3; $timing.RowCount=5
 $null=$timing.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent',100)))
 $null=$timing.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('AutoSize')))
 $null=$timing.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('AutoSize')))
 $rows=@(@('idleSeconds','Keyboard / mouse idle threshold','seconds',120),@('distractionSeconds','Time on a distracting app / website','seconds',30),@('cooldownSeconds','Repeat distraction reminder cooldown','seconds',180))
 $rIdx=0
 foreach ($row in $rows) {
  $null=$timing.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
  $label=New-Object Windows.Forms.Label; $label.Text=$row[1]; $label.ForeColor=[Drawing.ColorTranslator]::FromHtml('#214333'); $label.AutoSize=$true; $label.Anchor='Left'; $label.Margin=New-Object Windows.Forms.Padding(0,10,12,12); $timing.Controls.Add($label,0,$rIdx)
  $numBox=New-Object Windows.Forms.NumericUpDown; $numBox.Minimum=1; $numBox.Maximum=86400; $numBox.BorderStyle='FixedSingle'; $numBox.BackColor=[Drawing.ColorTranslator]::FromHtml('#FAFBF5'); $numBox.ForeColor=[Drawing.ColorTranslator]::FromHtml('#214333')
  $numBox.Value=if ($Config.($row[0])) {$Config.($row[0])} else {$row[3]}
  $numBox.Dock='Fill'
  $numWrap=New-Object Windows.Forms.Panel; $numWrap.Size=New-Object Drawing.Size(110,28); $numWrap.Anchor='Left'; $numWrap.Margin=New-Object Windows.Forms.Padding(0,6,10,8)
  $numWrap.Controls.Add($numBox)
  $timing.Controls.Add($numWrap,1,$rIdx); $numbers[$row[0]]=$numBox
  $unit=New-Object Windows.Forms.Label; $unit.Text=$row[2]; $unit.ForeColor=[Drawing.ColorTranslator]::FromHtml('#4E695A'); $unit.AutoSize=$true; $unit.Anchor='Left'; $unit.Margin=New-Object Windows.Forms.Padding(0,10,0,12); $timing.Controls.Add($unit,2,$rIdx)
  $rIdx++
 }
 $null=$timing.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
 $null=$timing.RowStyles.Add((New-Object Windows.Forms.RowStyle('Percent',100)))
 $help=New-Object Windows.Forms.Label
 $help.ForeColor=[Drawing.ColorTranslator]::FromHtml('#4E695A')
 $help.AutoSize=$true; $help.Dock='Fill'; $help.Margin=New-Object Windows.Forms.Padding(0,16,0,0)
 $help.Text="120 seconds = 2 minutes. Only the foreground app / tab is checked.`r`n`r`nThese rules send reminders, not block apps or websites.`r`nPhone idle follow-ups: every 60 seconds until activity returns.`r`nBreaks and paused sessions do not send reminders.`r`nStudy plan and phone connection are on the main window."
 $timing.Controls.Add($help,0,3); $timing.SetColumnSpan($help,3)
 $tabNames.Add('Reminder timing'); $tabPages.Add($timing)

 $definitions=@(
  @('blockedDomains','Distracting websites','Enter a domain or paste a URL. All its subdomains are included.','e.g. bilibili.com'),
  @('blockedApps','Distracting apps','Only foreground apps count; background music does not.','e.g. douyin.exe'),
  @('allowedYouTubeVideoIds','Allowed courses','Paste a YouTube video link. Only this video is allowed, not the playlist.','Paste your course video link here'),
  @('allowedUrlPrefixes','Allowed URLs','Advanced: all URLs beginning with this prefix are allowed. Avoid overly broad prefixes.','e.g. https://example.com/course/'),
  @('allowedTitlePatterns','Title patterns','Advanced: matching window titles are allowed. Patterns use regular expressions.','e.g. ^My course')
 )
 foreach ($definition in $definitions) {
  $key=$definition[0]
  $page=New-Object RelayReviewCard
  $page.BackColor=[Drawing.Color]::White
  $page.Padding=New-Object Windows.Forms.Padding(20,16,20,16)
  $page.ColumnCount=2; $page.RowCount=5
  $null=$page.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent',100)))
  $null=$page.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('AutoSize')))
  $null=$page.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
  $null=$page.RowStyles.Add((New-Object Windows.Forms.RowStyle('Percent',100)))
  $null=$page.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
  $null=$page.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
  $null=$page.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))

  $hint=New-Object Windows.Forms.Label; $hint.Text=$definition[2]; $hint.ForeColor=[Drawing.ColorTranslator]::FromHtml('#4E695A'); $hint.AutoSize=$true; $hint.Dock='Fill'; $hint.Margin=New-Object Windows.Forms.Padding(0,0,0,8)
  $page.Controls.Add($hint,0,0); $page.SetColumnSpan($hint,2)

  $listFrame=New-Object Windows.Forms.Panel; $listFrame.Dock='Fill'; $listFrame.Padding=New-Object Windows.Forms.Padding(10,8,10,8); $listFrame.Margin=New-Object Windows.Forms.Padding(0,0,0,10); $listFrame.BackColor=[Drawing.ColorTranslator]::FromHtml('#F6F8F2')
  $list=New-Object Windows.Forms.ListBox; $list.Dock='Fill'; $list.BorderStyle='None'; $list.BackColor=[Drawing.ColorTranslator]::FromHtml('#F6F8F2'); $list.ForeColor=[Drawing.ColorTranslator]::FromHtml('#214333'); $list.HorizontalScrollbar=$true
  foreach ($item in @($Config.$key)) {if ($item) {$null=$list.Items.Add([string]$item)}}
  $listFrame.Controls.Add($list); $page.Controls.Add($listFrame,0,1); $page.SetColumnSpan($listFrame,2); $lists[$key]=$list

  $entry=New-Object Windows.Forms.TextBox
  $entryField=New-Object RelayField -ArgumentList @($entry)
  $entryField.Dock='Fill'; $entryField.Height=34; $entryField.Margin=New-Object Windows.Forms.Padding(0,0,10,6); $entryField.BackColor=[Drawing.Color]::White
  $syncEntryScale={ param($s,$e) $s.LayoutScale=[single]($s.DeviceDpi/96.0); $s.PerformLayout(); $s.Invalidate() }
  $entryField.Add_HandleCreated($syncEntryScale); $entryField.Add_SizeChanged($syncEntryScale)
  $page.Controls.Add($entryField,0,2)

  $add=New-Object RelayButton; $add.Text='Add'; $add.Tone='Soft'; $add.AutoSize=$true; $add.Padding=New-Object Windows.Forms.Padding(22,6,22,6); $add.Margin=New-Object Windows.Forms.Padding(0,0,0,6)
  $page.Controls.Add($add,1,2)

  $feedback=New-Object Windows.Forms.Label; $feedback.Text=$definition[3]; $feedback.ForeColor=[Drawing.ColorTranslator]::FromHtml('#5A7364'); $feedback.AutoSize=$true; $feedback.Dock='Fill'; $feedback.Margin=New-Object Windows.Forms.Padding(2,0,0,8)
  $page.Controls.Add($feedback,0,3); $page.SetColumnSpan($feedback,2)

  $add.Tag=@{Key=$key;Entry=$entry;List=$list;Feedback=$feedback}
  $add.Add_Click({
   $ctx=$this.Tag
   try {
    $value=Convert-RuleEntry $ctx.Key $ctx.Entry.Text
    $duplicate=$false
    foreach ($existing in $ctx.List.Items) {if (($ctx.Key -eq 'allowedYouTubeVideoIds' -and $existing -ceq $value) -or ($ctx.Key -ne 'allowedYouTubeVideoIds' -and $existing -eq $value)) {$duplicate=$true}}
    if ($duplicate) {throw 'This rule is already in the list.'}
    $null=$ctx.List.Items.Add($value); $ctx.Entry.Clear(); $ctx.Feedback.ForeColor=[Drawing.Color]::DarkGreen; $ctx.Feedback.Text='Added. Click Save rules to apply.'
   } catch {$ctx.Feedback.ForeColor=[Drawing.Color]::DarkRed; $ctx.Feedback.Text=$_.Exception.Message}
  })

  $rowTools=New-Object Windows.Forms.FlowLayoutPanel; $rowTools.Dock='Fill'; $rowTools.AutoSize=$true; $rowTools.Margin=New-Object Windows.Forms.Padding(0)
  $remove=New-Object RelayButton; $remove.Text='Remove selected'; $remove.Tone='Quiet'; $remove.AutoSize=$true; $remove.Padding=New-Object Windows.Forms.Padding(14,6,14,6); $remove.Margin=New-Object Windows.Forms.Padding(0,0,10,0); $remove.Tag=$list; $rowTools.Controls.Add($remove)
  $remove.Add_Click({if ($this.Tag.SelectedIndex -ge 0) {$this.Tag.Items.RemoveAt($this.Tag.SelectedIndex)}})
  if ($key -eq 'blockedApps') {
   $browse=New-Object RelayButton; $browse.Text='Choose app .exe...'; $browse.Tone='Quiet'; $browse.AutoSize=$true; $browse.Padding=New-Object Windows.Forms.Padding(14,6,14,6); $browse.Margin=New-Object Windows.Forms.Padding(0); $browse.Tag=$entry; $rowTools.Controls.Add($browse)
   $browse.Add_Click({$picker=New-Object Windows.Forms.OpenFileDialog; $picker.Filter='Applications (*.exe)|*.exe'; try {if ($picker.ShowDialog() -eq 'OK') {$this.Tag.Text=[IO.Path]::GetFileName($picker.FileName)}} finally {$picker.Dispose()}})
  }
  $page.Controls.Add($rowTools,0,4); $page.SetColumnSpan($rowTools,2)
  $tabNames.Add($definition[1]); $tabPages.Add($page)
 }
 $tabs=New-Object RelaySegmentedPages -ArgumentList @([string[]]$tabNames.ToArray(), [Windows.Forms.Control[]]$tabPages.ToArray(), $true)
 $tabs.Dock='Fill'
 $root.Controls.Add($tabs,0,1)

 $status=New-Object Windows.Forms.Label; $status.Text='Course / URL / title allow-rules take priority. Save applies to the next checks.'
 $status.ForeColor=[Drawing.ColorTranslator]::FromHtml('#4E695A')
 $status.AutoSize=$true; $status.Dock='Fill'; $status.Margin=New-Object Windows.Forms.Padding(2,10,2,8)
 $root.Controls.Add($status,0,2)

 $actions=New-Object Windows.Forms.FlowLayoutPanel
 $actions.Dock='Fill'; $actions.AutoSize=$true; $actions.FlowDirection='RightToLeft'; $actions.Margin=New-Object Windows.Forms.Padding(0)
 $cancel=New-Object RelayButton; $cancel.Text='Cancel'; $cancel.AutoSize=$true; $cancel.Padding=New-Object Windows.Forms.Padding(16,7,16,7); $cancel.DialogResult='Cancel'
 $save=New-Object RelayButton; $save.Text='Save rules'; $save.Tone='Primary'; $save.AutoSize=$true; $save.Padding=New-Object Windows.Forms.Padding(16,7,16,7); $save.Margin=New-Object Windows.Forms.Padding(0,0,10,0)
 $actions.Controls.Add($cancel); $actions.Controls.Add($save)
 $root.Controls.Add($actions,0,3)
 $dialog.CancelButton=$cancel
 $save.Tag=@{Path=$ConfigPath;Numbers=$numbers;Lists=$lists;Dialog=$dialog;Status=$status}
 $save.Add_Click({
  $ctx=$this.Tag
  try {
   # Read the latest file, preserving phone, study plan, and future config fields.
   $saved=Get-Content -Raw -LiteralPath $ctx.Path | ConvertFrom-Json
   foreach ($key in $ctx.Numbers.Keys) {$saved | Add-Member -NotePropertyName $key -NotePropertyValue ([int]$ctx.Numbers[$key].Value) -Force}
   foreach ($key in $ctx.Lists.Keys) {$saved | Add-Member -NotePropertyName $key -NotePropertyValue @($ctx.Lists[$key].Items | ForEach-Object {[string]$_}) -Force}
   Write-ReminderRulesConfig $ctx.Path $saved
   $ctx.Dialog.Tag=$saved; $ctx.Dialog.DialogResult='OK'; $ctx.Dialog.Close()
  } catch {$ctx.Status.ForeColor=[Drawing.Color]::DarkRed; $ctx.Status.Text='Not saved: '+$_.Exception.Message}
 })
 $dialog.ResumeLayout($true)
 return @{Dialog=$dialog;Tabs=$tabs;Numbers=$numbers;Lists=$lists;Save=$save}
}

function Show-RulesEditor($Owner,$Config,$ConfigPath) {
 $ui=New-RulesEditor $Config $ConfigPath
 try {if ($ui.Dialog.ShowDialog($Owner) -eq 'OK') {return $ui.Dialog.Tag}} finally {$ui.Dialog.Dispose()}
 return $null
}
