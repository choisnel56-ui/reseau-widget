# Widget de bureau : trafic réseau en direct (débit, graphique 60 s, latence, applications connectées).
# Toujours au premier plan, déplaçable. Clic droit : unités, carte réseau, premier plan, Sonde Réseau, quitter.
param([string]$Snapshot)   # -Snapshot fichier.png : capture d'écran du widget après 45 s puis fermeture (test)
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$cfgDir  = Join-Path $env:APPDATA 'ReseauWidget'
$cfgFile = Join-Path $cfgDir 'settings.json'
$cfg = [pscustomobject]@{ unit = 'bits'; nic = ''; left = -1; top = -1; topmost = $true; width = 0 }
if (Test-Path $cfgFile) { try { $s = Get-Content $cfgFile -Raw | ConvertFrom-Json; foreach ($p in $s.PSObject.Properties) { $cfg.$($p.Name) = $p.Value } } catch {} }
function Save-Cfg { try { if (-not (Test-Path $cfgDir)) { New-Item -ItemType Directory $cfgDir | Out-Null }; $cfg | ConvertTo-Json | Set-Content $cfgFile -Encoding UTF8 } catch {} }
function Log($m) { try { if (-not (Test-Path $cfgDir)) { New-Item -ItemType Directory $cfgDir | Out-Null }; Add-Content (Join-Path $cfgDir 'error.log') "$(Get-Date -Format s) $m" } catch {} }

$sondeBat = Join-Path (Split-Path $PSScriptRoot -Parent) 'SondeReseau\Lancer Sonde.bat'

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        Title="Réseau" Width="280" Height="211" WindowStyle="None" AllowsTransparency="True"
        Background="Transparent" ResizeMode="NoResize" ShowInTaskbar="False" Topmost="True">
  <Border CornerRadius="6" Background="#B80C0A0B" BorderBrush="#99E3242B" BorderThickness="1" Padding="14,10,14,10" Margin="8">
    <Border.Effect><DropShadowEffect BlurRadius="18" ShadowDepth="0" Opacity="0.55" Color="#E3242B"/></Border.Effect>
    <Border.ContextMenu>
      <ContextMenu>
        <MenuItem Name="mBits" Header="Unité : Mbit/s" IsCheckable="True"/>
        <MenuItem Name="mBytes" Header="Unité : Mo/s" IsCheckable="True"/>
        <MenuItem Name="mNic" Header="Carte réseau"/>
        <Separator/>
        <MenuItem Name="mSonde" Header="Ouvrir Sonde Réseau (analyse détaillée)"/>
        <MenuItem Name="mTop" Header="Toujours au premier plan" IsCheckable="True"/>
        <Separator/>
        <MenuItem Name="mMin" Header="Réduire"/>
        <MenuItem Name="mQuit" Header="Quitter"/>
      </ContextMenu>
    </Border.ContextMenu>
    <Grid>
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>
      <DockPanel>
        <Ellipse Name="dot" Width="9" Height="9" Fill="#3FD17F" Margin="0,0,8,0" VerticalAlignment="Center"/>
        <TextBlock Text="RÉSEAU" Foreground="#E3242B" FontFamily="Bahnschrift" FontStretch="SemiCondensed" FontWeight="SemiBold" FontSize="14" VerticalAlignment="Center"><TextBlock.Effect><DropShadowEffect BlurRadius="10" ShadowDepth="0" Opacity="0.9" Color="#E3242B"/></TextBlock.Effect></TextBlock>
        <TextBlock Name="bMin" DockPanel.Dock="Right" Text="&#xE921;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="11" Foreground="#9A8E90" Background="Transparent"
                   Cursor="Hand" ToolTip="Réduire" Padding="8,3,0,3" VerticalAlignment="Center"/>
        <TextBlock Name="tPing" DockPanel.Dock="Right" Text="— ms" Foreground="#9A8E90" FontFamily="Segoe UI Semibold" FontSize="12" VerticalAlignment="Center" HorizontalAlignment="Right"/>
        <TextBlock Name="tNic" Text="" Foreground="#7A6E70" FontFamily="Segoe UI" FontSize="11" Margin="8,0,8,0" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
      </DockPanel>
      <Grid Grid.Row="1" Margin="0,4,0,0">
        <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
        <StackPanel>
          <TextBlock Text="↓ RÉCEPTION" Foreground="#E3242B" FontFamily="Bahnschrift" FontStretch="SemiCondensed" FontWeight="SemiBold" FontSize="10.5"/>
          <TextBlock Name="tDown" Text="0" Foreground="#F3EDED" FontFamily="Bahnschrift" FontStretch="SemiCondensed" FontWeight="SemiBold" FontSize="26"/>
        </StackPanel>
        <StackPanel Grid.Column="1">
          <TextBlock Text="↑ ENVOI" Foreground="#FFB347" FontFamily="Bahnschrift" FontStretch="SemiCondensed" FontWeight="SemiBold" FontSize="10.5"/>
          <TextBlock Name="tUp" Text="0" Foreground="#F3EDED" FontFamily="Bahnschrift" FontStretch="SemiCondensed" FontWeight="SemiBold" FontSize="26"/>
        </StackPanel>
      </Grid>
      <Canvas Grid.Row="2" Name="cv" Margin="0,6,0,4" ClipToBounds="True">
        <Polygon Name="aDown" Fill="#33E3242B"/>
        <Polyline Name="lDown" Stroke="#E3242B" StrokeThickness="1.6" StrokeLineJoin="Round"/>
        <Polyline Name="lUp" Stroke="#FFB347" StrokeThickness="1.4" StrokeLineJoin="Round"/>
        <TextBlock Name="tPeak" Foreground="#7A6E70" FontFamily="Segoe UI" FontSize="10" Canvas.Right="0" Canvas.Top="0"/>
      </Canvas>
      <TextBlock Grid.Row="3" Name="tApps" Text="Analyse des connexions…" Foreground="#9A8E90" FontFamily="Segoe UI" FontSize="11" TextTrimming="CharacterEllipsis"/>
    </Grid>
  </Border>
