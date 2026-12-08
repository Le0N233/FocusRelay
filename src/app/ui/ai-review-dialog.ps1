function New-ReviewWindow([string]$Title, [int]$Height) {
    $window = [RelayWindow]::new()
    $window.SuspendLayout()
    $window.Text = $Title
    # All dimensions below are authored at 96 DPI. Set the baseline explicitly
    # before controls are created so WinForms scales their bounds with the font.
    $window.AutoScaleDimensions = [Drawing.SizeF]::new(96,96)
    $window.AutoScaleMode = 'Dpi'
    $window.Font = $form.Font
    $window.Icon = $form.Icon
    $window.ClientSize = [Drawing.Size]::new(680,($Height+30))
    $window.StartPosition = 'CenterParent'
    $window.ShowInTaskbar = $false
    $window.AddCaptionStrip()
    $window.ContentPanel.AutoScroll = $true
    return $window
}

function New-DialogField([Windows.Forms.TextBox]$Box) {
    $field = [RelayField]::new($Box)
    $field.Dock = 'Fill'
    $field.Height = 34
    $field.Margin = [Windows.Forms.Padding]::new(0,2,0,10)
    $syncScale = { param($s,$e) $s.LayoutScale = [single]($s.DeviceDpi / 96.0); $s.PerformLayout(); $s.Invalidate() }
    $field.Add_HandleCreated($syncScale)
    $field.Add_SizeChanged($syncScale)
    return $field
}

function Show-AiReviewSettings($Owner) {
    $window = New-ReviewWindow 'FocusRelay - Optional AI review' 410
    $window.BackColor = [Drawing.ColorTranslator]::FromHtml('#F5F5EC')
    $layout = [Windows.Forms.TableLayoutPanel]::new()
    $layout.Dock = 'Top'
    $layout.AutoSize = $true
    $layout.AutoSizeMode = 'GrowAndShrink'
    $layout.ColumnCount = 1
    $layout.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new([Windows.Forms.SizeType]::Percent,100)) | Out-Null
    $layout.Padding = [Windows.Forms.Padding]::new(22,12,22,20)
    $window.ContentPanel.Controls.Add($layout)
    $heading = [Windows.Forms.Label]::new()
    $heading.Text = 'Optional AI review'
    $heading.Font = [Drawing.Font]::new($window.Font.FontFamily,16,[Drawing.FontStyle]::Bold)
    $heading.ForeColor = [Drawing.ColorTranslator]::FromHtml('#214333')
    $heading.AutoSize = $true; $heading.Dock = 'Fill'
    $heading.Margin = [Windows.Forms.Padding]::new(0,0,0,10)
    $layout.Controls.Add($heading)
    foreach ($text in @(
        'Configure an API provider for AI review. Choose a model when you preview a session. Local preview works without an API key.',
        'When enabled, the latest 5 sessions are saved on this device: app names, window/page titles, website domains and estimated seconds. Private browser activity is excluded. Full URLs and document contents are not saved.',
        'Sending a review shares checked activities, session context and rules with the selected provider. Durations stay local.',
        'API provider and key'
    )) {
        $label = [Windows.Forms.Label]::new()
        $label.Text = $text
        $label.AutoSize = $true
        $label.Dock = 'Fill'
        $label.ForeColor = [Drawing.ColorTranslator]::FromHtml('#345442')
        $label.Margin = [Windows.Forms.Padding]::new(0,0,0,10)
        $layout.Controls.Add($label)
    }
    $provider = [RelayPicker]::new()
    $provider.AccessibleName = 'API provider'
    $provider.AutoSize = $true
    $provider.Dock = 'Fill'
    $provider.Margin = [Windows.Forms.Padding]::new(0,0,0,8)
    $provider.Items.AddRange(@('OpenAI','Claude','Zhipu','DeepSeek'))
    $layout.Controls.Add($provider)
    $keyField = [Windows.Forms.TextBox]::new()
    $keyField.UseSystemPasswordChar = $true
    $keyField.MaxLength = 512
    $layout.Controls.Add((New-DialogField $keyField))
    $showKey = [Windows.Forms.CheckBox]::new()
    $showKey.Text = 'Show key'
    $showKey.AutoSize = $true
    $showKey.Margin = [Windows.Forms.Padding]::new(0,0,0,12)
    $layout.Controls.Add($showKey)
    $rememberKey = [Windows.Forms.CheckBox]::new()
    $rememberKey.Text = 'Remember API key and enable AI review on restart'
    $rememberKey.AutoSize = $true
    $rememberKey.Margin = [Windows.Forms.Padding]::new(0,0,0,12)
    $rememberKey.Enabled = [bool]$script:aiReviewKeyPath
    $layout.Controls.Add($rememberKey)
    $feedback = [Windows.Forms.Label]::new()
    $feedback.AutoSize = $true
    $feedback.Dock = 'Fill'
    $feedback.Margin = [Windows.Forms.Padding]::new(0,0,0,16)
    $feedback.ForeColor = [Drawing.ColorTranslator]::FromHtml('#345442')
    $layout.Controls.Add($feedback)
    $actions = [Windows.Forms.FlowLayoutPanel]::new()
    $actions.Dock = 'Fill'
    $actions.AutoSize = $true
    $actions.AutoSizeMode = 'GrowAndShrink'
    $actions.WrapContents = $true
    $actions.Margin = [Windows.Forms.Padding]::new(0)
    $layout.Controls.Add($actions)
    $buttons = foreach ($text in @('Enable review','Clear provider key','Get API key','Done','Custom API')) {
        $button = [RelayButton]::new()
        $button.Text = $text
        $button.AutoSize = $true
        $button.AutoSizeMode = 'GrowAndShrink'
        $button.Padding = [Windows.Forms.Padding]::new(12,7,12,7)
        $button.Margin = [Windows.Forms.Padding]::new(0,0,10,8)
        $actions.Controls.Add($button)
        $button
    }
    $enable,$off,$portal,$done,$custom = $buttons
    $enable.Tone = 'Primary'
    $off.Tone = 'Destructive'
    $window.AcceptButton = $enable
    $window.CancelButton = $done
    $showKey.Add_CheckedChanged({ $keyField.UseSystemPasswordChar = !$showKey.Checked })
    $keyField.Add_TextChanged({ $enable.Enabled = $true; $enable.Text = 'Enable review' })
    $rememberKey.Add_CheckedChanged({ $enable.Enabled = $true; $enable.Text = 'Enable review' })
    $getCredentialPath = {
        if (!$script:aiReviewKeyPath) { return }
        if ($provider.SelectedItem -eq 'Zhipu') { return $script:aiReviewKeyPath }
        Join-Path (Split-Path $script:aiReviewKeyPath -Parent) ('ai-review-key-'+$provider.SelectedItem.ToLowerInvariant()+'.dpapi')
    }
    $provider.Add_SelectedIndexChanged({
        $keyField.Clear()
        $showKey.Checked = $false
        $path = & $getCredentialPath
        $rememberKey.Checked = [bool]($path -and [IO.File]::Exists($path))
        $configured = if ($provider.SelectedItem -eq 'Zhipu') { $script:aiReviewKey } else { $script:aiProviderKeys[$provider.SelectedItem] }
        $feedback.Text = if ($provider.SelectedItem -eq 'Zhipu' -and $script:aiReviewKeyLoadFailed) {
            'Windows could not unlock the saved key. Enter it again to replace it, or clear Remember API key and apply.'
        } elseif ($configured -and $rememberKey.Checked) {
            'A key is saved for this Windows account. Leave the field empty to reuse it.'
        } elseif ($configured) {
            'This provider has a key in memory. Leave the field empty to keep it.'
        } else {
            'Enter an API key for this provider, or leave it empty to use local preview.'
        }
        $enable.Enabled = $true; $enable.Text = 'Enable review'
    })
    $provider.SelectedIndex = 0
    $off.Add_Click({
        $path = & $getCredentialPath
        try {
            if ($path) { Set-RememberedAiKey $path $null }
        } catch {
            $feedback.Text = 'Could not clear the saved key. Check that the app data folder is writable and try again.'
            return
        }
        $script:aiReviewKeyLoadFailed = $false
        if ($provider.SelectedItem -eq 'Zhipu') {
            if ($script:aiReviewKey) { $script:aiReviewKey.Dispose(); $script:aiReviewKey = $null }
        } elseif ($script:aiProviderKeys[$provider.SelectedItem]) {
            $script:aiProviderKeys[$provider.SelectedItem].Dispose()
            $script:aiProviderKeys.Remove($provider.SelectedItem)
        }
        $script:aiReviewEnabled = [bool]($script:aiReviewKey -or $script:aiProviderKeys.Count)
        if (!$script:aiReviewEnabled) { $script:aiReview = New-AiReview }
        $window.Close()
    })
    $enable.Add_Click({
        $value = $keyField.Text.Trim()
        $path = & $getCredentialPath
        $isZhipu = $provider.SelectedItem -eq 'Zhipu'
        $previous = if ($isZhipu) { $script:aiReviewKey } else { $script:aiProviderKeys[$provider.SelectedItem] }
        $newKey = $null
        if ($value) {
            if ($value -notmatch '^[A-Za-z0-9_.-]+$' -or $value.Contains('...')) {
                $null = [Windows.Forms.MessageBox]::Show($window,'The API key contains unexpected characters.','Check the key')
                return
            }
            $newKey = ConvertTo-SecureString -String $value -AsPlainText -Force
        }
        $activeKey = if ($newKey) { $newKey } else { $previous }
        if ($rememberKey.Checked -and !$activeKey) {
            $feedback.Text = 'Enter a key to remember it, or clear Remember API key for local preview.'
            return
        }
        try {
            if ($path) {
                $keyToSave = if ($rememberKey.Checked) { $activeKey } else { $null }
                Set-RememberedAiKey $path $keyToSave
            }
        } catch {
            if ($newKey) { $newKey.Dispose() }
            $feedback.Text = 'Could not update the saved key. Check that the app data folder is writable and try again.'
            return
        }
        if ($newKey) {
            if ($previous) { $previous.Dispose() }
            if ($isZhipu) { $script:aiReviewKey = $newKey }
            else { $script:aiProviderKeys[$provider.SelectedItem] = $newKey }
        }
        $script:aiReviewKeyLoadFailed = $false
        $script:aiReviewEnabled = $true
        $keyField.Clear()
        $showKey.Checked = $false
        $feedback.Text = if ($rememberKey.Checked -and $activeKey) {
            'AI review enabled. Your key is encrypted for this Windows account and will be loaded on restart. API access is verified when you send a review.'
        } elseif ($activeKey) {
            'AI review enabled. Click Done, then Review last session or stop a new session. Preview the activities and click Send for review to verify access with the selected provider.'
        } else {
            'Local preview enabled. Click Done, run a session, then stop to see captured titles. Add an API key here when you want to send a review.'
        }
        $enable.Text = 'Enabled'
        $enable.Enabled = $false
    })
    $portal.Add_Click({
        $url = switch ($provider.SelectedItem) {
            'OpenAI' { 'https://platform.openai.com/api-keys' }
            'Claude' { 'https://platform.claude.com/settings/keys' }
            'DeepSeek' { 'https://platform.deepseek.com/api_keys' }
            default { 'https://bigmodel.cn/usercenter/proj-mgmt/apikeys' }
        }
        Start-Process $url
    })
    $done.Add_Click({ $window.Close() })
    $custom.Add_Click({
        Show-CustomAiSettings $window
        if ($script:customAiProfile) { $feedback.Text = 'Custom model configured: ' + $script:customAiProfile.Model }
    })
    $window.ResumeLayout($true)
    # Let wrapped labels and button rows determine the initial height, with a
    # scrollable fallback on small screens. Resizing keeps the content flowing.
    $fitContent = {
        $area = [Windows.Forms.Screen]::FromHandle($window.Handle).WorkingArea
        $window.PerformLayout()
        $height = $layout.GetPreferredSize([Drawing.Size]::new($window.ContentPanel.ClientSize.Width,0)).Height
        $needed = $height + $window.CaptionHeight + $window.Padding.Vertical + 12
        $maxH = $area.Height - 80
        $window.ContentPanel.AutoScroll = ($needed -gt $maxH)
        $window.ClientSize = [Drawing.Size]::new($window.ClientSize.Width,[Math]::Min($needed,$maxH))
    }
    $window.Add_Shown($fitContent)
    $feedback.Add_TextChanged($fitContent)
    try { $null = $window.ShowDialog($Owner) } finally { $keyField.Clear(); $window.Dispose() }
}

