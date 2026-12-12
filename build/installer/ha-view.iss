; HA View installer (Inno Setup 6).
;
; Installs into Program Files\HA View\versions\<version>,
; records the current version in HKLM\Software\HA View,
; installs the VC++ and WebView2 runtimes only when missing,
; sets always-on power and a Private network profile (with
; an event task that re-asserts Private on network changes),
; registers the logon watchdog task, and health-gates the
; new version with `ha_view.exe --status`. When the new
; version does not come up healthy, the previous version is
; restored and the new one removed.
;
; Optional parameter: /KioskUser=<name> registers the
; watchdog task for that account (default: the account
; running setup). The task uses an interactive logon token,
; so no password is stored.
;
; Uninstall stops the watchdog, removes the tasks and all
; versions, and keeps the user's HA View data (settings,
; sign-in, WebView2 profile) unless "Also remove HA View
; data" is checked.

#define AppName "HA View"
#ifndef AppVersion
#define AppVersion "0.0.0"
#endif
#ifndef SourceDir
#define SourceDir "..\..\src\build\windows\x64\runner\Release"
#endif

[Setup]
AppId={{B7E3A9C4-5D21-4F8A-9E6B-2A4C8D1F0E35}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Romeo Trejo
DefaultDirName={autopf}\HA View
DisableDirPage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputBaseFilename=HAView-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName=HA View
SetupLogging=yes

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}\versions\{#AppVersion}"; Flags: recursesubdirs createallsubdirs ignoreversion

[Registry]
Root: HKLM; Subkey: "Software\HA View"; ValueType: string; ValueName: "CurrentVersion"; ValueData: "{#AppVersion}"; Flags: uninsdeletekey
Root: HKLM; Subkey: "Software\HA View"; ValueType: string; ValueName: "CurrentPath"; ValueData: "{app}\versions\{#AppVersion}"; Flags: uninsdeletevalue

[Tasks]
Name: purgedata; Description: "Also remove HA View data (settings and sign-in)"; Flags: unchecked

[Code]
const
  KioskTaskName = 'HA View Kiosk';
  NetworkTaskName = 'HA View Network Private';
  KeepVersions = 3;

var
  PreviousPath: string;
  PreviousVersion: string;

function RunCmd(const FileName, Params: string): Integer;
var
  ResultCode: Integer;
begin
  if Exec(FileName, Params, '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
    Result := ResultCode
  else
    Result := -1;
  Log('Ran ' + FileName + ' ' + Params + ' -> ' + IntToStr(Result));
end;

function Schtasks(const Params: string): Integer;
begin
  Result := RunCmd(ExpandConstant('{sys}\schtasks.exe'), Params);
end;

function KioskUserName: string;
begin
  Result := ExpandConstant('{param:KioskUser|}');
  if Result = '' then
    Result := GetUserNameString;
  if Pos('\', Result) = 0 then
    Result := GetComputerNameString + '\' + Result;
end;

function NewVersionDir: string;
begin
  Result := ExpandConstant('{app}\versions\{#AppVersion}');
end;

procedure StopRunningApp;
begin
  Schtasks('/End /TN "' + KioskTaskName + '"');
  RunCmd(ExpandConstant('{sys}\taskkill.exe'), '/IM ha_view.exe /T /F');
  Sleep(1000);
end;

function VcRuntimeInstalled: Boolean;
var
  Installed: Cardinal;
begin
  Result := RegQueryDWordValue(HKLM,
    'SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64',
    'Installed', Installed) and (Installed = 1);
  if not Result then
    Result := RegQueryDWordValue(HKLM,
      'SOFTWARE\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\x64',
      'Installed', Installed) and (Installed = 1);
end;

function WebView2Installed: Boolean;
var
  Version: string;
begin
  Result := RegQueryStringValue(HKLM,
    'SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}',
    'pv', Version) and (Version <> '') and (Version <> '0.0.0.0');
  if not Result then
    Result := RegQueryStringValue(HKLM,
      'SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}',
      'pv', Version) and (Version <> '') and (Version <> '0.0.0.0');
end;

procedure InstallRuntimes;
begin
  try
    if not VcRuntimeInstalled then
    begin
      Log('VC++ runtime missing; downloading');
      DownloadTemporaryFile(
        'https://aka.ms/vs/17/release/vc_redist.x64.exe', 'vc_redist.x64.exe', '', nil);
      RunCmd(ExpandConstant('{tmp}\vc_redist.x64.exe'), '/install /quiet /norestart');
    end;
  except
    Log('VC++ runtime install failed: ' + GetExceptionMessage);
  end;
  try
    if not WebView2Installed then
    begin
      Log('WebView2 runtime missing; downloading');
      DownloadTemporaryFile(
        'https://go.microsoft.com/fwlink/p/?LinkId=2124703', 'MicrosoftEdgeWebview2Setup.exe', '', nil);
      RunCmd(ExpandConstant('{tmp}\MicrosoftEdgeWebview2Setup.exe'), '/silent /install');
    end;
  except
    Log('WebView2 runtime install failed: ' + GetExceptionMessage);
  end;
end;

procedure ConfigurePower;
begin
  RunCmd(ExpandConstant('{sys}\powercfg.exe'), '/change standby-timeout-ac 0');
  RunCmd(ExpandConstant('{sys}\powercfg.exe'), '/change monitor-timeout-ac 0');
  RunCmd(ExpandConstant('{sys}\powercfg.exe'), '/change disk-timeout-ac 0');
  RunCmd(ExpandConstant('{sys}\powercfg.exe'), '/hibernate off');
end;

procedure ConfigureNetworkNow;
begin
  RunCmd(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
    '-NoProfile -NonInteractive -Command "Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Private"');
end;

function WriteTaskXml(const FileName, Xml: string): Boolean;
begin
  Result := SaveStringToFile(ExpandConstant('{tmp}\' + FileName), Xml, False);
end;

procedure RegisterKioskTask(const VersionDir: string);
var
  Xml: string;
begin
  Xml :=
    '<?xml version="1.0" encoding="UTF-16"?>' + #13#10 +
    '<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">' + #13#10 +
    '  <RegistrationInfo><Description>Keeps HA View running fullscreen</Description></RegistrationInfo>' + #13#10 +
    '  <Triggers><LogonTrigger><Enabled>true</Enabled><Delay>PT15S</Delay></LogonTrigger></Triggers>' + #13#10 +
    '  <Principals><Principal id="Author"><UserId>' + KioskUserName + '</UserId>' +
    '<LogonType>InteractiveToken</LogonType><RunLevel>LeastPrivilege</RunLevel></Principal></Principals>' + #13#10 +
    '  <Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>' +
    '<DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>' +
    '<StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>' +
    '<AllowHardTerminate>true</AllowHardTerminate>' +
    '<StartWhenAvailable>true</StartWhenAvailable>' +
    '<ExecutionTimeLimit>PT0S</ExecutionTimeLimit>' +
    '<RestartOnFailure><Interval>PT1M</Interval><Count>5</Count></RestartOnFailure>' +
    '<Enabled>true</Enabled></Settings>' + #13#10 +
    '  <Actions Context="Author"><Exec><Command>' + VersionDir + '\ha_view.exe</Command>' +
    '<Arguments>--watchdog</Arguments><WorkingDirectory>' + VersionDir + '</WorkingDirectory></Exec></Actions>' + #13#10 +
    '</Task>';
  if WriteTaskXml('ha-view-kiosk-task.xml', Xml) then
    Schtasks('/Create /TN "' + KioskTaskName + '" /XML "' +
      ExpandConstant('{tmp}\ha-view-kiosk-task.xml') + '" /F');
end;

procedure RegisterNetworkTask;
var
  Xml: string;
begin
  Xml :=
    '<?xml version="1.0" encoding="UTF-16"?>' + #13#10 +
    '<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">' + #13#10 +
    '  <RegistrationInfo><Description>Keeps the network profile Private for HA View</Description></RegistrationInfo>' + #13#10 +
    '  <Triggers><EventTrigger><Enabled>true</Enabled>' +
    '<Subscription>&lt;QueryList&gt;&lt;Query Id="0" Path="Microsoft-Windows-NetworkProfile/Operational"&gt;' +
    '&lt;Select Path="Microsoft-Windows-NetworkProfile/Operational"&gt;*[System[EventID=10000]]&lt;/Select&gt;' +
    '&lt;/Query&gt;&lt;/QueryList&gt;</Subscription></EventTrigger></Triggers>' + #13#10 +
    '  <Principals><Principal id="Author"><UserId>S-1-5-18</UserId>' +
    '<RunLevel>HighestAvailable</RunLevel></Principal></Principals>' + #13#10 +
    '  <Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>' +
    '<ExecutionTimeLimit>PT5M</ExecutionTimeLimit><Enabled>true</Enabled></Settings>' + #13#10 +
    '  <Actions Context="Author"><Exec><Command>powershell.exe</Command>' +
    '<Arguments>-NoProfile -NonInteractive -Command "Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Private"</Arguments></Exec></Actions>' + #13#10 +
    '</Task>';
  if WriteTaskXml('ha-view-network-task.xml', Xml) then
    Schtasks('/Create /TN "' + NetworkTaskName + '" /XML "' +
      ExpandConstant('{tmp}\ha-view-network-task.xml') + '" /F');
end;

function StatusHealthy(const VersionDir: string): Boolean;
begin
  Result := RunCmd(VersionDir + '\ha_view.exe', '--status') = 0;
end;

function HealthGate(const VersionDir: string): Boolean;
var
  I: Integer;
begin
  Schtasks('/Run /TN "' + KioskTaskName + '"');
  for I := 1 to 12 do
  begin
    Sleep(5000);
    if StatusHealthy(VersionDir) then
    begin
      Result := True;
      Exit;
    end;
  end;
  Result := False;
end;

function VersionGreater(const A, B: string): Boolean;
var
  RestA, RestB, PartA, PartB: string;
  NumA, NumB, DotPos: Integer;
begin
  RestA := A;
  RestB := B;
  Result := False;
  while (RestA <> '') or (RestB <> '') do
  begin
    DotPos := Pos('.', RestA);
    if DotPos > 0 then
    begin
      PartA := Copy(RestA, 1, DotPos - 1);
      RestA := Copy(RestA, DotPos + 1, Length(RestA));
    end
    else
    begin
      PartA := RestA;
      RestA := '';
    end;
    DotPos := Pos('.', RestB);
    if DotPos > 0 then
    begin
      PartB := Copy(RestB, 1, DotPos - 1);
      RestB := Copy(RestB, DotPos + 1, Length(RestB));
    end
    else
    begin
      PartB := RestB;
      RestB := '';
    end;
    NumA := StrToIntDef(PartA, 0);
    NumB := StrToIntDef(PartB, 0);
    if NumA <> NumB then
    begin
      Result := NumA > NumB;
      Exit;
    end;
  end;
end;

procedure PruneVersions;
var
  VersionsDir, FullPath: string;
  FindRec: TFindRec;
  Names: array of string;
  I, J, KeepExtra: Integer;
  Keep: Boolean;
begin
  VersionsDir := ExpandConstant('{app}\versions');
  if FindFirst(VersionsDir + '\*', FindRec) then
  begin
    try
      repeat
        if (FindRec.Name <> '.') and (FindRec.Name <> '..') and
           DirExists(VersionsDir + '\' + FindRec.Name) then
        begin
          SetArrayLength(Names, GetArrayLength(Names) + 1);
          Names[GetArrayLength(Names) - 1] := FindRec.Name;
        end;
      until not FindNext(FindRec);
    finally
      FindClose(FindRec);
    end;
  end;
  if GetArrayLength(Names) <= KeepVersions then
    Exit;
  // Keep the current version, the previous version, and the
  // newest remaining one; remove the rest.
  KeepExtra := -1;
  for I := 0 to GetArrayLength(Names) - 1 do
  begin
    FullPath := VersionsDir + '\' + Names[I];
    if (FullPath <> NewVersionDir) and (FullPath <> PreviousPath) then
      if (KeepExtra = -1) or VersionGreater(Names[I], Names[KeepExtra]) then
        KeepExtra := I;
  end;
  for J := 0 to GetArrayLength(Names) - 1 do
  begin
    FullPath := VersionsDir + '\' + Names[J];
    Keep := (FullPath = NewVersionDir) or (FullPath = PreviousPath) or
      (J = KeepExtra);
    if not Keep then
    begin
      Log('Pruning old version ' + FullPath);
      DelTree(FullPath, True, True, True);
    end;
  end;
end;

function InitializeSetup: Boolean;
begin
  RegQueryStringValue(HKLM, 'Software\HA View', 'CurrentPath', PreviousPath);
  RegQueryStringValue(HKLM, 'Software\HA View', 'CurrentVersion', PreviousVersion);
  Result := True;
end;

function PrepareToInstall(var NeedsRestart: Boolean): string;
begin
  StopRunningApp;
  Result := '';
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    InstallRuntimes;
    ConfigurePower;
    ConfigureNetworkNow;
    RegisterNetworkTask;
    RegisterKioskTask(NewVersionDir);
    if HealthGate(NewVersionDir) then
    begin
      Log('Health gate passed for ' + NewVersionDir);
      PruneVersions;
    end
    else
    begin
      Log('Health gate FAILED for ' + NewVersionDir);
      StopRunningApp;
      if (PreviousPath <> '') and DirExists(PreviousPath) then
      begin
        RegWriteStringValue(HKLM, 'Software\HA View', 'CurrentPath', PreviousPath);
        RegWriteStringValue(HKLM, 'Software\HA View', 'CurrentVersion', PreviousVersion);
        RegisterKioskTask(PreviousPath);
        Schtasks('/Run /TN "' + KioskTaskName + '"');
        DelTree(NewVersionDir, True, True, True);
        MsgBox('HA View {#AppVersion} did not start healthy, so the previous version (' +
          PreviousVersion + ') was restored and is running again. ' +
          'Details are in the setup log and in %LOCALAPPDATA%\HA View\watchdog.log.',
          mbError, MB_OK);
      end
      else
      begin
        MsgBox('HA View {#AppVersion} was installed but did not report healthy yet. ' +
          'It may still be starting. Check %LOCALAPPDATA%\HA View\watchdog.log, ' +
          'or run "ha_view.exe --status" from the install folder.',
          mbInformation, MB_OK);
      end;
    end;
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
  begin
    StopRunningApp;
    Schtasks('/Delete /TN "' + KioskTaskName + '" /F');
    Schtasks('/Delete /TN "' + NetworkTaskName + '" /F');
  end;
  if CurUninstallStep = usPostUninstall then
  begin
    // Remove version folders Inno did not install itself
    // (older versions kept for rollback).
    DelTree(ExpandConstant('{app}'), True, True, True);
    if WizardIsTaskSelected('purgedata') then
    begin
      DelTree(ExpandConstant('{localappdata}\HA View'), True, True, True);
      Log('Removed HA View data for the current user');
    end;
  end;
end;