</Window>
'@
$win = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))

# Icône et identité propres : bouton à part dans la barre des tâches (pas sous PowerShell)
try {
  Add-Type -Namespace RexWidget -Name AppId -MemberDefinition '[DllImport("shell32.dll")] public static extern int SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string id);'
  [void][RexWidget.AppId]::SetCurrentProcessExplicitAppUserModelID('RexWidgets.Reseau')
} catch {}
$iconPath = Join-Path $PSScriptRoot 'icon.ico'
if (Test-Path $iconPath) { try { $win.Icon = [Windows.Media.Imaging.BitmapFrame]::Create([Uri]$iconPath) } catch {} }
$n = @{}
'mBits','mBytes','mNic','mSonde','mTop','mQuit','dot','tPing','tNic','tDown','tUp','cv','aDown','lDown','lUp','tPeak','tApps' | ForEach-Object { $n[$_] = $win.FindName($_) }
$fr = [Globalization.CultureInfo]::GetCultureInfo('fr-FR')

# ---------------- carte réseau ----------------
function Get-Nics {
  [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces() | Where-Object {
    $_.OperationalStatus -eq 'Up' -and $_.NetworkInterfaceType -ne 'Loopback' -and $_.NetworkInterfaceType -ne 'Tunnel'
  }
}
function Select-Nic {
  $all = @(Get-Nics)
  if ($cfg.nic) { $m = $all | Where-Object { $_.Name -eq $cfg.nic } | Select-Object -First 1; if ($m) { return $m } }
  # Auto : la carte qui a une passerelle par défaut (accès Internet), sinon la plus active
  $gw = $all | Where-Object { $_.GetIPProperties().GatewayAddresses | Where-Object { $_.Address.ToString() -ne '0.0.0.0' -and $_.Address.AddressFamily -eq 'InterNetwork' } }
  if ($gw) { return ($gw | Sort-Object { $_.GetIPStatistics().BytesReceived } -Descending | Select-Object -First 1) }
  $all | Sort-Object { $_.GetIPStatistics().BytesReceived } -Descending | Select-Object -First 1
}
$script:nic = $null; $script:lastRx = 0; $script:lastTx = 0
$script:sw = [Diagnostics.Stopwatch]::StartNew()
$script:hist = New-Object 'System.Collections.Generic.List[double[]]'

function Use-Nic {
  $script:nic = Select-Nic
  $script:lastRx = 0; $script:lastTx = 0
  if ($script:nic) {
    $n.tNic.Text = $script:nic.Name
    $win.ToolTip = "$($script:nic.Name) — $($script:nic.Description)"
  } else { $n.tNic.Text = 'aucune carte active' }
}

function Fmt-Rate([double]$bytesPerSec) {
  if ($cfg.unit -eq 'bytes') {
    if ($bytesPerSec -ge 1MB) { return ($bytesPerSec / 1MB).ToString('0.0', $fr) + ' Mo/s' }
    return ($bytesPerSec / 1KB).ToString('0', $fr) + ' Ko/s'
  }
  $mbit = $bytesPerSec * 8 / 1e6
  if ($mbit -ge 100) { return $mbit.ToString('0', $fr) + ' Mb/s' }
  if ($mbit -ge 1) { return $mbit.ToString('0.0', $fr) + ' Mb/s' }
  return ($bytesPerSec * 8 / 1e3).ToString('0', $fr) + ' kb/s'
}

function Sample {
  try {
    if (-not $script:nic -or $script:nic.OperationalStatus -ne 'Up') { Use-Nic }
    if (-not $script:nic) { $n.dot.Fill = '#FF6B5E'; return }
    $st = $script:nic.GetIPStatistics()
    $rx = $st.BytesReceived; $tx = $st.BytesSent
    $dt = $script:sw.Elapsed.TotalSeconds; $script:sw.Restart()
    if ($script:lastRx -gt 0 -and $dt -gt 0.2 -and $rx -ge $script:lastRx -and $tx -ge $script:lastTx) {
      $d = ($rx - $script:lastRx) / $dt; $u = ($tx - $script:lastTx) / $dt
      $script:hist.Add([double[]]@($d, $u))
      while ($script:hist.Count -gt 60) { $script:hist.RemoveAt(0) }
      $n.tDown.Text = Fmt-Rate $d
      $n.tUp.Text = Fmt-Rate $u
      Draw-Chart
    }
    $script:lastRx = $rx; $script:lastTx = $tx
  } catch { Log "Sample: $($_.Exception.Message)" }
}

function Draw-Chart {
  $c = $n.cv; $W = $c.ActualWidth; $H = $c.ActualHeight
  $cnt = $script:hist.Count
  if ($cnt -lt 2 -or $W -le 0 -or $H -le 0) { return }
  $mx = 1024.0
  foreach ($s in $script:hist) { if ($s[0] -gt $mx) { $mx = $s[0] }; if ($s[1] -gt $mx) { $mx = $s[1] } }
  $pd = New-Object Windows.Media.PointCollection; $pu = New-Object Windows.Media.PointCollection
  $x0 = $W * (60 - $cnt) / 59
  for ($i = 0; $i -lt $cnt; $i++) {
    $x = $x0 + $i * $W / 59
    $pd.Add((New-Object Windows.Point $x, (2 + (1 - $script:hist[$i][0] / $mx) * ($H - 4))))
    $pu.Add((New-Object Windows.Point $x, (2 + (1 - $script:hist[$i][1] / $mx) * ($H - 4))))
  }
  $n.lDown.Points = $pd; $n.lUp.Points = $pu
  $a = $pd.Clone(); $a.Add((New-Object Windows.Point $W, $H)); $a.Add((New-Object Windows.Point $x0, $H))
  $n.aDown.Points = $a
  $n.tPeak.Text = 'max ' + (Fmt-Rate $mx)
}

# ---------------- latence (connexion TCP vers Cloudflare, comme Moniteur PC) ----------------
function Measure-Ping {
  $best = $null
  for ($i = 0; $i -lt 2; $i++) {
    $sock = New-Object Net.Sockets.Socket ([Net.Sockets.AddressFamily]::InterNetwork), ([Net.Sockets.SocketType]::Stream), ([Net.Sockets.ProtocolType]::Tcp)
    try {
      $t = [Diagnostics.Stopwatch]::StartNew()
      $ar = $sock.BeginConnect('1.1.1.1', 443, $null, $null)
      if ($ar.AsyncWaitHandle.WaitOne(800) -and $sock.Connected) {
        $ms = $t.ElapsedMilliseconds
        if ($null -eq $best -or $ms -lt $best) { $best = $ms }
      }
    } catch {} finally { $sock.Close() }
  }
  if ($null -eq $best) {
    $n.tPing.Text = 'hors ligne'; $n.tPing.Foreground = '#FF6B5E'; $n.dot.Fill = '#FF6B5E'
  } else {
    $n.tPing.Text = "$best ms"
    $col = if ($best -lt 40) { '#3FD17F' } elseif ($best -lt 100) { '#F7C948' } else { '#FF6B5E' }
    $n.tPing.Foreground = $col; $n.dot.Fill = $col
  }
}

# ---------------- applications connectées ----------------
$script:pname = @{}
function Update-Apps {
  try {
    $conns = @(Get-NetTCPConnection -State Established -ErrorAction Stop | Where-Object {
      $_.RemoteAddress -notin '127.0.0.1', '::1' -and $_.OwningProcess -gt 0 })
    $groups = $conns | Group-Object OwningProcess | ForEach-Object {
      $procId = [int]$_.Name
      if (-not $script:pname.ContainsKey($procId)) {
        $p = Get-Process -Id $procId -ErrorAction SilentlyContinue
        $script:pname[$procId] = if ($p) { $p.ProcessName } else { "pid $procId" }
      }
      [pscustomobject]@{ Name = $script:pname[$procId]; Count = $_.Count }
    } | Group-Object Name | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Count = ($_.Group | Measure-Object Count -Sum).Sum } } |
      Sort-Object Count -Descending
    $top = @($groups | Select-Object -First 3 | ForEach-Object { "$($_.Name) $($_.Count)" })
    $n.tApps.Text = "$($conns.Count) connexions" + $(if ($top) { ' · ' + ($top -join ' · ') } else { '' })
    $n.tApps.ToolTip = ($groups | Select-Object -First 12 | ForEach-Object { "$($_.Name) : $($_.Count) connexion(s)" }) -join "`n"
    if ($script:pname.Count -gt 500) { $script:pname.Clear() }
  } catch { $n.tApps.Text = 'Connexions indisponibles'; Log "Apps: $($_.Exception.Message)" }
}