function Show-CustomAiSettings($Owner) {
    $window = New-ReviewWindow 'FocusRelay - Custom API' 510
    $layout = [Windows.Forms.TableLayoutPanel]::new()
    $layout.Dock='Top'; $layout.AutoSize=$true; $layout.ColumnCount=1
    $layout.Padding=[Windows.Forms.Padding]::new(22,10,22,20)
    $null=$layout.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new([Windows.Forms.SizeType]::Percent,100))
    $window.ContentPanel.Controls.Add($layout)

    $heading=[Windows.Forms.Label]::new()
    $heading.Text='Custom API connection'
    $heading.Font=[Drawing.Font]::new($window.Font.FontFamily,16,[Drawing.FontStyle]::Bold)
    $heading.ForeColor=[Drawing.ColorTranslator]::FromHtml('#214333')
    $heading.AutoSize=$true; $heading.Dock='Fill'; $heading.Margin=[Windows.Forms.Padding]::new(0,0,0,10)
    $layout.Controls.Add($heading)

    $protocol = [RelayPicker]::new()
    $protocol.AutoSize=$true
    $protocol.Items.AddRange(@('Chat Completions','Anthropic'))
    $protocol.SelectedIndex=if ($script:customAiProfile -and $script:customAiProfile.Protocol -eq 'Anthropic') {1} else {0}
    $endpoint = [Windows.Forms.TextBox]::new()
    $endpoint.Text=[string]$script:customAiProfile.Endpoint
    $model = [Windows.Forms.TextBox]::new()
    $model.Text=[string]$script:customAiProfile.Model
    $starter = [RelayPicker]::new()
    $starter.AutoSize=$true; $starter.DisplayMember='Label'
    $starter.Items.AddRange(@([pscustomobject]@{Label='Enter connection manually'}) + @(Get-AiReviewModels | Where-Object Provider -ne 'Zhipu'))
    $starter.SelectedIndex=0
    $starter.Add_SelectedIndexChanged({
        $example=$starter.SelectedItem
        if (!$example.Endpoint) {return}
        $endpoint.Text=$example.Endpoint
        $model.Text=$example.Model
        $protocol.SelectedIndex=if ($example.Protocol -eq 'Anthropic') {1} else {0}
    })
    $key = [Windows.Forms.TextBox]::new()
    $key.UseSystemPasswordChar=$true
    $key.MaxLength=512
    $remember = [Windows.Forms.CheckBox]::new()
    $remember.AutoSize=$true
    $remember.ForeColor=[Drawing.ColorTranslator]::FromHtml('#345442')
    $remember.Margin=[Windows.Forms.Padding]::new(0,2,0,10)
    $remember.Text='Remember key for this endpoint on this Windows account'
    if ($script:customAiProfile) {
        $remember.Checked=[IO.File]::Exists((Get-CustomAiKeyPath $script:dataRoot $script:customAiProfile))
    }
    $fields=[ordered]@{
        'Connection template (optional)'=$starter
        'API protocol (Chat Completions = OpenAI-compatible)'=$protocol
        'Full HTTPS endpoint (including /chat/completions or /messages)'=$endpoint
        'Model ID'=$model
        'API key (required when the endpoint or protocol changes)'=$key
    }
    foreach ($field in $fields.GetEnumerator()) {
        $label=[Windows.Forms.Label]::new()
        $label.AutoSize=$true; $label.Text=$field.Key
        $label.ForeColor=[Drawing.ColorTranslator]::FromHtml('#345442')
        $label.Margin=[Windows.Forms.Padding]::new(0,2,0,3)
        $layout.Controls.Add($label)
        $field.Value.AccessibleName=$field.Key
        if ($field.Value -is [Windows.Forms.TextBox]) {
            $layout.Controls.Add((New-DialogField $field.Value))
        } else {
            $field.Value.Dock='Fill'
            $field.Value.Margin=[Windows.Forms.Padding]::new(0,2,0,10)
            $layout.Controls.Add($field.Value)
        }
    }
    $layout.Controls.Add($remember)
    $feedback=[Windows.Forms.Label]::new()
    $feedback.AutoSize=$true; $feedback.Dock='Fill'
    $feedback.ForeColor=[Drawing.ColorTranslator]::FromHtml('#345442')
    $feedback.Margin=[Windows.Forms.Padding]::new(0,0,0,10)
    $feedback.Text='When selected in a review, this endpoint receives the activities you share.'
    $layout.Controls.Add($feedback)
    $actions=[Windows.Forms.FlowLayoutPanel]::new()
    $actions.Dock='Fill';$actions.AutoSize=$true
    $layout.Controls.Add($actions)
    $save=[RelayButton]::new();$save.Text='Save custom API';$save.Tone='Primary'
    $cancel=[RelayButton]::new();$cancel.Text='Cancel';$cancel.DialogResult='Cancel'
    foreach ($button in @($save,$cancel)) {
        $button.AutoSize=$true; $button.Padding=[Windows.Forms.Padding]::new(12,7,12,7)
        $actions.Controls.Add($button)
    }
    $window.AcceptButton=$save;$window.CancelButton=$cancel
    $save.Add_Click({
        $newKey=$null
        try { $profile=New-CustomAiProfile ($endpoint.Text.Trim()) ($model.Text.Trim()) $protocol.SelectedItem }
        catch { $feedback.Text=$_.Exception.Message; return }
        $previous=$script:aiProviderKeys['Custom']
        $sameEndpoint=$script:customAiProfile -and $script:customAiProfile.Endpoint -ceq $profile.Endpoint -and $script:customAiProfile.Protocol -ceq $profile.Protocol
        $value=$key.Text.Trim()
        if ($value) {
            if ($value -notmatch '^[!-~]+$' -or $value.Contains('...')) { $feedback.Text='Enter the complete API key.';return }
            $newKey=ConvertTo-SecureString -String $value -AsPlainText -Force
        } elseif (!$sameEndpoint -or !$previous) {
            $example=$starter.SelectedItem
            $exampleProtocol=if ($example.Protocol) {$example.Protocol} else {'Chat Completions'}
            if ($example.Provider -and $example.Endpoint -ceq $profile.Endpoint -and $exampleProtocol -ceq $profile.Protocol -and $script:aiProviderKeys[$example.Provider]) {
                $newKey=$script:aiProviderKeys[$example.Provider].Copy()
            } else {
                $feedback.Text='Enter an API key for this endpoint.'
                return
            }
        }
        $active = if ($newKey) {$newKey} else {$previous}
        try {
            $path=Get-CustomAiKeyPath $script:dataRoot $profile
            $saveKey=if($remember.Checked){$active}else{$null}
            Set-RememberedAiKey $path $saveKey
            $profile | Select-Object Endpoint,Model,Protocol | ConvertTo-Json -Compress |
                Set-Content -LiteralPath $script:customAiProfilePath -Encoding UTF8 -ErrorAction Stop
        } catch {
            if ($newKey) { $newKey.Dispose() }
            $feedback.Text='Could not save the custom configuration. Check the app data folder.'
            return
        }
        if ($newKey -and $previous) { $previous.Dispose() }
        $script:aiProviderKeys['Custom']=$active
        $script:customAiProfile=$profile
        $script:aiReviewEnabled=$true
        $window.Close()
    })
    $fitCustom = {
        $area = [Windows.Forms.Screen]::FromHandle($window.Handle).WorkingArea
        $window.PerformLayout()
        $height = $layout.GetPreferredSize([Drawing.Size]::new($window.ContentPanel.ClientSize.Width,0)).Height
        $needed = $height + $window.CaptionHeight + $window.Padding.Vertical + 12
        $maxH = $area.Height - 80
        $window.ContentPanel.AutoScroll = ($needed -gt $maxH)
        $window.ClientSize = [Drawing.Size]::new($window.ClientSize.Width,[Math]::Min($needed,$maxH))
        $endpoint.SelectionLength = 0; $model.SelectionLength = 0
        $window.ActiveControl = $save
    }
    $window.Add_Shown($fitCustom)
    $feedback.Add_TextChanged($fitCustom)
    $window.ResumeLayout($true)
    try { $null=$window.ShowDialog($Owner) } finally { $key.Clear(); $window.Dispose() }
}

