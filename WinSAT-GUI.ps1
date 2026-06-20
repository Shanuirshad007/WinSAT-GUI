<#
    WinSAT GUI  -  A visual front-end for the Windows System Assessment Tool
    ---------------------------------------------------------------------
    Runs the same assessments as "winsat formal" (and the individual
    cpu / mem / disk / dwm tests) from a graphical interface and shows the
    results as colored bar charts (Windows Experience Index subscores plus
    the underlying performance metrics) rated good / fair / poor.

    Requires administrator rights to run assessments (winsat does).
#>

#region ---- Hide our own console window ---------------------------------------
try {
    $hide = Add-Type -PassThru -Name WinHide -Namespace WG -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("kernel32.dll")] public static extern System.IntPtr GetConsoleWindow();
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr hWnd, int nCmdShow);
'@
    $h = $hide::GetConsoleWindow()
    if ($h -ne [IntPtr]::Zero) { [void]$hide::ShowWindow($h, 0) }   # 0 = SW_HIDE
} catch { }
#endregion

#region ---- Elevation helpers -------------------------------------------------
function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal $id).IsInRole(
        [Security.Principal.WindowsBuiltinRole]::Administrator)
}

function Restart-Elevated {
    $psExe = (Get-Process -Id $PID).Path
    try {
        Start-Process -FilePath $psExe -Verb RunAs -ArgumentList @(
            '-NoProfile','-ExecutionPolicy','Bypass','-WindowStyle','Hidden','-STA','-File', "`"$PSCommandPath`"")
    } catch { return $false }
    return $true
}
#endregion

Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase

#region ---- XAML --------------------------------------------------------------
$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="WinSAT GUI - Windows System Assessment" Height="760" Width="1000"
        WindowStartupLocation="CenterScreen" Background="#FF14161B"
        FontFamily="Segoe UI" MinWidth="860" MinHeight="640">
    <Window.Resources>
        <Style TargetType="Button">
            <Setter Property="Background" Value="#FF2A6DF4"/>
            <Setter Property="Foreground" Value="White"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="14,8"/>
            <Setter Property="Margin" Value="0,0,8,0"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="b" Background="{TemplateBinding Background}"
                                CornerRadius="6" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="b" Property="Opacity" Value="0.85"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="b" Property="Background" Value="#FF3A3F4B"/>
                                <Setter Property="Foreground" Value="#FF8A8F9B"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style x:Key="Ghost" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
            <Setter Property="Background" Value="#FF2B2F3A"/>
        </Style>

        <!-- Clean rounded bar -->
        <Style x:Key="Bar" TargetType="ProgressBar">
            <Setter Property="Height" Value="20"/>
            <Setter Property="Background" Value="#FF1C2230"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ProgressBar">
                        <Grid>
                            <Border Background="{TemplateBinding Background}" CornerRadius="10"/>
                            <Border x:Name="PART_Track"/>
                            <Border x:Name="PART_Indicator" HorizontalAlignment="Left"
                                    CornerRadius="10" Background="{TemplateBinding Foreground}"/>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>

    <Grid Margin="18">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <!-- Header -->
        <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="0,0,0,14">
            <TextBlock Text="&#x1F5A5;" FontSize="26" Foreground="#FF2A6DF4" Margin="0,0,10,0" VerticalAlignment="Center"/>
            <StackPanel>
                <TextBlock Text="Windows System Assessment" FontSize="22" FontWeight="SemiBold" Foreground="White"/>
                <TextBlock x:Name="SubTitle" Text="Windows Experience Index" FontSize="12" Foreground="#FF9AA0AD"/>
            </StackPanel>
        </StackPanel>

        <!-- Score cards -->
        <UniformGrid Grid.Row="1" Rows="1" Columns="6" Margin="0,0,0,14">
            <Border Margin="0,0,8,0" Background="#FF1C2230" CornerRadius="10" Padding="12">
                <StackPanel>
                    <TextBlock Text="BASE SCORE" FontSize="10" Foreground="#FF9AA0AD" FontWeight="SemiBold"/>
                    <TextBlock x:Name="ScoreBase" Text="--" FontSize="34" FontWeight="Bold" Foreground="White"/>
                    <TextBlock Text="Lowest subscore" FontSize="10" Foreground="#FF6B7280"/>
                </StackPanel>
            </Border>
            <Border Margin="0,0,8,0" Background="#FF1C2230" CornerRadius="10" Padding="12">
                <StackPanel>
                    <TextBlock Text="PROCESSOR" FontSize="10" Foreground="#FF9AA0AD" FontWeight="SemiBold"/>
                    <TextBlock x:Name="ScoreCpu" Text="--" FontSize="34" FontWeight="Bold" Foreground="White"/>
                    <TextBlock Text="Calc/sec" FontSize="10" Foreground="#FF6B7280"/>
                </StackPanel>
            </Border>
            <Border Margin="0,0,8,0" Background="#FF1C2230" CornerRadius="10" Padding="12">
                <StackPanel>
                    <TextBlock Text="MEMORY" FontSize="10" Foreground="#FF9AA0AD" FontWeight="SemiBold"/>
                    <TextBlock x:Name="ScoreMem" Text="--" FontSize="34" FontWeight="Bold" Foreground="White"/>
                    <TextBlock Text="RAM (MB/s)" FontSize="10" Foreground="#FF6B7280"/>
                </StackPanel>
            </Border>
            <Border Margin="0,0,8,0" Background="#FF1C2230" CornerRadius="10" Padding="12">
                <StackPanel>
                    <TextBlock Text="GRAPHICS" FontSize="10" Foreground="#FF9AA0AD" FontWeight="SemiBold"/>
                    <TextBlock x:Name="ScoreGfx" Text="--" FontSize="34" FontWeight="Bold" Foreground="White"/>
                    <TextBlock Text="Desktop / Aero" FontSize="10" Foreground="#FF6B7280"/>
                </StackPanel>
            </Border>
            <Border Margin="0,0,8,0" Background="#FF1C2230" CornerRadius="10" Padding="12">
                <StackPanel>
                    <TextBlock Text="GAMING GFX" FontSize="10" Foreground="#FF9AA0AD" FontWeight="SemiBold"/>
                    <TextBlock x:Name="ScoreD3d" Text="--" FontSize="34" FontWeight="Bold" Foreground="White"/>
                    <TextBlock Text="3D / D3D" FontSize="10" Foreground="#FF6B7280"/>
                </StackPanel>
            </Border>
            <Border Background="#FF1C2230" CornerRadius="10" Padding="12">
                <StackPanel>
                    <TextBlock Text="PRIMARY DISK" FontSize="10" Foreground="#FF9AA0AD" FontWeight="SemiBold"/>
                    <TextBlock x:Name="ScoreDisk" Text="--" FontSize="34" FontWeight="Bold" Foreground="White"/>
                    <TextBlock Text="Transfer rate" FontSize="10" Foreground="#FF6B7280"/>
                </StackPanel>
            </Border>
        </UniformGrid>

        <!-- Controls -->
        <WrapPanel Grid.Row="2" Margin="0,0,0,12">
            <Button x:Name="BtnFormal" Content="&#x25B6; Run Formal Assessment"/>
            <Button x:Name="BtnCancel" Content="Cancel" Style="{StaticResource Ghost}" IsEnabled="False"/>
            <Button x:Name="BtnElevate" Content="&#x1F6E1; Restart as Administrator" Style="{StaticResource Ghost}" Visibility="Collapsed"/>
        </WrapPanel>

        <!-- Running banner (graphical progress) -->
        <Border x:Name="Banner" Grid.Row="3" Background="#FF152033" CornerRadius="10"
                Padding="16,12" Margin="0,0,0,12" Visibility="Collapsed">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <StackPanel Grid.Column="0">
                    <TextBlock x:Name="BannerText" Text="Running assessment..." Foreground="White" FontSize="14" FontWeight="SemiBold" Margin="0,0,0,8"/>
                    <ProgressBar x:Name="BannerBar" Height="8" IsIndeterminate="True"
                                 Background="#FF1C2230" Foreground="#FF2A6DF4" BorderThickness="0"/>
                </StackPanel>
                <TextBlock x:Name="BannerElapsed" Grid.Column="1" Text="0:00" Foreground="#FF9AA0AD"
                           FontSize="20" FontWeight="SemiBold" VerticalAlignment="Center" Margin="16,0,0,0"/>
            </Grid>
        </Border>

        <!-- Results (charts) -->
        <Border Grid.Row="4" Background="#FF0E1016" CornerRadius="10" Padding="6">
            <Grid>
                <ScrollViewer x:Name="ResultsScroll" VerticalScrollBarVisibility="Auto" Padding="14,12">
                    <StackPanel x:Name="ResultsPanel"/>
                </ScrollViewer>
                <!-- Optional raw log overlay, hidden by default -->
                <TextBox x:Name="Log" Background="#FF0E1016" Foreground="#FFB8C0CC"
                         FontFamily="Consolas" FontSize="12" BorderThickness="0"
                         IsReadOnly="True" TextWrapping="NoWrap" Visibility="Collapsed"
                         VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto" Padding="12"/>
            </Grid>
        </Border>

        <!-- Status bar -->
        <DockPanel Grid.Row="5" Margin="0,10,0,0" LastChildFill="False">
            <TextBlock x:Name="Status" DockPanel.Dock="Left" Text="Ready." Foreground="#FF9AA0AD" FontSize="12" VerticalAlignment="Center"/>
            <CheckBox x:Name="ChkLog" DockPanel.Dock="Right" Content="Show raw output" Foreground="#FF6B7280"
                      FontSize="12" VerticalAlignment="Center" Margin="16,0,0,0"/>
            <TextBlock x:Name="AdminBadge" DockPanel.Dock="Right" Text="" FontSize="12" VerticalAlignment="Center"/>
        </DockPanel>
    </Grid>
</Window>
'@
#endregion

$reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$win    = [Windows.Markup.XamlReader]::Load($reader)

$ctrl = @{}
foreach ($n in 'SubTitle','ScoreBase','ScoreCpu','ScoreMem','ScoreGfx','ScoreD3d','ScoreDisk',
                'BtnFormal','BtnCancel','BtnElevate',
                'Banner','BannerText','BannerBar','BannerElapsed','ResultsScroll','ResultsPanel','Log',
                'Status','AdminBadge','ChkLog') {
    $ctrl[$n] = $win.FindName($n)
}

$script:isAdmin  = Test-IsAdmin
$script:proc     = $null
$script:outFile  = $null
$script:timer    = $null
$script:startTime = $null
$script:isFormal = $false  # was the last run a full formal assessment?
$script:xmlFile  = $null   # winsat -xml output of the last run (the only data source we trust)
$script:bc       = New-Object Windows.Media.BrushConverter

function To-Brush([string]$hex) { $script:bc.ConvertFromString($hex) }

#region ---- Scoring helpers ---------------------------------------------------
function Get-ScoreBrush([double]$s) {
    if ($s -le 0)   { return '#FF6B7280' }
    if ($s -lt 4.0) { return '#FFE5484D' }   # red    - poor
    if ($s -lt 6.0) { return '#FFE2A03F' }   # amber  - fair
    if ($s -lt 7.5) { return '#FF5BB98C' }   # green  - good
    return '#FF3DD68C'                         # bright - excellent
}
function Get-ScoreRating([double]$s) {
    if ($s -le 0)   { return 'no data' }
    if ($s -lt 4.0) { return 'Poor' }
    if ($s -lt 6.0) { return 'Fair' }
    if ($s -lt 7.5) { return 'Good' }
    return 'Excellent'
}

function Set-Card($block, $value) {
    if ($null -eq $value -or "$value" -eq '') { $block.Text = '--'; $block.Foreground = To-Brush '#FF6B7280'; return }
    $d = 0.0; [void][double]::TryParse([string]$value, [ref]$d)
    $block.Text = ('{0:0.0}' -f $d)
    $block.Foreground = To-Brush (Get-ScoreBrush $d)
}
#endregion

#region ---- UI helpers --------------------------------------------------------
function Set-Status([string]$text) { $ctrl.Status.Text = $text }
function Write-Log([string]$text) { $ctrl.Log.AppendText($text); $ctrl.Log.ScrollToEnd() }

function New-TextBlock($text, $size, $hex, $bold) {
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = $text; $t.FontSize = $size; $t.Foreground = To-Brush $hex
    if ($bold) { $t.FontWeight = 'SemiBold' }
    $t.VerticalAlignment = 'Center'
    return $t
}

function Add-SectionHeader([string]$text) {
    $t = New-TextBlock $text 11 '#FF6B7280' $true
    $t.Margin = '0,14,0,8'
    [void]$ctrl.ResultsPanel.Children.Add($t)
}

# Adds an animated bar row: [ label ][ ===== bar ===== ][ value  rating ]
function Add-BarRow([string]$label, [double]$value, [double]$max, [string]$brushHex, [string]$valueText, [string]$rating) {
    $g = New-Object Windows.Controls.Grid
    $g.Margin = '0,0,0,11'
    foreach ($w in @('200','*','170')) {
        $c = New-Object Windows.Controls.ColumnDefinition
        $c.Width = if ($w -eq '*') { [Windows.GridLength]::new(1,[Windows.GridUnitType]::Star) } else { [Windows.GridLength]::new([double]$w) }
        $g.ColumnDefinitions.Add($c)
    }

    $lbl = New-TextBlock $label 13 '#FFD6DAE2' $false
    [Windows.Controls.Grid]::SetColumn($lbl, 0)
    [void]$g.Children.Add($lbl)

    $bar = New-Object Windows.Controls.ProgressBar
    $bar.Style = $win.FindResource('Bar')
    $bar.Minimum = 0; $bar.Maximum = $max
    $bar.Foreground = To-Brush $brushHex
    $bar.Margin = '0,0,12,0'
    [Windows.Controls.Grid]::SetColumn($bar, 1)
    [void]$g.Children.Add($bar)

    $valPanel = New-Object Windows.Controls.StackPanel
    $valPanel.Orientation = 'Horizontal'
    [Windows.Controls.Grid]::SetColumn($valPanel, 2)
    $vt = New-TextBlock $valueText 13 '#FFFFFFFF' $true
    [void]$valPanel.Children.Add($vt)
    if ($rating) {
        $rt = New-TextBlock "  $rating" 12 $brushHex $true
        [void]$valPanel.Children.Add($rt)
    }
    [void]$g.Children.Add($valPanel)

    [void]$ctrl.ResultsPanel.Children.Add($g)

    # animate fill 0 -> value
    $anim = New-Object Windows.Media.Animation.DoubleAnimation
    $anim.From = 0; $anim.To = $value
    $anim.Duration = [Windows.Duration]([TimeSpan]::FromMilliseconds(650))
    $anim.EasingFunction = (New-Object Windows.Media.Animation.CubicEase -Property @{ EasingMode = 'EaseOut' })
    $bar.BeginAnimation([Windows.Controls.Primitives.RangeBase]::ValueProperty, $anim)
}

function Show-EmptyState([string]$msg) {
    $ctrl.ResultsPanel.Children.Clear()
    $t = New-TextBlock $msg 14 '#FF6B7280' $false
    $t.Margin = '4,30,0,0'; $t.TextWrapping = 'Wrap'
    [void]$ctrl.ResultsPanel.Children.Add($t)
}
#endregion

#region ---- Building the chart from results -----------------------------------
function Reset-Cards {
    foreach ($b in 'ScoreBase','ScoreCpu','ScoreMem','ScoreGfx','ScoreD3d','ScoreDisk') {
        $ctrl[$b].Text = '--'; $ctrl[$b].Foreground = To-Brush '#FF6B7280'
    }
}

# Colour a raw-throughput bar by how full it is (longer = greener = faster)
function Get-FillBrush([double]$frac) {
    if ($frac -ge 0.66) { return '#FF3DD68C' }
    if ($frac -ge 0.40) { return '#FF5BB98C' }
    if ($frac -ge 0.20) { return '#FFE2A03F' }
    return '#FFE5484D'
}

# Read a numeric value from an XML node (string or element); $null if missing/blank
function Read-Num($v) {
    if ($null -eq $v) { return $null }
    $t = $null
    if ($v -is [string]) {
        $t = $v
    } else {
        try { $t = [string]$v.'#text' } catch { }
        if (-not $t) { try { $t = [string]$v.InnerText } catch { } }
        if (-not $t) { $t = [string]$v }
    }
    if (-not $t) { return $null }
    $d = 0.0
    if ([double]::TryParse($t.Trim(), [ref]$d)) { return $d }
    return $null
}

function Add-MetricBar([string]$label, $value, [double]$max, [string]$unit) {
    $v = Read-Num $value
    if ($null -eq $v) { return $false }
    $frac = if ($max -gt 0) { [math]::Min(1.0, $v / $max) } else { 0 }
    $fmt  = if ($unit -eq 'fps') { '{0:N0} fps' } else { "{0:N0} $unit" }
    Add-BarRow $label $v $max (Get-FillBrush $frac) ($fmt -f $v) ''
    return $true
}

function Add-Legend {
    $leg = New-Object Windows.Controls.StackPanel
    $leg.Orientation = 'Horizontal'; $leg.Margin = '0,16,0,0'
    foreach ($p in @(@{c='#FFE5484D';t='Poor / slow'},@{c='#FFE2A03F';t='Fair'},@{c='#FF5BB98C';t='Good'},@{c='#FF3DD68C';t='Excellent / fast'})) {
        $dot = New-Object Windows.Controls.Border
        $dot.Width=12; $dot.Height=12; $dot.CornerRadius=[Windows.CornerRadius]::new(6)
        $dot.Background = To-Brush $p.c; $dot.Margin='0,0,6,0'; $dot.VerticalAlignment='Center'
        [void]$leg.Children.Add($dot)
        $lt = New-TextBlock $p.t 11 '#FF9AA0AD' $false; $lt.Margin='0,0,18,0'
        [void]$leg.Children.Add($lt)
    }
    [void]$ctrl.ResultsPanel.Children.Add($leg)
}

# Parse a winsat XML file (its own fresh output) and draw charts. Returns $true if anything was drawn.
function Show-Results([string]$xmlPath, [bool]$isFormal) {
    Reset-Cards
    $ctrl.ResultsPanel.Children.Clear()

    $x = $null
    try { if (Test-Path $xmlPath) { [xml]$x = Get-Content -LiteralPath $xmlPath -Raw } } catch { }
    if (-not $x -or -not $x.WinSAT) {
        Show-EmptyState "The assessment finished but produced no readable results. Tick `"Show raw output`" (bottom right) to see what winsat reported."
        return $false
    }

    $spr  = $x.WinSAT.WinSPR
    $m    = $x.WinSAT.Metrics
    $drew = $false

    # --- Windows Experience Index subscores (only a formal run computes these) ---
    if ($isFormal -and $spr -and (Read-Num $spr.SystemScore)) {
        Set-Card $ctrl.ScoreBase $spr.SystemScore
        Set-Card $ctrl.ScoreCpu  $spr.CpuScore
        Set-Card $ctrl.ScoreMem  $spr.MemoryScore
        Set-Card $ctrl.ScoreGfx  $spr.GraphicsScore
        Set-Card $ctrl.ScoreD3d  $spr.GamingScore
        Set-Card $ctrl.ScoreDisk $spr.DiskScore

        Add-SectionHeader "WINDOWS EXPERIENCE INDEX   (scale 1.0 - 9.9   |   higher is better)"
        $subs = @(
            @{ n='Base score';      v=(Read-Num $spr.SystemScore) },
            @{ n='Processor';       v=(Read-Num $spr.CpuScore) },
            @{ n='Memory (RAM)';    v=(Read-Num $spr.MemoryScore) },
            @{ n='Graphics';        v=(Read-Num $spr.GraphicsScore) },
            @{ n='Gaming graphics'; v=(Read-Num $spr.GamingScore) },
            @{ n='Primary disk';    v=(Read-Num $spr.DiskScore) }
        )
        foreach ($s in $subs) {
            if ($null -eq $s.v) { continue }
            Add-BarRow $s.n $s.v 9.9 (Get-ScoreBrush $s.v) ('{0:0.0}' -f $s.v) (Get-ScoreRating $s.v)
            $drew = $true
        }
    }

    # --- Underlying performance metrics (whatever this run measured) ---
    if ($m) {
        $rows = @()
        if ($m.CPUMetrics) {
            $rows += ,@('CPU compression',     $m.CPUMetrics.CompressionMetric, 2000,  'MB/s')
            $rows += ,@('CPU encryption',      $m.CPUMetrics.EncryptionMetric,  8000,  'MB/s')
        }
        if ($m.MemoryMetrics) {
            $rows += ,@('Memory bandwidth',    $m.MemoryMetrics.Bandwidth,      30000, 'MB/s')
        }
        if ($m.GraphicsMetrics) {
            $rows += ,@('Desktop graphics',    $m.GraphicsMetrics.DWMFps,            200,  'fps')
            $rows += ,@('Video mem bandwidth', $m.GraphicsMetrics.VideoMemBandwidth, 6000, 'MB/s')
        }
        $diskRows = @()
        if ($m.DiskMetrics) {
            $tputs = @($m.DiskMetrics.AvgThroughput)
            if ($tputs.Count -ge 1) { $diskRows += ,@('Disk sequential read', $tputs[0], 1200, 'MB/s') }
            if ($tputs.Count -ge 2) { $diskRows += ,@('Disk random read',     $tputs[1], 600,  'MB/s') }
        }

        $all = @($rows) + @($diskRows)
        $shown = @($all | Where-Object { $null -ne (Read-Num $_[1]) })
        if ($shown.Count -gt 0) {
            Add-SectionHeader "PERFORMANCE METRICS   (measured throughput   |   longer bar is faster)"
            foreach ($r in $shown) { [void](Add-MetricBar $r[0] $r[1] $r[2] $r[3]); $drew = $true }
        }
    }

    if ($drew) {
        Add-Legend
        $src = New-TextBlock ("Source: " + (Split-Path $xmlPath -Leaf)) 10 '#FF4B5160' $false
        $src.Margin = '0,10,0,0'
        [void]$ctrl.ResultsPanel.Children.Add($src)
        $ctrl.SubTitle.Text = if ($isFormal) { 'Windows Experience Index  -  fresh formal assessment' }
                              else { 'Performance metrics  -  fresh single-component run' }
    } else {
        Show-EmptyState "The assessment finished but produced no readable results. Tick `"Show raw output`" (bottom right) to see what winsat reported."
    }
    return $drew
}
#endregion

#region ---- Running winsat ----------------------------------------------------
function Set-Running([bool]$running) {
    $ctrl.BtnFormal.IsEnabled = (-not $running) -and $script:isAdmin
    $ctrl.BtnCancel.IsEnabled = $running
    $ctrl.Banner.Visibility = if ($running) { 'Visible' } else { 'Collapsed' }
}

function Start-WinSAT([string]$friendly) {
    if (-not $script:isAdmin) {
        Set-Status 'Administrator rights required - click "Restart as Administrator".'
        return
    }
    if ($script:proc -and -not $script:proc.HasExited) { return }

    $base = @('formal','-restart')
    $script:isFormal = $true

    # Capture this run's own results to a private file - the ONLY data we display,
    # so cached/previous results can never leak in.
    $script:xmlFile = [IO.Path]::Combine([IO.Path]::GetTempPath(), "winsat_$PID.xml")
    Remove-Item -LiteralPath $script:xmlFile -ErrorAction SilentlyContinue
    $argList = $base + @('-xml', $script:xmlFile)

    $script:outFile = [IO.Path]::Combine([IO.Path]::GetTempPath(), "winsat_$PID.log")
    Set-Content -LiteralPath $script:outFile -Value '' -Encoding ASCII
    $ctrl.Log.Clear()
    Write-Log "> winsat $($argList -join ' ')   ($friendly)`r`n"

    $ctrl.BannerText.Text = "Running $friendly ..."
    $ctrl.BannerElapsed.Text = '0:00'
    Set-Status 'Assessment in progress. This can take a minute or two - please wait.'
    Set-Running $true
    $script:startTime = Get-Date

    try {
        $script:proc = Start-Process -FilePath "$env:windir\System32\winsat.exe" `
            -ArgumentList $argList -WindowStyle Hidden -PassThru `
            -RedirectStandardOutput $script:outFile `
            -RedirectStandardError  "$($script:outFile).err"
    } catch {
        Write-Log "ERROR: $($_.Exception.Message)`r`n"
        Set-Status 'Failed to start winsat.'
        Set-Running $false
        return
    }

    $script:lastLen = 0
    $script:timer = New-Object System.Windows.Threading.DispatcherTimer
    $script:timer.Interval = [TimeSpan]::FromMilliseconds(400)
    $script:timer.Add_Tick({
        # elapsed clock
        $el = (Get-Date) - $script:startTime
        $ctrl.BannerElapsed.Text = ('{0}:{1:00}' -f [int]$el.TotalMinutes, $el.Seconds)

        # stream output to hidden log + surface current phase in banner
        try {
            if (Test-Path $script:outFile) {
                $raw = [IO.File]::ReadAllText($script:outFile)
                if ($raw.Length -gt $script:lastLen) {
                    $chunk = $raw.Substring($script:lastLen)
                    $script:lastLen = $raw.Length
                    Write-Log $chunk
                    $line = ($chunk -split "`r?`n" | Where-Object { $_ -match '\S' } | Select-Object -Last 1)
                    if ($line) { $ctrl.BannerText.Text = $line.Trim() }
                }
            }
        } catch { }

        if ($script:proc.HasExited) {
            $script:timer.Stop()
            $errFile = "$($script:outFile).err"
            if ((Test-Path $errFile) -and (Get-Item $errFile).Length -gt 0) {
                Write-Log "`r`n[stderr] $(Get-Content $errFile -Raw)`r`n"
            }
            $code = $script:proc.ExitCode
            $elapsed = $ctrl.BannerElapsed.Text
            Set-Running $false
            Write-Log "`r`n> winsat finished in $elapsed (exit code $code)`r`n"

            try {
                # Prefer this run's own -xml output; fall back to the freshly written DataStore file.
                $path = $script:xmlFile
                if (-not (Test-Path $path) -or (Get-Item $path).Length -eq 0) {
                    $latest = Get-ChildItem "$env:windir\Performance\WinSAT\DataStore\*.WinSAT.xml" -ErrorAction SilentlyContinue |
                                Sort-Object LastWriteTime -Descending | Select-Object -First 1
                    if ($latest) { $path = $latest.FullName }
                }

                # Render whenever we got readable data, even if winsat returned a non-zero
                # code (it often does while still producing complete results).
                $ok = Show-Results $path $script:isFormal
                if ($ok) {
                    Set-Status "Done in $elapsed. Showing fresh results."
                } elseif ($code -ne 0) {
                    Show-EmptyState "winsat exited with code $code and produced no readable results. Tick `"Show raw output`" (bottom right) for details."
                    Set-Status "winsat exited with code $code."
                } else {
                    Set-Status "Done in $elapsed, but no readable results - see raw output."
                }
            } catch {
                Write-Log "`r`nDISPLAY ERROR: $($_.Exception.Message)`r`n$($_.ScriptStackTrace)`r`n"
                Show-EmptyState "Could not display results: $($_.Exception.Message)  -  tick `"Show raw output`" (bottom right) for details."
                Set-Status 'Error displaying results.'
            }
            $script:proc = $null
        }
    })
    $script:timer.Start()
}

function Stop-WinSAT {
    if ($script:proc -and -not $script:proc.HasExited) {
        try { $script:proc.Kill() } catch { }
        Set-Status 'Cancelled.'
    }
    if ($script:timer) { $script:timer.Stop() }
    Set-Running $false
}
#endregion

#region ---- Events ------------------------------------------------------------
$ctrl.BtnFormal.Add_Click({ Start-WinSAT 'Formal Assessment' })
$ctrl.BtnCancel.Add_Click({ Stop-WinSAT })
$ctrl.BtnElevate.Add_Click({ if (Restart-Elevated) { $win.Close() } else { Set-Status 'Elevation cancelled.' } })

$ctrl.ChkLog.Add_Checked({   $ctrl.Log.Visibility='Visible';   $ctrl.ResultsScroll.Visibility='Collapsed' })
$ctrl.ChkLog.Add_Unchecked({ $ctrl.Log.Visibility='Collapsed'; $ctrl.ResultsScroll.Visibility='Visible' })

$win.Add_Closed({
    if ($script:proc -and -not $script:proc.HasExited) { try { $script:proc.Kill() } catch {} }
    if ($script:timer) { $script:timer.Stop() }
})
#endregion

# ---- Initial state -----------------------------------------------------------
if ($script:isAdmin) {
    $ctrl.AdminBadge.Text = "[Administrator]"
    $ctrl.AdminBadge.Foreground = To-Brush '#FF3DD68C'
    Set-Status 'Ready. Click "Run Formal Assessment" to benchmark this PC.'
} else {
    $ctrl.AdminBadge.Text = "[Not elevated - assessments disabled]"
    $ctrl.AdminBadge.Foreground = To-Brush '#FFE2A03F'
    $ctrl.BtnElevate.Visibility = 'Visible'
    Set-Running $false
    Set-Status 'Run as Administrator to start an assessment.'
}

# Start empty - cards blank, no charts. Results appear only after a fresh run.
$ctrl.SubTitle.Text = 'Windows Experience Index  -  run an assessment to see results'
Show-EmptyState "No results yet. Click `"Run Formal Assessment`" to benchmark this PC - your fresh scores will appear here as charts."
[void]$win.ShowDialog()