# ---------------- menu ----------------
function Set-Unit($u) { $cfg.unit = $u; $n.mBits.IsChecked = ($u -eq 'bits'); $n.mBytes.IsChecked = ($u -eq 'bytes'); Save-Cfg; Draw-Chart }
function Build-NicMenu {
  $n.mNic.Items.Clear()
  $auto = New-Object Windows.Controls.MenuItem
  $auto.Header = 'Automatique (accès Internet)'; $auto.IsCheckable = $true; $auto.IsChecked = (-not $cfg.nic)
  $auto.Add_Click({ $cfg.nic = ''; Save-Cfg; $script:hist.Clear(); Use-Nic })
  [void]$n.mNic.Items.Add($auto)
  [void]$n.mNic.Items.Add((New-Object Windows.Controls.Separator))
  foreach ($x in Get-Nics) {
    $mi = New-Object Windows.Controls.MenuItem
    $mi.Header = "$($x.Name)  ($($x.Description))"; $mi.Tag = $x.Name; $mi.IsCheckable = $true; $mi.IsChecked = ($cfg.nic -eq $x.Name)
    $mi.Add_Click({ param($s) $cfg.nic = $s.Tag; Save-Cfg; $script:hist.Clear(); Use-Nic })
    [void]$n.mNic.Items.Add($mi)
  }
}