function Set-ReviewCanvas($Window,$Layout) {
    $Window.BackColor = [Drawing.ColorTranslator]::FromHtml('#EAF2EC')
    $Window.SageChrome = $true
    $hostPanel = [Windows.Forms.Panel]::new()
    $hostPanel.Dock = 'Fill'
    $hostPanel.BackColor = $Window.BackColor
    $hostPanel.Tag = $Layout
    $Layout.Dock = 'None'
    $Layout.BackColor = $Window.BackColor
    $hostPanel.Controls.Add($Layout)
    $Window.ContentPanel.Controls.Add($hostPanel)
    $hostPanel.Add_Resize({param($sender,$eventArgs)
        $dpi = [GuardDpi]::GetDpiForWindow($sender.Handle) / 96.0
        $width = [int][Math]::Min($sender.ClientSize.Width,880 * $dpi)
        $left = [int](($sender.ClientSize.Width-$width)/2)
        $sender.Tag.SetBounds($left,0,$width,$sender.ClientSize.Height)
    })
}

function Get-ReviewProviderKey($Profile) {
    if (!$Profile) {return}
    if ($Profile.Provider -eq 'Zhipu') {return $script:aiReviewKey}
    if ($script:aiProviderKeys) {return $script:aiProviderKeys[$Profile.Provider]}
}

function Update-AiReviewSendState($View,[int]$SelectedCount=-1,[switch]$ShowGuidance) {
    if ($View.Busy) {return}
    if ($SelectedCount -lt 0) {$SelectedCount=$View.List.CheckedIndices.Count}
    $blocked = if (!(Get-ReviewProviderKey $View.ModelPicker.SelectedItem)) {
        'Local review is available. To send to AI, add a key in Settings > AI settings and reopen this review.'
    } elseif ([string]::IsNullOrWhiteSpace($View.Summary.Text)) {
        'Add a short note above about what you worked on to enable AI review.'
    } elseif ($SelectedCount -lt 1 -or $SelectedCount -gt 40) {
        'Select between 1 and 40 activities to enable AI review.'
    }
    $View.Send.Enabled = !$blocked
    if ($ShowGuidance -or $blocked) {
        $View.ResultLabel.Text = 'Before you send'
        $View.ResultLabel.ForeColor = $View.Result.ForeColor
        $View.Result.Text = if ($blocked) {$blocked} else {
            'AI fills clear decisions and leaves ambiguous activity for you. You can change any answer. The provider receives checked activity metadata, notes and rules. Durations stay local. API charges may apply.'
        }
    }
}

