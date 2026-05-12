; Script de instalacion - Sistema Taller
; Requiere Inno Setup 6+ (descarga gratuita: https://jrsoftware.org/isinfo.php)
; Para compilar: abrir este archivo en Inno Setup y presionar Ctrl+F9

#define AppName "Sistema Taller"
#define AppVersion "1.0.0"
#define AppPublisher "Taller Barraza"
#define AppExeName "sistema_taller.exe"
#define AppId "{{A1B2C3D4-E5F6-7890-ABCD-EF1234567890}"
#define ReleaseDir "sistema_taller\build\windows\x64\runner\Release"

[Setup]
; Identificador unico de la aplicacion (no cambiar en actualizaciones)
AppId={#AppId}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#AppPublisher}
AppPublisherURL=
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
AllowNoIcons=yes
; Icono del instalador (opcional - descomentar si tienes un .ico)
; SetupIconFile=sistema_taller\windows\runner\resources\app_icon.ico
OutputDir=dist
OutputBaseFilename=setup_sistema_taller_v{#AppVersion}
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
; Requiere Windows 10 o superior
MinVersion=10.0
; No requiere permisos de administrador para instalar en carpeta del usuario
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
; Mostrar licencia (opcional - crear un archivo LICENSE.txt si deseas)
; LicenseFile=LICENSE.txt

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "Crear icono en el {cm:DesktopName}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: checkedonce
Name: "startmenu"; Description: "Crear acceso directo en el Menu Inicio"; GroupDescription: "{cm:AdditionalIcons}"; Flags: checkedonce

[Files]
; Ejecutable principal
Source: "{#ReleaseDir}\{#AppExeName}"; DestDir: "{app}"; Flags: ignoreversion

; DLLs de Flutter y plugins (incluyendo sqlite3.dll)
Source: "{#ReleaseDir}\*.dll"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

; Carpeta data (ICU, flutter_assets internos)
Source: "{#ReleaseDir}\data\*"; DestDir: "{app}\data"; Flags: ignoreversion recursesubdirs createallsubdirs

; Carpeta flutter_assets (fuentes, imagenes, etc)
Source: "{#ReleaseDir}\flutter_assets\*"; DestDir: "{app}\flutter_assets"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
; Acceso directo en escritorio
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"; Tasks: desktopicon
; Acceso directo en Menu Inicio
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExeName}"; Tasks: startmenu
; Desinstalar desde Menu Inicio
Name: "{group}\Desinstalar {#AppName}"; Filename: "{uninstallexe}"

[Run]
; Abrir la app al terminar la instalacion (opcional)
Filename: "{app}\{#AppExeName}"; Description: "Iniciar {#AppName} ahora"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; Al desinstalar, eliminar solo la carpeta de instalacion
; La base de datos en %APPDATA% se conserva (datos del taller)
Type: filesandordirs; Name: "{app}"

[Code]
// Mensaje informativo durante la instalacion
procedure InitializeWizard();
begin
  WizardForm.WelcomeLabel2.Caption :=
    'Este asistente instalara {#AppName} en su computadora.' + #13#10 + #13#10 +
    'La base de datos del taller se guardara en:' + #13#10 +
    '%APPDATA%\sistema_taller\' + #13#10 + #13#10 +
    'Al desinstalar, los datos del taller NO seran eliminados.';
end;