$wa = [Windows.SystemParameters]::WorkArea
# Dernière position, sur n'importe quel écran (bureau virtuel complet), sinon position par défaut
$vl = [Windows.SystemParameters]::VirtualScreenLeft; $vt = [Windows.SystemParameters]::VirtualScreenTop
$vw = [Windows.SystemParameters]::VirtualScreenWidth; $vh = [Windows.SystemParameters]::VirtualScreenHeight
if (($cfg.left -ne -1 -or $cfg.top -ne -1) -and $cfg.left -gt $vl - 100 -and $cfg.left -lt $vl + $vw - 40 -and $cfg.top -gt $vt - 50 -and $cfg.top -lt $vt + $vh - 40) { $win.Left = $cfg.left; $win.Top = $cfg.top }
else { $win.Left = $wa.Right - 310; $win.Top = $wa.Top + 190 }   # sous le widget Bitcoin par défaut
$win.Topmost = [bool]$cfg.topmost
$n.mTop.IsChecked = [bool]$cfg.topmost
Set-Unit $cfg.unit
$n.mSonde.IsEnabled = Test-Path $sondeBat

$win.Add_MouseLeftButtonDown({ try { $win.DragMove() } catch {}; $cfg.left = $win.Left; $cfg.top = $win.Top; Save-Cfg })
$n.mNic.Parent.Add_Opened({ Build-NicMenu })
$n.cv.Add_SizeChanged({ Draw-Chart })
$n.mBits.Add_Click({ Set-Unit 'bits' })
$n.mBytes.Add_Click({ Set-Unit 'bytes' })
$n.mTop.Add_Click({ $cfg.topmost = $n.mTop.IsChecked; $win.Topmost = $cfg.topmost; Save-Cfg })
$n.mSonde.Add_Click({ Start-Process -FilePath $sondeBat -WorkingDirectory (Split-Path $sondeBat) })
$n.mQuit.Add_Click({ $win.Close() })
# Enregistre la position à la fermeture (quelle que soit la façon de fermer)
$win.Add_Closing({ if ($win.WindowState -eq 'Normal') { $cfg.left = $win.Left; $cfg.top = $win.Top } else { $cfg.left = $win.RestoreBounds.Left; $cfg.top = $win.RestoreBounds.Top }; Save-Cfg })