function New-AiSessionReviewView([object[]]$Rows) {
    $window = New-ReviewWindow 'FocusRelay - Review this session' 660
    $window.ContentPanel.AutoScroll = $false
    $window.MaximizeBox = $true
    $window.ClientSize = [Drawing.Size]::new(760,690)
    $layout = [Windows.Forms.TableLayoutPanel]::new()
    $layout.Dock = 'Fill'
    $layout.ColumnCount = 1
    $layout.RowCount = 8
    $layout.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new([Windows.Forms.SizeType]::Percent,100)) | Out-Null
    foreach ($type in @('AutoSize','Absolute','AutoSize','Percent','AutoSize','Absolute','AutoSize','AutoSize')) {
        $style = [Windows.Forms.RowStyle]::new()
        $style.SizeType = $type
        $layout.RowStyles.Add($style) | Out-Null
    }
    $layout.RowStyles[3].Height = 100
    Set-ReviewCanvas $window $layout
    $intro = [Windows.Forms.Label]::new()
    $intro.Text = 'Session review'
    $intro.Font = [Drawing.Font]::new($window.Font.FontFamily,19,[Drawing.FontStyle]::Bold)
    $intro.ForeColor = [Drawing.ColorTranslator]::FromHtml('#214333')
    $intro.AutoSize = $true
    $intro.Dock = 'Fill'
    $layout.Controls.Add($intro,0,0)
    $contextPage = [RelayReviewCard]::new()
    $rulesPage = [RelayReviewCard]::new()
    foreach ($page in @($contextPage,$rulesPage)) {
        $page.ColumnCount = 1
        $page.BackColor = [Drawing.Color]::White
        $page.Padding = [Windows.Forms.Padding]::new(9,7,9,7)
    }
    $contextPage.RowCount = 1
    $null=$contextPage.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent',100))
    $rulesPage.RowCount = 2
    $null=$rulesPage.RowStyles.Add([Windows.Forms.RowStyle]::new('AutoSize'))
    $null=$rulesPage.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent',100))
    $rulesToolbar = [Windows.Forms.TableLayoutPanel]::new()
    $rulesToolbar.Dock = 'Top'; $rulesToolbar.AutoSize = $true
    $rulesToolbar.ColumnCount = 3; $rulesToolbar.RowCount = 1
    $rulesToolbar.Margin = [Windows.Forms.Padding]::new(0,0,0,4)
    $null=$rulesToolbar.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Percent',100))
    $null=$rulesToolbar.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('AutoSize'))
    $null=$rulesToolbar.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('AutoSize'))
    $rulesPage.Controls.Add($rulesToolbar,0,0)
    $contextTabs = [RelaySegmentedPages]::new([string[]]@('What I worked on','AI rules'),[Windows.Forms.Control[]]@($contextPage,$rulesPage))
    $contextTabs.Dock = 'Fill'
    $summary = [RelayReviewText]::new()
    $summary.AccessibleName = 'Session summary - include all topics and how you used music or other media'
    $summary.Multiline = $true
    $summary.BackColor = [Drawing.Color]::White
    $summary.BorderStyle = 'None'
    $summary.Dock = 'Fill'
    $summary.Margin = [Windows.Forms.Padding]::new(0)
    $summary.MaxLength = 400
    $contextPage.Controls.Add($summary,0,0)
    $instructions = [RelayReviewText]::new()
    $instructions.AccessibleName = 'AI review instructions'
    $instructions.Multiline = $true
    $instructions.BackColor = $summary.BackColor
    $instructions.BorderStyle = 'None'
    $instructions.Dock = 'Fill'
    $instructions.Margin = [Windows.Forms.Padding]::new(0,2,0,0)
    $instructions.MaxLength = 2500
    $instructions.Text = if ([string]::IsNullOrWhiteSpace($script:aiReviewInstructions)) { Get-DefaultAiReviewInstructions } else { $script:aiReviewInstructions }
    $rulesPage.Controls.Add($instructions,0,1)
    $templates = [RelayPicker]::new()
    $templates.AccessibleName = 'AI rules scenario template'
    $templates.Dock = 'Fill'; $templates.AutoSize = $true
    $templates.Margin = [Windows.Forms.Padding]::new(0,0,6,0)
    $templates.DisplayMember = 'Name'
    $templates.Items.AddRange(@([pscustomobject]@{Name='Choose a scenario template';Rules=''} ) + @(Get-AiReviewRuleTemplates))
    $templates.SelectedIndex = 0
    $templates.Tag = $instructions
    $templates.Add_SelectedIndexChanged({param($sender,$eventArgs)
        if ($sender.SelectedItem.Rules) { $sender.Tag.Text = $sender.SelectedItem.Rules }
    })
    $rulesToolbar.Controls.Add($templates,0,0)
    $layout.Controls.Add($contextTabs,0,1)
    $selectionLabel = [Windows.Forms.Label]::new()
    $selectionLabel.Text = 'Activities to share  ·  Up to 40'
    $selectionLabel.ForeColor = $intro.ForeColor
    $selectionLabel.AutoSize = $true
    $selectionLabel.Dock = 'Fill'
    $layout.Controls.Add($selectionLabel,0,2)
    $list = [RelayReviewChecklist]::new()
    $list.AccessibleName = 'Captured activities'
    $list.Dock = 'Fill'
    # IntegralHeight can resize a WinForms list after DPI/font scaling, allowing
    # it to cover adjacent controls. The layout owns its height instead.
    $list.IntegralHeight = $false
    $list.CheckOnClick = $true
    $list.HorizontalScrollbar = $true
    $list.BackColor = $summary.BackColor
    $list.BorderStyle = 'None'
    $list.ForeColor = $intro.ForeColor
    $listCard = [RelayReviewCard]::new()
    $listCard.Dock = 'Fill'; $listCard.ColumnCount = 1; $listCard.RowCount = 1
    $null = $listCard.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent',100))
    $listCard.BackColor = $summary.BackColor
    $listCard.Padding = [Windows.Forms.Padding]::new(8,6,8,6)
    $listCard.Controls.Add($list,0,0)
    $layout.Controls.Add($listCard,0,3)
    $index = 0
    foreach ($row in $Rows) {
        $index++
        $where = if ($row.Source -eq 'web') {$row.Domain} else {$row.App}
        if (!$where) {$where='activity'}
        $prefix = if($row.SessionLabel){$row.SessionLabel+' | '}else{''}
        $checked = if($row.PSObject.Properties['InitiallySelected']){[bool]$row.InitiallySelected}else{$index -le 40}
        $null = $list.Items.Add(($prefix+('{0} s | [{1}] {2}' -f [Math]::Round($row.Seconds,1), $where, $row.Title)), $checked)
    }
    $resultLabel = [Windows.Forms.Label]::new()
    $resultLabel.Text = 'Before you send'
    $resultLabel.ForeColor = $intro.ForeColor
    $resultLabel.AutoSize = $true
    $resultLabel.Dock = 'Fill'
    $layout.Controls.Add($resultLabel,0,4)
    $result = [RelayReviewText]::new()
    $result.AccessibleName = 'Review result details'
    $result.Multiline = $true
    $result.ReadOnly = $true
    $result.BackColor = [Drawing.Color]::FromArgb(228,239,231)
    $result.ForeColor = $intro.ForeColor
    $result.BorderStyle = 'None'
    $result.Dock = 'Fill'
    $result.Margin = [Windows.Forms.Padding]::new(0)
    $result.WordWrap = $true
    $resultCard = [RelayReviewCard]::new()
    $resultCard.Dock = 'Fill'; $resultCard.ColumnCount = 1; $resultCard.RowCount = 1
    $null=$resultCard.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent',100))
    $resultCard.BackColor = $result.BackColor
    $resultCard.Padding = [Windows.Forms.Padding]::new(10,6,10,6)
    $resultCard.Controls.Add($result,0,0)
    $layout.Controls.Add($resultCard,0,5)
    $modelPicker = [RelayPicker]::new()
    $modelPicker.AccessibleName = 'AI provider and model'
    $modelPicker.AutoSize = $true
    $modelPicker.Dock = 'Fill'
    $modelPicker.DisplayMember = 'Label'
    foreach ($knownModel in @(Get-AiReviewModels)) {
        if (Get-ReviewProviderKey $knownModel) { $null = $modelPicker.Items.Add($knownModel) }
    }
    if ($script:customAiProfile) { $null=$modelPicker.Items.Add($script:customAiProfile) }
    if ($modelPicker.Items.Count) { $modelPicker.SelectedIndex = 0 }
    $layout.Controls.Add($modelPicker,0,6)
    $actions = [Windows.Forms.FlowLayoutPanel]::new()
    $actions.Dock = 'Fill'
    $actions.AutoSize = $true
    $actions.AutoSizeMode = 'GrowAndShrink'
    $actions.WrapContents = $true
    $actions.FlowDirection = 'RightToLeft'
    $layout.Controls.Add($actions,0,7)
    $close = [RelayButton]::new()
    $close.Text = 'Close'
    $send = [RelayButton]::new()
    $send.Text = 'Send for review'
    $send.Tone = 'Primary'
    $resetRules = [RelayButton]::new()
    $resetRules.Text = 'Reset AI rules'
    $resetRules.Tone = 'Quiet'
    $prompt = [RelayButton]::new()
    $prompt.Text = 'View system prompt'
    $prompt.Tone = 'Quiet'
    $confirm = [RelayButton]::new()
    $confirm.Text = 'Review manually'
    $prompt.Margin = [Windows.Forms.Padding]::new(0,0,6,0)
    $resetRules.Margin = [Windows.Forms.Padding]::new(0)
    foreach ($button in @($send,$confirm,$close,$prompt,$resetRules)) {
        $button.AutoSize = $true
        $button.AutoSizeMode = 'GrowAndShrink'
        if ($button -in @($prompt,$resetRules)) {
            $button.Padding = [Windows.Forms.Padding]::new(10,5,10,5)
        } else {
            $button.Padding = [Windows.Forms.Padding]::new(12,7,12,7)
            $actions.Controls.Add($button)
        }
    }
    $rulesToolbar.Controls.Add($prompt,1,0)
    $rulesToolbar.Controls.Add($resetRules,2,0)
    $prompt.Add_Click({param($sender,$eventArgs)
        $dialog = New-ReviewWindow 'FocusRelay - System prompt' 430
        $dialog.BackColor = [Drawing.ColorTranslator]::FromHtml('#EAF2EC')
        $dialog.SageChrome = $true
        $dialog.ContentPanel.AutoScroll = $false
        $wrap = [Windows.Forms.TableLayoutPanel]::new()
        $wrap.Dock = 'Fill'; $wrap.ColumnCount = 1; $wrap.RowCount = 3
        $wrap.Padding = [Windows.Forms.Padding]::new(22,8,22,16)
        $null = $wrap.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Percent',100))
        $null = $wrap.RowStyles.Add([Windows.Forms.RowStyle]::new('AutoSize'))
        $null = $wrap.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent',100))
        $null = $wrap.RowStyles.Add([Windows.Forms.RowStyle]::new('AutoSize'))
        $hdr = [Windows.Forms.Label]::new()
        $hdr.Text = 'Fixed system prompt (read-only)'
        $hdr.Font = [Drawing.Font]::new($dialog.Font.FontFamily,15,[Drawing.FontStyle]::Bold)
        $hdr.ForeColor = [Drawing.ColorTranslator]::FromHtml('#214333')
        $hdr.AutoSize = $true; $hdr.Dock = 'Fill'; $hdr.Margin = [Windows.Forms.Padding]::new(0,0,0,10)
        $wrap.Controls.Add($hdr,0,0)
        $card = [RelayReviewCard]::new()
        $card.Dock = 'Fill'; $card.ColumnCount = 1; $card.RowCount = 1
        $null = $card.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent',100))
        $card.BackColor = [Drawing.Color]::White
        $card.Padding = [Windows.Forms.Padding]::new(14,12,14,12)
        $body = [RelayReviewText]::new()
        $body.Multiline = $true; $body.ReadOnly = $true; $body.Dock = 'Fill'
        $body.BackColor = [Drawing.Color]::White
        $body.ForeColor = [Drawing.ColorTranslator]::FromHtml('#214333')
        $body.Text = Get-AiReviewSystemPrompt
        $card.Controls.Add($body,0,0)
        $wrap.Controls.Add($card,0,1)
        $bar = [Windows.Forms.FlowLayoutPanel]::new()
        $bar.Dock = 'Fill'; $bar.AutoSize = $true; $bar.FlowDirection = 'RightToLeft'
        $bar.Margin = [Windows.Forms.Padding]::new(0,10,0,0)
        $ok = [RelayButton]::new(); $ok.Text = 'Close'; $ok.AutoSize = $true
        $ok.Padding = [Windows.Forms.Padding]::new(14,7,14,7)
        $ok.Add_Click({param($s,$e) $s.FindForm().Close()})
        $bar.Controls.Add($ok)
        $wrap.Controls.Add($bar,0,2)
        $dialog.CancelButton = $ok
        $dialog.ContentPanel.Controls.Add($wrap)
        $dialog.Add_Shown({ $body.SelectionStart = 0; $body.SelectionLength = 0 })
        $dialog.ResumeLayout($true)
        try { $null = $dialog.ShowDialog($sender.FindForm()) } finally { $dialog.Dispose() }
    })
    $resetRules.Add_Click({param($sender,$eventArgs)
        $editor = $sender.FindForm().Tag
        $editor.Instructions.Text = if ($editor.Templates.SelectedItem.Rules) { $editor.Templates.SelectedItem.Rules } else { Get-DefaultAiReviewInstructions }
        $editor.ContextTabs.SelectedIndex = 1
    })
    $window.Add_FormClosing({param($sender,$eventArgs)
        $script:aiReviewInstructions = $sender.Tag.Instructions.Text
        try {Save-AiReviewContext $script:aiReviewHistoryPath $sender.Tag.Rows $sender.Tag.Summary.Text $sender.Tag.Instructions.Text}
        catch {$null=[Windows.Forms.MessageBox]::Show($sender,'Could not save the session note. Existing history was left unchanged.','Local history')}
    })
    $window.CancelButton = $close
    $window.ResumeLayout($true)
    $sessionIds = @($Rows | ForEach-Object SessionId | Where-Object {$_} | Sort-Object -Unique)
    if ($sessionIds.Count -eq 1 -and $Rows[0].SessionContext) { $summary.Text=$Rows[0].SessionContext }
    elseif ($sessionIds.Count -gt 1 -and !($Rows | Where-Object {[string]::IsNullOrWhiteSpace($_.SessionContext)} | Select-Object -First 1)) { $summary.Text='Use the notes saved with each session.' }
    if ($sessionIds.Count -eq 1 -and $Rows[0].SessionRules) {$instructions.Text=$Rows[0].SessionRules}
    $view = [pscustomobject]@{Window=$window;Layout=$layout;Rows=$Rows;Summary=$summary;Instructions=$instructions;ContextTabs=$contextTabs;Templates=$templates;ResetRules=$resetRules;List=$list;Result=$result;ResultLabel=$resultLabel;Close=$close;Send=$send;Confirm=$confirm;ModelPicker=$modelPicker;Busy=$false}
    # Derive row heights from the rendered font at the current monitor DPI.
    # Only the list consumes spare height; the result and buttons stay visible.
    $window.Tag = $view
    $refreshGuidance = {param($sender,$eventArgs) Update-AiReviewSendState $sender.FindForm().Tag -ShowGuidance}
    $summary.Add_TextChanged($refreshGuidance)
    $modelPicker.Add_SelectedIndexChanged($refreshGuidance)
    $list.Add_ItemCheck({param($sender,$eventArgs)
        $count = $sender.CheckedIndices.Count + [int]($eventArgs.NewValue -eq 'Checked') - [int]($eventArgs.CurrentValue -eq 'Checked')
        Update-AiReviewSendState $sender.FindForm().Tag -SelectedCount $count -ShowGuidance
    })
    Update-AiReviewSendState $view -ShowGuidance
    $updateMetrics = {
        param($sender,$eventArgs)
        $view = $sender.Tag
        $graphics = $sender.CreateGraphics()
        try { $line = [Math]::Max($sender.Font.Height,[Math]::Ceiling($sender.Font.GetHeight($graphics))) } finally { $graphics.Dispose() }
        $gap = [int][Math]::Ceiling($line*0.43)
        $view.Layout.Padding = [Windows.Forms.Padding]::new($gap*2,$gap,$gap*2,$gap)
        foreach ($control in $view.Layout.Controls) { $control.Margin = [Windows.Forms.Padding]::new(0,0,0,$gap) }
        $view.Layout.RowStyles[1].Height = [int]($line*11.5+$gap)
        $view.Layout.RowStyles[5].Height = [int]($line*6+$gap+$view.Result.Parent.Padding.Vertical)
        $sender.PerformLayout()
        if ($eventArgs -is [Windows.Forms.DpiChangedEventArgs] -or $eventArgs -is [EventArgs]) {
            $area = [Windows.Forms.Screen]::FromHandle($sender.Handle).WorkingArea
            $listChrome = if ($view.List.Parent -ne $view.Layout) { $view.List.Parent.Margin.Vertical + $view.List.Parent.Padding.Vertical } else { $view.List.Margin.Vertical }
            $fixedHeight = $view.Layout.Padding.Vertical + $view.Layout.RowStyles[1].Height + $view.Layout.RowStyles[5].Height + $listChrome
            foreach ($row in @(0,2,4,6,7)) {
                $control = $view.Layout.GetControlFromPosition(0,$row)
                $fixedHeight += $control.GetPreferredSize([Drawing.Size]::new($view.Layout.ClientSize.Width-$view.Layout.Padding.Horizontal,0)).Height + $control.Margin.Vertical
            }
            $chrome = $sender.CaptionHeight + $sender.Padding.Vertical
            $minWidth = [int][Math]::Min($line*36,$area.Width-48)
            $minHeight = [int][Math]::Min($fixedHeight+$line*4+$chrome,$area.Height-32)
            $sender.MinimumSize = [Drawing.Size]::new($minWidth,$minHeight)
            if ($sender.WindowState -eq 'Normal') {
                if ($sender.Height -gt $area.Height-32) { $sender.Height = $area.Height-32 }
                if ($sender.Width -gt $area.Width-32) { $sender.Width = $area.Width-32 }
                $sender.Left = [Math]::Max($area.Left,[Math]::Min($sender.Left,$area.Right-$sender.Width))
                $sender.Top = [Math]::Max($area.Top,[Math]::Min($sender.Top,$area.Bottom-$sender.Height))
            }
        }
    }
    $window.Add_Shown($updateMetrics)
    $window.Add_DpiChanged($updateMetrics)
    $window.Add_FontChanged($updateMetrics)
    return $view
}

