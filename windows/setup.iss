; 安装包：双击安装，不需要管理员权限，桌面和开始菜单有图标
#define Name "ASCII图片生成"
[Setup]
AppId={{7B0E5C52-3B0B-4C59-9A2E-1D6A0C3F8E21}
AppName={#Name}
AppVersion={#MyVer}
AppPublisher=Mai-0367
DefaultDirName={localappdata}\Programs\ASCII-Image-Generator
PrivilegesRequired=lowest
DisableProgramGroupPage=yes
DisableDirPage=auto
DisableReadyPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
SetupIconFile=icon.ico
UninstallDisplayIcon={app}\{#Name}.exe
UninstallDisplayName={#Name}
WizardStyle=modern
Compression=lzma2/max
SolidCompression=yes
CloseApplications=yes
OutputDir=..\
OutputBaseFilename=ASCII-Image-Generator-Setup
[Languages]
Name: "zh"; MessagesFile: "ChineseSimplified.isl"
[Tasks]
Name: "desk"; Description: "在桌面放一个图标"
[Files]
Source: "..\out\ASCII-Image-Generator\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
Source: "webview2.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall; Check: NeedWeb
[Icons]
Name: "{autoprograms}\{#Name}"; Filename: "{app}\{#Name}.exe"
Name: "{autodesktop}\{#Name}"; Filename: "{app}\{#Name}.exe"; Tasks: desk
[Registry]
; 图片右键「打开方式」里能选到它，不抢默认程序
Root: HKCU; Subkey: "Software\Classes\Applications\{#Name}.exe\shell\open\command"; ValueType: string; ValueData: """{app}\{#Name}.exe"" ""%1"""; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\Applications\{#Name}.exe\SupportedTypes"; ValueType: string; ValueName: ".png"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\Applications\{#Name}.exe\SupportedTypes"; ValueType: string; ValueName: ".jpg"
Root: HKCU; Subkey: "Software\Classes\Applications\{#Name}.exe\SupportedTypes"; ValueType: string; ValueName: ".jpeg"
Root: HKCU; Subkey: "Software\Classes\Applications\{#Name}.exe\SupportedTypes"; ValueType: string; ValueName: ".webp"
Root: HKCU; Subkey: "Software\Classes\Applications\{#Name}.exe\SupportedTypes"; ValueType: string; ValueName: ".svg"
[Run]
Filename: "{tmp}\webview2.exe"; Parameters: "/silent /install"; StatusMsg: "正在安装微软网页组件…"; Check: NeedWeb
Filename: "{app}\{#Name}.exe"; Description: "现在打开"; Flags: nowait postinstall skipifsilent
[Code]
const K = 'Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}';
function NeedWeb: Boolean;
var v: String;
begin
  Result := not ((RegQueryStringValue(HKLM32, 'SOFTWARE\' + K, 'pv', v) or RegQueryStringValue(HKCU, 'Software\' + K, 'pv', v)) and (v <> '') and (v <> '0.0.0.0'));
end;