# Largeur réglable : tirer le bord droit du widget (le texte garde sa taille)
$wMin = 250; $wMax = 480
if ([double]$cfg.width -ge $wMin -and [double]$cfg.width -le $wMax) { $win.Width = [double]$cfg.width }
$grip = [Windows.Markup.XamlReader]::Parse(@'
<Thumb xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="8" HorizontalAlignment="Right" Margin="0,14,4,14" Cursor="SizeWE">
  <Thumb.Template><ControlTemplate TargetType="Thumb"><Border Background="#01000000"/></ControlTemplate></Thumb.Template>
</Thumb>
'@)
$root = $win.Content; $win.Content = $null
$wrap = New-Object Windows.Controls.Grid
[void]$wrap.Children.Add($root); [void]$wrap.Children.Add($grip)
$win.Content = $wrap
$grip.Add_DragDelta({ param($s, $e) $win.Width = [math]::Min($wMax, [math]::Max($wMin, $win.Width + $e.HorizontalChange)) })
$grip.Add_DragCompleted({ $cfg.width = [math]::Round($win.Width); Save-Cfg })

# Réduire : bouton dans la barre des tâches seulement pendant que le widget est réduit
function Minimize-Widget { $win.ShowInTaskbar = $true; $win.WindowState = 'Minimized' }
$win.Add_StateChanged({ $win.ShowInTaskbar = ($win.WindowState -eq 'Minimized') })
$win.FindName('bMin').Add_MouseLeftButtonDown({ param($s, $e) $e.Handled = $true; Minimize-Widget })
$win.FindName('mMin').Add_Click({ Minimize-Widget })

$script:tick = 0
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromSeconds(1)
$timer.Add_Tick({
  $script:tick++
  Sample
  if ($script:tick % 5 -eq 1) { Measure-Ping }
  if ($script:tick % 4 -eq 2) { Update-Apps }
})
$win.Add_ContentRendered({ Use-Nic; Sample; Measure-Ping; Update-Apps; $timer.Start() })

if ($Snapshot) {
  $snap = New-Object Windows.Threading.DispatcherTimer
  $snap.Interval = [TimeSpan]::FromSeconds(45)
  $snap.Add_Tick({
    $snap.Stop()
    $root.Background = (New-Object Windows.Media.BrushConverter).ConvertFromString('#FF0C0A0B'); $win.UpdateLayout()   # fond opaque pour l'image (le widget est translucide)
    $el = $win.Content
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]($el.ActualWidth * 2)), ([int]($el.ActualHeight * 2)), 192, 192, ([Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($el)
    $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
    $fs = [IO.File]::Create($Snapshot); $enc.Save($fs); $fs.Close()
    $win.Close()
  })
  $snap.Start()
}

[void]$win.ShowDialog()