function Format-ConfirmedReview($Totals) {
    $focus = [Math]::Round($Totals.Focus,1)
    $other = [Math]::Round($Totals.Other,1)
    'Confirmed focus: {0} min {1:0.#} s    |    Marked No: {2} min {3:0.#} s' -f [Math]::Floor($focus / 60),($focus % 60),[Math]::Floor($other / 60),($other % 60)
}

function New-AiReviewCard($Row,$Suggestion,[string]$Answer) {
    $card = [RelayReviewCard]::new()
    $card.AutoSize = $true; $card.AutoSizeMode = 'GrowAndShrink'
    $card.Dock = 'Top'; $card.ColumnCount = 3; $card.RowCount = 3
    $null = $card.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Percent',100))
    $null = $card.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('AutoSize'))
    $null = $card.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('AutoSize'))
    $card.BackColor = [Drawing.Color]::White
    $card.Padding = [Windows.Forms.Padding]::new(13,10,13,10)
    $card.Margin = [Windows.Forms.Padding]::new(0,0,9,9)

    $meta = [Windows.Forms.Label]::new()
    $meta.AutoSize = $true; $meta.Dock = 'Fill'
    $meta.ForeColor = [Drawing.Color]::FromArgb(78,105,90)
    $source = if ($Row.SessionLabel) { $Row.SessionLabel + '  /  ' } else { '' }
    $meta.Text = '{0}{1:0.#} seconds' -f $source,$Row.Seconds
    $card.Controls.Add($meta,0,0)

    $title = [Windows.Forms.Label]::new()
    $title.AutoSize = $true; $title.Dock = 'Fill'
    $title.ForeColor = [Drawing.Color]::FromArgb(27,58,44)
    $title.Font = [Drawing.Font]::new($form.Font,[Drawing.FontStyle]::Bold)
    $title.Text = if ($Row.Domain -match '(^|\.)youtube\.com$') { $Row.Title -replace '^\(\d+\)\s*|\s*-\s*YouTube$','' } else { $Row.Title }
    $card.Controls.Add($title,0,1)

    $note = [Windows.Forms.Label]::new()
    $note.AutoSize = $true; $note.Dock = 'Fill'
    $note.ForeColor = $meta.ForeColor
    $label = switch ($Suggestion.Category) {
        'related' { 'AI suggests Yes' }
        'unrelated' { 'AI suggests No' }
        'supportive' { 'Background support' }
        'unknown' { 'Needs your judgment' }
        default { 'Local decision' }
    }
    $note.Text = if ($Suggestion.Reason) { $label + '  ·  ' + $Suggestion.Reason } else { $label }
    $card.Controls.Add($note,0,2)
    $card.SetColumnSpan($note,3)

    $buttons = @{}
    foreach ($choice in @('Yes','No')) {
        $button = [RelayButton]::new()
        $button.Text = $choice
        $button.AutoSize = $true
        $button.Padding = [Windows.Forms.Padding]::new(10,4,10,4)
        $button.Anchor = 'Top'
        $button.Tag = [pscustomobject]@{Id=$Row.Id;Answer=$choice}
        $button.Add_Click({param($sender,$eventArgs)
            $view = $sender.FindForm().Tag
            $id = $sender.Tag.Id
            $choice = $sender.Tag.Answer
            $view.Decisions[$id] = $choice
            $view.UserDecisions[$id] = $choice
            $card = $view.Cards[$id]
            Set-AiReviewCardAnswer $card $choice
            $card.AddRule.Visible = $choice -eq 'No' -and [bool]$card.AddRule.Tag.Rule
            Update-AiConfirmationProgress $view
        })
        $buttons[$choice] = $button
        $column = if ($choice -eq 'Yes') {1} else {2}
        $card.Controls.Add($button,$column,0)
        $card.SetRowSpan($button,2)
    }
    $addRule = [RelayButton]::new()
    $addRule.Text = 'Add to distraction rules'
    $addRule.Tone = 'Quiet'; $addRule.AutoSize = $true; $addRule.Anchor = 'Right'; $addRule.Visible = $false
    $addRule.Padding = [Windows.Forms.Padding]::new(9,4,9,4)
    $rulePath = if ($script:dataRoot -and !$SmokeTest) { Join-Path $script:dataRoot 'config.json' } else { '' }
    $rule = if ($rulePath) { Get-ReviewDistractionRule $Row }
    $addRule.Tag = [pscustomobject]@{Id=$Row.Id;Path=$rulePath;Rule=$rule}
    $addRule.Add_Click({param($sender,$eventArgs)
        $window = $sender.FindForm()
        $entry = $sender.Tag
        if (!$entry.Rule -or $window.Tag.UserDecisions[$entry.Id] -ne 'No') { return }
        $scope = if ($entry.Rule.Kind -eq 'blockedDomains') { 'the entire domain and its subdomains' } else { 'the entire foreground app' }
        $message = "Add $($entry.Rule.Value) to distraction reminders? This applies to $scope. Existing allow rules still take priority."
        $choice = [Windows.Forms.MessageBox]::Show($window,$message,'Add distraction rule','YesNo','Question','Button2')
        if ($choice -ne 'Yes') { return }
        try {
            $script:config = Add-ReviewDistractionRule $entry.Path $entry.Rule
            $sender.Text = 'Rule added'; $sender.Enabled = $false
        } catch {
            $null = [Windows.Forms.MessageBox]::Show($window,'Could not save the distraction rule.','Distraction rules')
        }
    })
    $card.RowCount = 4
    $card.Controls.Add($addRule,0,3)
    $card.SetColumnSpan($addRule,3)
    $view = [pscustomobject]@{Panel=$card;Title=$title;Note=$note;Yes=$buttons.Yes;No=$buttons.No;AddRule=$addRule}
    Set-AiReviewCardAnswer $view $Answer
    return $view
}

function Set-AiReviewCardAnswer($Card,[string]$Answer) {
    $paper = if ($Answer -eq 'Choose') { [Drawing.Color]::FromArgb(251,246,230) } else { [Drawing.Color]::White }
    $Card.Panel.BackColor = $paper
    foreach ($button in @($Card.Yes,$Card.No)) {
        $button.SurfaceColor = $paper
        $selected = $button.Text -eq $Answer
        $button.Tone = if (!$selected) {'Neutral'} elseif ($Answer -eq 'Yes') {'Primary'} else {'Soft'}
        $state = if ($selected) {'selected'} else {'available'}
        $button.AccessibleName = '{0}, {1}: {2}' -f $button.Text,$state,$Card.Title.Text
    }
}

function New-AiReviewConfirmation([object[]]$Rows,[object[]]$Suggestions,[string]$Insight,[hashtable]$Decisions) {
    $window = New-ReviewWindow 'FocusRelay - Confirm focus' 590
    $window.ClientSize = [Drawing.Size]::new(760,620)
    $window.MaximizeBox = $true
    $window.ContentPanel.AutoScroll = $false
    $window.MinimumSize = [Drawing.Size]::new(460,350)
    $fitScreen = {param($sender,$eventArgs)
        if ($sender.WindowState -ne 'Normal') { return }
        $area = [Windows.Forms.Screen]::FromHandle($sender.Handle).WorkingArea
        $sender.Width = [Math]::Min($sender.Width,$area.Width)
        $sender.Height = [Math]::Min($sender.Height,$area.Height)
        $sender.Left = [Math]::Max($area.Left,[Math]::Min($sender.Left,$area.Right-$sender.Width))
        $sender.Top = [Math]::Max($area.Top,[Math]::Min($sender.Top,$area.Bottom-$sender.Height))
    }
    $window.Add_Shown($fitScreen)
    $window.Add_DpiChanged($fitScreen)
    $layout = [Windows.Forms.TableLayoutPanel]::new()
    $layout.Padding = [Windows.Forms.Padding]::new(22,18,22,15)
    $layout.ColumnCount = 1; $layout.RowCount = 4
    foreach ($style in @('AutoSize','AutoSize','Percent','AutoSize')) {
        $null = $layout.RowStyles.Add([Windows.Forms.RowStyle]::new($style,100))
    }
    Set-ReviewCanvas $window $layout
    $title = [Windows.Forms.Label]::new()
    $title.Text = 'Confirm focus'; $title.AutoSize = $true; $title.Dock = 'Fill'
    $title.ForeColor = [Drawing.Color]::FromArgb(27,58,44)
    $title.Font = [Drawing.Font]::new($window.Font.FontFamily,19,[Drawing.FontStyle]::Bold)
    $layout.Controls.Add($title,0,0)
    $heading = [Windows.Forms.Label]::new()
    $heading.AutoSize = $true; $heading.Dock = 'Fill'
    $heading.ForeColor = [Drawing.Color]::FromArgb(78,105,90)
    $heading.Margin = [Windows.Forms.Padding]::new(3,3,3,12)
    $layout.Controls.Add($heading,0,1)

    $scroll = [Windows.Forms.Panel]::new()
    $scroll.Dock = 'Fill'; $scroll.AutoScroll = $true
    $scroll.AccessibleName = 'Activities and focus decisions'
    $stack = [Windows.Forms.TableLayoutPanel]::new()
    $stack.Dock = 'Top'; $stack.AutoSize = $true; $stack.AutoSizeMode = 'GrowAndShrink'
    $stack.ColumnCount = 1
    $null = $stack.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Percent',100))
    $scroll.Controls.Add($stack)
    $byId = @{}
    foreach ($item in $Suggestions) { $byId[$item.Id] = $item }
    $effective = @{}
    foreach ($row in $Rows) {
        $effective[$row.Id] = if ($Decisions.ContainsKey($row.Id)) { $Decisions[$row.Id] } else {
            switch ($byId[$row.Id].Category) {
                'related' { 'Yes' }
                'unrelated' { 'No' }
                default { 'Choose' }
            }
        }
    }
    $orderedRows = @($Rows | Where-Object { $effective[$_.Id] -eq 'Choose' }) +
        @($Rows | Where-Object { $effective[$_.Id] -ne 'Choose' })
    $cards = @{}
    $stack.SuspendLayout()
    foreach ($row in $orderedRows) {
        $card = New-AiReviewCard $row $byId[$row.Id] $effective[$row.Id]
        $cards[$row.Id] = $card
        $stack.Controls.Add($card.Panel)
    }
    $stack.ResumeLayout($false)

    $content = [Windows.Forms.Panel]::new()
    $content.Dock = 'Fill'
    $content.Controls.Add($scroll)
    $layout.Controls.Add($content,0,2)
    $report = [RelayReviewCard]::new()
    $report.Dock = 'Fill'; $report.Visible = $false
    $report.BackColor = [Drawing.Color]::White
    $report.Padding = [Windows.Forms.Padding]::new(20)
    $report.ColumnCount = 1
    $null = $report.RowStyles.Add([Windows.Forms.RowStyle]::new('AutoSize'))
    $null = $report.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent',100))
    $duration = [Windows.Forms.Label]::new()
    $duration.AutoSize = $true; $duration.Dock = 'Fill'
    $duration.ForeColor = $title.ForeColor
    $duration.Font = [Drawing.Font]::new($window.Font.FontFamily,28,[Drawing.FontStyle]::Bold)
    $report.Controls.Add($duration,0,0)
    $summary = [RelayReviewText]::new()
    $summary.Dock = 'Fill'; $summary.Multiline = $true; $summary.ReadOnly = $true
    $summary.BorderStyle = 'None'
    $summary.BackColor = [Drawing.Color]::White; $summary.ForeColor = $heading.ForeColor
    $summary.AccessibleName = 'Confirmed focus summary'
    $report.Controls.Add($summary,0,1)
    $content.Controls.Add($report)

    $actions = [Windows.Forms.FlowLayoutPanel]::new()
    $actions.Dock = 'Fill'; $actions.AutoSize = $true
    $actions.FlowDirection = 'RightToLeft'
    $layout.Controls.Add($actions,0,3)
    $close = [RelayButton]::new(); $close.Text = 'Close'
    $next = [RelayButton]::new(); $next.Text = 'Show summary'; $next.Tone = 'Primary'
    $back = [RelayButton]::new(); $back.Text = 'Back to decisions'; $back.Visible = $false
    foreach ($button in @($next,$back,$close)) {
        $button.AutoSize = $true; $button.Padding = [Windows.Forms.Padding]::new(13,7,13,7)
        $actions.Controls.Add($button)
    }
    $state = [pscustomobject]@{Window=$window;Layout=$layout;Stack=$stack;Scroll=$scroll;Cards=$cards;Title=$title;Heading=$heading;Rows=$Rows;Decisions=$effective;UserDecisions=$Decisions;Next=$next;Back=$back;Report=$report;Duration=$duration;Summary=$summary;Insight=$Insight;Totals=$null}
    $window.Tag = $state
    $window.CancelButton = $close
    $close.Add_Click({param($sender,$eventArgs) $sender.FindForm().Close()})
    $next.Add_Click({param($sender,$eventArgs)
        $view = $sender.FindForm().Tag
        $totals = Measure-ConfirmedAiReview $view.Rows $view.Decisions
        if ($totals.Remaining) { return }
        foreach ($id in $view.Decisions.Keys) { $view.UserDecisions[$id] = $view.Decisions[$id] }
        try { Save-AiReviewDecisions $script:aiReviewHistoryPath $view.Rows $view.Decisions }
        catch { $null = [Windows.Forms.MessageBox]::Show($view.Window,'Could not save your answers to local history. You can still view this summary.','Local history') }
        $view.Totals = $totals
        $view.Scroll.Hide(); $view.Next.Hide()
        $view.Title.Text = 'Focus summary'
        $view.Heading.Text = 'Confirmed focus'
        $focus = [Math]::Round($totals.Focus,1)
        $other = [Math]::Round($totals.Other,1)
        $view.Duration.Text = '{0} min {1:0.#} s' -f [Math]::Floor($focus / 60),($focus % 60)
        $reportText = ('Marked No: {0} min {1:0.#} s' -f [Math]::Floor($other / 60),($other % 60)) +
            "`r`n`r`nBased on your answers and recorded foreground time. Time with no recorded activity is outside this summary."
        if ($view.Insight) { $reportText += "`r`n`r`nAI notes from the original suggestions`r`n"+$view.Insight }
        $view.Summary.Text = $reportText
        $view.Report.Show(); $view.Back.Show()
        $view.Summary.SelectionStart = 0
    })
    $back.Add_Click({param($sender,$eventArgs)
        $view = $sender.FindForm().Tag
        $view.Report.Hide(); $view.Back.Hide()
        $view.Title.Text = 'Confirm focus'
        $view.Scroll.Show(); $view.Next.Show()
        Update-AiConfirmationProgress $view
    })
    Update-AiConfirmationProgress $state
    $window.ResumeLayout($true)
    return $state
}

function Update-AiConfirmationProgress($View) {
    $totals = Measure-ConfirmedAiReview $View.Rows $View.Decisions
    $View.Heading.Text = if ($totals.Remaining) {
        '{0} to decide. You can change any answer.' -f $totals.Remaining
    } else { 'Ready for summary. You can change any answer.' }
    $View.Next.Enabled = $totals.Remaining -eq 0
}
function Show-AiSessionReview($Owner, [object[]]$Rows) {
    if (!$Rows.Count) { return }
    $view = New-AiSessionReviewView $Rows
    $window,$summary,$list,$result,$resultLabel,$close,$send = $view.Window,$view.Summary,$view.List,$view.Result,$view.ResultLabel,$view.Close,$view.Send
    $instructions,$resetRules = $view.Instructions,$view.ResetRules
    $modelPicker = $view.ModelPicker
    $close.Add_Click({ $window.Close() })
    $decisions = @{}
    foreach ($row in $Rows) { if ($row.Decision -cin @('Yes','No')) { $decisions[$row.Id] = $row.Decision } }
    $review = @{Suggestions=@();Insight=''}
    $openConfirmation = {
        $confirmation = New-AiReviewConfirmation $Rows $review.Suggestions $review.Insight $decisions
        try {
            $null = $confirmation.Window.ShowDialog($window)
            if ($confirmation.Totals) {
                $resultLabel.Text = 'Confirmed focus summary'
                $result.Text = Format-ConfirmedReview $confirmation.Totals
                $view.Confirm.Text = 'Review decisions'
            }
        } finally { $confirmation.Window.Dispose() }
    }
    if ($decisions.Count) { $view.Confirm.Text = 'Review saved decisions' }
    $view.Confirm.Add_Click({ & $openConfirmation })
    $pending = @{ Task = $null; Request = $null; Cancel = [Threading.CancellationTokenSource]::new(); Rows = @() }
    $handler = [Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect = $false
    $handler.UseCookies = $false
    $client = [Net.Http.HttpClient]::new($handler)
    $client.Timeout = [TimeSpan]::FromSeconds(75)
    $client.MaxResponseContentBufferSize = 262144
    $poll = [Windows.Forms.Timer]::new()
    $poll.Interval = 120
    $send.Add_Click({
        if ($pending.Task -or !$send.Enabled) { return }
        $pending.Rows = @($list.CheckedIndices | ForEach-Object { $Rows[$_] })
        if (!$pending.Rows.Count -or $pending.Rows.Count -gt 40 -or [string]::IsNullOrWhiteSpace($summary.Text)) {
            $resultLabel.Text = 'Review not sent'
            $result.Text = 'Write a short summary and select between 1 and 40 activities.'
            return
        }
        $profile = $modelPicker.SelectedItem
        $key = Get-ReviewProviderKey $profile
        if (!$key) {
            $resultLabel.Text = 'API key needed'
            $result.Text = 'Add a key for ' + $profile.Provider + ' in Settings > AI settings.'
            return
        }
        $pending.Profile = $profile
        try {
            $secret = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($key)
            try {
                $customProfile = if ($profile.Provider -eq 'Custom') { $profile } else { $null }
                $pending.Request = New-AiReviewRequest ($summary.Text.Trim()) $pending.Rows ([Runtime.InteropServices.Marshal]::PtrToStringBSTR($secret)) ($instructions.Text.Trim()) $profile.Model $customProfile
            } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($secret) }
            $pending.Task = $client.SendAsync($pending.Request, $pending.Cancel.Token)
            $view.Busy = $true
            $send.Enabled = $false; $view.Confirm.Enabled = $false; $summary.ReadOnly = $true; $instructions.ReadOnly = $true; $resetRules.Enabled = $false; $view.Templates.Enabled = $false; $list.Enabled = $false
            $send.Text = 'Sending...'
            $modelPicker.Enabled = $false
            $resultLabel.Text = 'Sending to ' + $profile.Label + '...'
            $resultLabel.ForeColor = [Drawing.Color]::DarkGreen
            $result.Text = 'Waiting for ' + $profile.Provider + '...'
            $poll.Start()
        } catch {
            $resultLabel.Text = 'Review could not be sent'
            $resultLabel.ForeColor = [Drawing.Color]::Firebrick
            $result.Text = 'Could not start the request. Check your key and try again.'
        }
    })
    $poll.Add_Tick({
        if (!$pending.Task -or !$pending.Task.IsCompleted) { return }
        $poll.Stop()
        $reply = $null
        $showDecisions = $false
        try {
            $reply = $pending.Task.GetAwaiter().GetResult()
            $body = $reply.Content.ReadAsStringAsync().GetAwaiter().GetResult()
            if (!$reply.IsSuccessStatusCode) {
                $resultLabel.Text = "Review failed - HTTP $([int]$reply.StatusCode)"
                $resultLabel.ForeColor = [Drawing.Color]::Firebrick
                $result.Text = Get-AiReviewErrorMessage ([int]$reply.StatusCode) $body $pending.Profile.Provider
                $result.SelectionStart = 0; $result.SelectionLength = 0; $result.ScrollToCaret()
                return
            }
            $body = ConvertFrom-AiProviderResponse $body $pending.Profile
            $review.Suggestions = @(Get-AiReviewResults $pending.Rows $body)
            $review.Insight = Get-AiReviewInsight $body
            $resultLabel.Text = 'AI suggestions ready / ' + $pending.Profile.Model
            $resultLabel.ForeColor = [Drawing.Color]::DarkGreen
            $result.Text = 'AI has filled clear answers. Decide the remaining items and change any answer before opening the summary.'
            $view.Confirm.Text = 'Review decisions'
            $showDecisions = $true
        } catch {
            $resultLabel.Text = 'No usable review result'
            $resultLabel.ForeColor = [Drawing.Color]::Firebrick
            $result.Text = 'No usable model result. Check the network or try later. No other model was called.'
        } finally {
            if ($reply) { $reply.Dispose() }
            $pending.Request.Dispose(); $pending.Request = $null; $pending.Task = $null
            $view.Busy = $false
            $view.Confirm.Enabled = $true; $send.Text = 'Send for review'; $modelPicker.Enabled = $true; $summary.ReadOnly = $false; $instructions.ReadOnly = $false; $resetRules.Enabled = $true; $view.Templates.Enabled = $true; $list.Enabled = $true
            Update-AiReviewSendState $view
        }
        if ($showDecisions) { & $openConfirmation }
    })
    $window.ResumeLayout($true)
    try { $null = $window.ShowDialog($Owner) } finally {
        $poll.Stop(); $poll.Dispose()
        $pending.Cancel.Cancel(); $client.Dispose()
        if ($pending.Request) { $pending.Request.Dispose() }
        $pending.Cancel.Dispose(); $window.Dispose()
    }
}

function New-AiHistoryView([object[]]$Sessions) {
    $window = New-ReviewWindow 'FocusRelay - Recent sessions' 510
    $window.ContentPanel.AutoScroll = $false
    $window.MaximizeBox = $true
    $window.BackColor = [Drawing.ColorTranslator]::FromHtml('#F5F5EC')
    $layout = [Windows.Forms.TableLayoutPanel]::new()
    $layout.Dock = 'Fill'; $layout.Padding = [Windows.Forms.Padding]::new(20)
    $layout.ColumnCount=1; $layout.RowCount=4
    $null=$layout.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new([Windows.Forms.SizeType]::Percent,100))
    foreach($type in @('AutoSize','Percent','AutoSize','AutoSize')) {
        $style=[Windows.Forms.RowStyle]::new();$style.SizeType=$type;$null=$layout.RowStyles.Add($style)
    }
    $layout.RowStyles[1].Height=100
    $window.ContentPanel.Controls.Add($layout)
    $header=[Windows.Forms.Label]::new();$header.AutoSize=$true;$header.Dock='Fill'
    $header.Text='Choose sessions to review'
    $header.Font=[Drawing.Font]::new($window.Font.FontFamily,16,[Drawing.FontStyle]::Bold)
    $header.ForeColor=[Drawing.ColorTranslator]::FromHtml('#214333')
    $layout.Controls.Add($header,0,0)
    $scroll=[Windows.Forms.Panel]::new()
    $scroll.AutoScroll=$true
    $scroll.Dock='Fill'
    $layout.Controls.Add($scroll,0,1)
    $cards=[Windows.Forms.TableLayoutPanel]::new()
    $cards.Dock='Top'
    $cards.AutoSize=$true
    $cards.AutoSizeMode='GrowAndShrink'
    $cards.ColumnCount=1
    $null=$cards.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new([Windows.Forms.SizeType]::Percent,100))
    $scroll.Controls.Add($cards)
    foreach($entry in $Sessions) {
        $stamp=try{[DateTimeOffset]::Parse($entry.StartedAt).ToLocalTime().ToString('ddd, MMM d  HH:mm')}catch{'Session'}
        $summary=if($entry.Summary){$entry.Summary}else{'No session context saved yet'}
        $summary=($summary -replace '\s+',' ').Trim()
        $seconds=[Math]::Round(($entry.Rows|Measure-Object Seconds -Sum).Sum)
        $duration = if ($seconds -lt 60) { "$seconds s" } else { '{0} min {1:00} s' -f [Math]::Floor($seconds/60),($seconds%60) }
        $choice=[RelaySessionCard]::new()
        $choice.Checked=$true
        $choice.Tag=$entry
        $choice.SessionDetails = '{0}    /    {1} activities    /    {2}' -f $stamp,$entry.Rows.Count,$duration
        $choice.SessionSummary = $summary
        $choice.Text = $choice.SessionDetails + "`r`n" + $summary
        $choice.AccessibleName = $choice.Text
        $choice.Dock='Top'
        $choice.Padding=[Windows.Forms.Padding]::new(14,6,14,6)
        $choice.Margin=[Windows.Forms.Padding]::new(0,0,6,7)
        $choice.Height=56
        $cards.Controls.Add($choice)
    }
    $note=[Windows.Forms.Label]::new();$note.AutoSize=$true;$note.Dock='Fill'
    $note.Text='Preview up to 40 activities and choose a model for the review.'
    $layout.Controls.Add($note,0,2)
    $actions=[Windows.Forms.FlowLayoutPanel]::new();$actions.Dock='Fill';$actions.AutoSize=$true
    $layout.Controls.Add($actions,0,3)
    $close=[RelayButton]::new();$close.Text='Close';$close.Tone='Quiet'
    $open=[RelayButton]::new();$open.Tone='Primary'
    $forget=[RelayButton]::new();$forget.Text='Forget history';$forget.Tone='Destructive'
    foreach($button in @($open,$close,$forget)){$button.AutoSize=$true;$button.AutoSizeMode='GrowAndShrink';$button.Padding=[Windows.Forms.Padding]::new(12,7,12,7);$actions.Controls.Add($button)}
    foreach($control in $layout.Controls){$control.Margin=[Windows.Forms.Padding]::new(0,0,0,12)}
    $view=[pscustomobject]@{Window=$window;Cards=$cards;Close=$close;Open=$open;Forget=$forget;Note=$note;SelectedSessions=@()}
    $window.Tag=$view;$window.CancelButton=$close
    $updateSelection = {
        param($sender,$eventArgs)
        $history = $sender.FindForm().Tag
        $count = @($history.Cards.Controls | Where-Object Checked).Count
        $history.Open.Text = if ($count -eq 1) {'Preview 1 session'}elseif($count){'Preview '+$count+' sessions'}else{'Preview sessions'}
        $history.Open.Enabled = $count -gt 0
    }
    foreach ($choice in $cards.Controls) { $choice.Add_CheckedChanged($updateSelection) }
    & $updateSelection $window ([EventArgs]::Empty)
    $window.Add_Shown({param($sender,$eventArgs)
        $area=[Windows.Forms.Screen]::FromHandle($sender.Handle).WorkingArea
        $line=$sender.Font.Height
        $sender.MinimumSize=[Drawing.Size]::new([int][Math]::Min($line*34,$area.Width-40),[int][Math]::Min($line*21+$sender.CaptionHeight,$area.Height-40))
    })
    $window.ResumeLayout($true)
    return $view
}

function Show-AiReviewHistory($Owner) {
    try {$sessions=@(Read-AiReviewHistory $script:aiReviewHistoryPath)}
    catch {$null=[Windows.Forms.MessageBox]::Show($Owner,'Could not read local review history. The file was left unchanged.','Local history');return}
    if(!$sessions.Count){$null=[Windows.Forms.MessageBox]::Show($Owner,'No sessions saved yet. Enable AI review before a focus session. The latest 5 sessions are saved locally when stopped or completed.','Recent sessions');return}
    $view=New-AiHistoryView $sessions
    $view.Close.Add_Click({param($sender,$eventArgs) $sender.FindForm().Close()})
    $view.Open.Add_Click({param($sender,$eventArgs)
        $dialog=$sender.FindForm();$view=$dialog.Tag
        $view.SelectedSessions=@($view.Cards.Controls | Where-Object Checked | ForEach-Object Tag)
        if(!$view.SelectedSessions.Count){return}
        $dialog.Close()
    })
    $view.Forget.Add_Click({param($sender,$eventArgs)
        $dialog=$sender.FindForm();$view=$dialog.Tag
        $answer=[Windows.Forms.MessageBox]::Show($dialog,'Forget all saved FocusRelay session metadata and notes on this device? ActivityWatch keeps its own separate records.','Forget review history',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Question)
        if($answer -ne [Windows.Forms.DialogResult]::Yes){return}
        try {
            Write-AiReviewHistory $script:aiReviewHistoryPath @()
            $script:aiReview=New-AiReview
            foreach ($choice in @($view.Cards.Controls)) { $choice.Dispose() }
            $view.SelectedSessions=@();$view.Open.Enabled=$false;$view.Open.Text='Preview sessions'
            $view.Note.Text='FocusRelay review history was cleared on this device.'
        } catch {$view.Note.Text='Could not clear local history. The existing file was left unchanged.'}
    })
    try {$null=$view.Window.ShowDialog($Owner);$selected=@($view.SelectedSessions)}finally{$view.Window.Dispose()}
    if($selected.Count){Show-AiSessionReview $Owner @(Get-AiHistoryRows $selected)}
}
