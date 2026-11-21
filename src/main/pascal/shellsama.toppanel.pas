// Unit ShellSama.TopPanel — Desktop Top Panel (Status Bar & Menu) for Samarinda DE

unit ShellSama.TopPanel;

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}

interface

uses
  Classes, SysUtils, Math,
  Floria.XCB,
  ftpas.api, ftpas.types, ftpas,
  ShellSama.DesktopApps,
  ShellSama.Launcher,
  ShellSama.Tray,
  ShellSama.Applets,
  ShellSama.Settings;

type
  PCardinalArray = ^TCardinalArray;
  TCardinalArray = array[0..4] of Cardinal;

  TPanelAppletKind = (pakNone, pakVolume, pakClock, pakSession, pakBattery, pakBluetooth, pakWired, pakLan, pakKeyboard, pakDisplay, pakWorkspace);

  TShellTopPanel = class
  private
    FWindow         : TFtWindow;
    FLauncherBtn    : TFtButton;
    FWorkspaceApplet: TShellWorkspaceApplet;
    FShowDesktopBtn : TFtButton;
    FSessionApplet  : TShellSessionApplet;
    FClockApplet    : TShellClockApplet;
    FVolumeApplet   : TShellVolumeApplet;
    FKeyboardApplet : TShellKeyboardApplet;
    FDisplayApplet  : TShellDisplayApplet;
    FBatteryApplet  : TShellBatteryApplet;
    FBluetoothApplet: TShellBluetoothApplet;
    FWiredApplet    : TShellWiredApplet;
    FLanApplet      : TShellLanApplet;
    FTray           : TShellSystemTray;
    FLauncher       : TShellLauncher;
    FIsVisible      : Boolean;
    FShowingDesktop : Boolean;
    FPanelHeight    : Integer;
    FPanelWidth     : Integer;

    FLastClockSec   : Integer;
    FAnimTimerActive : Boolean;

    FActiveApplet   : TPanelAppletKind;
    FTrackingActive : Boolean;

    // XCB connection details
    FConn           : Pxcb_connection_t;
    FScreen         : Pxcb_screen_t;
    FRootWindow     : Cardinal;
    FLastDarkMode   : Boolean;

    // Cached EWMH atoms
    FAtomNetShowingDesktop: Cardinal;
    FAtomSamarindaTheme    : Cardinal;
    FAtomSamarindaThemeDark: Cardinal;
    FAtomNetWmTheme        : Cardinal;

    procedure InitAtoms();
    procedure PublishThemeToRoot(ADarkMode: Boolean);
    procedure SetupWindow();

    procedure HandleLauncherButtonClick(Sender: TFtButton);
    procedure HandleShowDesktopButtonClick(Sender: TFtButton);
    procedure HandleWorkspaceButtonClick(Sender: TFtButton);
    procedure HandleTrayLayoutChanged(Sender: TObject);

    procedure HandleVolumeButtonClick(Sender: TFtButton);
    procedure HandleVolumeButtonHover(Sender: TFtButton; Hovered: Boolean);
    procedure HandleClockButtonClick(Sender: TFtButton);
    procedure HandleClockButtonHover(Sender: TFtButton; Hovered: Boolean);
    procedure HandleSessionButtonClick(Sender: TFtButton);
    procedure HandleSessionButtonHover(Sender: TFtButton; Hovered: Boolean);
    procedure HandleBatteryButtonClick(Sender: TFtButton);
    procedure HandleBatteryButtonHover(Sender: TFtButton; Hovered: Boolean);
    procedure HandleBluetoothButtonClick(Sender: TFtButton);
    procedure HandleBluetoothButtonHover(Sender: TFtButton; Hovered: Boolean);
    procedure HandleWiredButtonClick(Sender: TFtButton);
    procedure HandleWiredButtonHover(Sender: TFtButton; Hovered: Boolean);
    procedure HandleLanButtonClick(Sender: TFtButton);
    procedure HandleLanButtonHover(Sender: TFtButton; Hovered: Boolean);
    procedure HandleKeyboardButtonClick(Sender: TFtButton);
    procedure HandleKeyboardButtonHover(Sender: TFtButton; Hovered: Boolean);
    procedure HandleDisplayButtonClick(Sender: TFtButton);
    procedure HandleDisplayButtonHover(Sender: TFtButton; Hovered: Boolean);
    procedure HandleAppletDismiss(Sender: TObject);
    procedure HandleSettingsDarkModeChange(Sender: TObject);
    procedure HandleSettingsClockFormatChange(Sender: TObject);
    procedure HandleSettingsShowDesktopChange(Sender: TObject);

    procedure ActivateApplet(AKind: TPanelAppletKind);
    procedure CloseAllApplets();
    procedure DismissAllApplets();
    procedure UpdateButtonStates();
    function GetClockWidget(): TFtWidget;
  public
    constructor Create(ALauncher: TShellLauncher = nil);
    destructor Destroy(); override;

    procedure Show();
    procedure Hide();
    procedure UpdateClock();
    procedure ApplyThemeStyle();
    procedure Tick();
    procedure ToggleShowDesktop();
    procedure OnLauncherClicked();

    function PanelX(): Integer;
    function PanelY(): Integer;
    function PanelWidth(): Integer;
    function PanelHeight(): Integer;
    function GetBackgroundOpacity(): Double;
    procedure SetBackgroundOpacity(AValue: Double);
    procedure UpdateAppletPositions();

    property IsVisible       : Boolean          read FIsVisible;
    property BackgroundOpacity: Double          read GetBackgroundOpacity write SetBackgroundOpacity;
    property WindowWidget    : TFtWindow        read FWindow;
    property LauncherWidget  : TFtButton        read FLauncherBtn;
    property WorkspaceApplet : TShellWorkspaceApplet read FWorkspaceApplet;
    property ClockWidget     : TFtWidget        read GetClockWidget;
    property ClockApplet     : TShellClockApplet read FClockApplet;
    property ShowDesktopWidget: TFtButton       read FShowDesktopBtn;
    property TrayWidget      : TShellSystemTray read FTray;
    property VolumeApplet    : TShellVolumeApplet read FVolumeApplet;
    property KeyboardApplet  : TShellKeyboardApplet read FKeyboardApplet;
    property DisplayApplet   : TShellDisplayApplet  read FDisplayApplet;
    property BatteryApplet   : TShellBatteryApplet   read FBatteryApplet;
    property BluetoothApplet : TShellBluetoothApplet read FBluetoothApplet;
    property WiredApplet     : TShellWiredApplet     read FWiredApplet;
    property LanApplet       : TShellLanApplet       read FLanApplet;
    property SessionApplet   : TShellSessionApplet read FSessionApplet;
    property ActiveApplet    : TPanelAppletKind read FActiveApplet;
    property TrackingActive  : Boolean          read FTrackingActive;
    property Launcher        : TShellLauncher   read FLauncher;
  end;

function ResolveLauncherIconSVG(AIsDark: Boolean = False): string;
function GetDesktopIconSVG(AIsDark: Boolean): string;

var
  GTopPanelInstance: TShellTopPanel = nil;

implementation

uses
  ShellSama.BottomPanel, ShellSama.LockScreen;

const
  SVG_PANEL_ICON_COLOR_LIGHT = '#2c3e50';
  SVG_PANEL_ICON_COLOR_DARK  = '#f0f2f5';
  SVG_PANEL_ICON_COLOR       = SVG_PANEL_ICON_COLOR_LIGHT;

  PANEL_TIMER_MS = 250;
  PANEL_ANIM_TIMER_MS = 16;

  TOPPANEL_SHOW_DESKTOP_W = 32;
  TOPPANEL_SESSION_W      = 32;
  TOPPANEL_CLOCK_W        = 146;
  TOPPANEL_VOLUME_W       = 36;
  TOPPANEL_KEYBOARD_W     = 36;
  TOPPANEL_DISPLAY_W      = 36;
  TOPPANEL_BATTERY_W      = 36;
  TOPPANEL_BLUETOOTH_W    = 36;
  TOPPANEL_WIRED_W        = 36;
  TOPPANEL_LAN_W          = 36;
  TOPPANEL_GAP            = 4;
  TOPPANEL_TRAY_GAP       = 8;
  TOPPANEL_RIGHT_INSET    = 4;

  SVG_DESKTOP_ICON_LIGHT =
    '<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="' + SVG_PANEL_ICON_COLOR_LIGHT + '" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">' +
    '<rect x="3" y="3" width="18" height="18" rx="2.5"/>' +
    '<line x1="8" y1="16.5" x2="16" y2="16.5"/>' +
    '</svg>';

  SVG_DESKTOP_ICON_DARK =
    '<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="' + SVG_PANEL_ICON_COLOR_DARK + '" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">' +
    '<rect x="3" y="3" width="18" height="18" rx="2.5"/>' +
    '<line x1="8" y1="16.5" x2="16" y2="16.5"/>' +
    '</svg>';

  SVG_DESKTOP_ICON = SVG_DESKTOP_ICON_LIGHT;

  SVG_LAUNCHER_ICON_LIGHT =
    '<svg width="8.9767046mm" height="8.9767008mm" viewBox="0 0 8.9767046 8.9767008" version="1.1" id="svg1" xml:space="preserve" xmlns="http://www.w3.org/2000/svg" xmlns:svg="http://www.w3.org/2000/svg"><defs id="defs1" /><g id="layer1" transform="translate(-85.829456,-57.641576)"><g id="g33"><path style="fill:#4d4d4d;fill-opacity:1;stroke:none;stroke-width:0.780001;stroke-linecap:round;stroke-linejoin:round;stroke-dasharray:none;stroke-opacity:1" d="m 85.829453,62.129926 v -4.488354 l 2.100851,5e-6 c 1.155467,4e-6 3.175228,0.0045 4.488353,0.01004 l 2.387503,0.01003 v 4.478314 4.478311 h -4.488353 -4.488354 z m 7.87962,4.316799 c 0.0267,-0.01137 0.06268,-0.03684 0.07995,-0.05658 0.01727,-0.01975 0.161539,-0.314534 0.320597,-0.655099 l 0.289194,-0.619206 -5.5e-5,-3.009194 c -5.6e-5,-2.976087 -4.13e-4,-3.009734 -0.03004,-3.058363 -0.01649,-0.02705 -0.0521,-0.06266 -0.07915,-0.07915 -0.04714,-0.02874 -0.07724,-0.02998 -0.728317,-0.03003 -0.773398,-6.6e-5 -0.754634,-0.0029 -0.81823,0.121179 l -0.03395,0.0662 4.12e-4,2.821826 c 4.13e-4,2.736719 0.0012,2.823725 0.02891,2.884769 0.03457,0.07614 0.0852,0.111857 0.172513,0.121699 0.08279,0.0093 0.168354,-0.02902 0.207316,-0.09291 0.02744,-0.04501 0.02834,-0.131857 0.02839,-2.765885 l 5.6e-5,-2.719413 h 0.407346 0.407347 v 2.813606 2.813606 l -0.274617,0.584719 c -0.238838,0.508541 -0.274709,0.594547 -0.275337,0.660154 -0.0015,0.15977 0.150411,0.260846 0.297733,0.198074 z m -3.490265,-0.05307 c 0.02025,-0.0144 0.05039,-0.0444 0.06702,-0.06667 0.04151,-0.0556 0.04134,-0.176558 -4.13e-4,-0.233035 -0.01681,-0.02279 -0.174271,-0.163042 -0.3499,-0.311683 l -0.319324,-0.270252 v -0.199851 -0.199853 l 0.158412,-0.401458 0.158413,-0.401458 V 62.91415 61.518907 h 0.106091 c 0.125373,0 0.189753,-0.02351 0.245384,-0.08963 0.07875,-0.09359 0.04423,-0.268866 -0.06396,-0.324816 -0.04052,-0.02095 -0.171889,-0.02318 -1.153605,-0.0196 l -1.107872,0.0041 -0.04036,0.03771 c -0.06363,0.05946 -0.08709,0.117044 -0.07855,0.192809 0.0091,0.08059 0.04767,0.137387 0.117562,0.173025 0.04718,0.02405 0.117179,0.02638 0.794764,0.0264 l 0.743028,2.5e-5 v 1.347307 1.347309 l -0.15921,0.403148 -0.159214,0.403148 0.0046,0.338017 c 0.0042,0.314837 0.0067,0.340934 0.03599,0.380569 0.02616,0.03544 0.519286,0.464314 0.720243,0.626405 0.09291,0.07494 0.20055,0.08599 0.28086,0.02885 z m -3.302205,-0.08772 c 0.09562,-0.08046 0.08963,0.09776 0.08963,-2.664643 v -2.525353 l 0.105559,-0.0089 c 0.12617,-0.01058 0.188764,-0.04338 0.227786,-0.119392 0.02591,-0.05048 0.02874,-0.09168 0.02874,-0.419263 0,-0.327589 -0.0028,-0.368789 -0.02874,-0.419263 -0.03955,-0.07703 -0.105565,-0.111623 -0.229976,-0.120525 l -0.103369,-0.0074 v -0.18656 -0.186559 h 0.111992 c 0.0997,0 0.117317,-0.0044 0.160464,-0.04079 0.08392,-0.07062 0.08963,-0.102333 0.08963,-0.498323 0,-0.318213 -0.0031,-0.365011 -0.02752,-0.411603 -0.03842,-0.0734 -0.13501,-0.120459 -0.247243,-0.120459 h -0.08732 l -2.5e-5,-0.267793 c -1.9e-5,-0.225136 -0.0042,-0.276033 -0.0264,-0.319525 -0.03564,-0.06989 -0.09243,-0.108479 -0.173026,-0.117563 -0.07925,-0.0089 -0.140424,0.01785 -0.198555,0.08693 l -0.03951,0.04696 v 0.283945 0.283945 l -0.127031,0.0053 c -0.110454,0.0046 -0.132366,0.01023 -0.167902,0.04304 -0.07637,0.07048 -0.08224,0.105462 -0.08224,0.490324 0,0.392173 0.0058,0.424276 0.08963,0.4948 0.04375,0.03682 0.06011,0.04079 0.168007,0.04079 h 0.119537 v 0.188588 0.188584 h -0.11092 c -0.0902,0 -0.120496,0.0064 -0.162185,0.03425 -0.09756,0.06517 -0.104018,0.09623 -0.104045,0.500346 -2e-5,0.328997 0.0027,0.366576 0.02983,0.422764 0.04046,0.08358 0.09853,0.11444 0.234771,0.124742 l 0.112548,0.0085 v 2.540713 c 0,2.264308 0.0026,2.545631 0.02336,2.585894 0.05567,0.107663 0.231181,0.141955 0.324529,0.06341 z m 5.003366,-0.69781 c 0.06476,-0.03948 0.08173,-0.0683 0.174183,-0.295775 l 0.07934,-0.195214 v -3.009838 c 0,-2.982745 -2.07e-4,-3.010298 -0.03017,-3.060934 -0.01659,-0.02811 -0.05383,-0.06375 -0.08274,-0.07921 -0.04904,-0.02622 -0.098,-0.02811 -0.728693,-0.02811 -0.73091,0 -0.716599,-0.0015 -0.79532,0.08276 l -0.03771,0.04037 v 2.88671 2.886713 l 0.03771,0.04037 c 0.115443,0.123552 0.293922,0.104897 0.365834,-0.03824 0.02482,-0.0494 0.02638,-0.212301 0.02641,-2.75683 l 2.3e-5,-2.704328 h 0.399802 0.399804 v 2.825148 2.825148 l -0.06789,0.173248 c -0.03734,0.09529 -0.06786,0.197068 -0.06783,0.22618 1.67e-4,0.157599 0.192105,0.264242 0.327263,0.181832 z m -5.597154,-1.448397 c 0.09998,-0.06096 0.09503,0.01106 0.09503,-1.381061 0,-1.109183 -0.0028,-1.266704 -0.02336,-1.306435 -0.07058,-0.136485 -0.290973,-0.138661 -0.379393,-0.0037 -0.02557,0.03902 -0.0275,0.115251 -0.03173,1.256707 -0.0025,0.668341 -4.13e-4,1.243988 0.0047,1.279216 0.0098,0.068 0.06644,0.148885 0.119297,0.170268 0.05763,0.02331 0.164943,0.01587 0.215486,-0.01494 z m 1.161693,0 c 0.02656,-0.0162 0.06051,-0.05181 0.07543,-0.07915 0.0255,-0.04671 0.02713,-0.124932 0.02713,-1.301912 0,-1.176981 -0.0016,-1.255201 -0.02713,-1.301914 -0.07695,-0.140939 -0.293174,-0.145601 -0.383164,-0.0083 -0.0257,0.03921 -0.02723,0.11281 -0.02723,1.310173 0,1.19736 0.0015,1.27096 0.02723,1.310172 0.06364,0.09713 0.209568,0.130743 0.307729,0.07089 z m 1.55987,-0.657622 c 0.02485,-0.01285 0.05844,-0.0451 0.07463,-0.07166 0.02794,-0.04583 0.02945,-0.07992 0.02945,-0.666864 0,-0.586943 -0.0015,-0.621032 -0.02945,-0.666863 -0.06026,-0.09883 -0.20459,-0.129932 -0.307579,-0.06628 -0.04008,0.02477 -0.06169,0.0536 -0.08105,0.108122 l -0.0264,0.07435 h -0.109612 c -0.103596,0 -0.109614,-0.0019 -0.109666,-0.03395 -8.7e-5,-0.05138 -0.05294,-0.127416 -0.108656,-0.156345 -0.10961,-0.0569 -0.2463,-0.01688 -0.30007,0.08785 -0.02684,0.05227 -0.02874,0.09557 -0.02874,0.653258 0,0.654207 -0.0012,0.644509 0.09114,0.722225 l 0.04696,0.03952 h 0.406939 c 0.337884,0 0.414603,-0.004 0.452116,-0.02336 z m 2.513593,-1.33385 c 0.06016,-0.03668 0.09503,-0.102093 0.09503,-0.17826 0,-0.08877 -0.224821,-1.299499 -0.250539,-1.349232 -0.03365,-0.06508 -0.105663,-0.102382 -0.197771,-0.102448 -0.06648,-4.7e-5 -0.08692,0.0072 -0.131824,0.0466 -0.09878,0.08673 -0.09875,0.08774 0.02106,0.745402 0.05895,0.323614 0.114308,0.624101 0.123016,0.667747 0.01652,0.08278 0.07094,0.163043 0.125553,0.185133 0.05763,0.02332 0.164943,0.01587 0.215485,-0.01494 z m 2.25325,-0.02803 c 0.03168,-0.03168 0.06251,-0.07715 0.0685,-0.101055 0.01407,-0.05602 -0.213496,-1.320293 -0.251142,-1.395301 -0.03457,-0.06889 -0.09963,-0.105609 -0.187091,-0.105609 -0.127741,0 -0.219278,0.08242 -0.219397,0.197536 -9.9e-5,0.09339 0.225071,1.300803 0.252714,1.355121 0.03696,0.07262 0.100207,0.106779 0.197839,0.106847 0.07375,5.2e-5 0.08612,-0.0051 0.138575,-0.05754 z m -3.867547,-1.465572 c 0.06396,-0.03899 0.09502,-0.102999 0.09502,-0.195754 0,-0.06166 -0.0078,-0.08458 -0.04149,-0.121843 -0.02282,-0.02524 -0.211216,-0.162948 -0.418662,-0.306007 l -0.377172,-0.26011 -0.0041,-0.335863 -0.0041,-0.335864 0.177561,0.1228 c 0.3833,0.265081 0.376268,0.261089 0.457639,0.259861 0.08568,-0.0012 0.138485,-0.03042 0.180736,-0.09972 0.0383,-0.06281 0.03849,-0.169074 4.13e-4,-0.231497 -0.01873,-0.03072 -0.16732,-0.142648 -0.420592,-0.316825 l -0.391628,-0.269322 -0.0055,-0.174174 c -0.0062,-0.193038 -0.02155,-0.233798 -0.108212,-0.286641 -0.09508,-0.05797 -0.249141,-0.02512 -0.299955,0.06397 -0.01221,0.02141 -0.02272,0.109799 -0.02736,0.230293 l -0.0076,0.195542 -0.324369,0.231665 c -0.378136,0.270069 -0.387479,0.278094 -0.409553,0.351772 -0.04787,0.15977 0.08577,0.309713 0.248777,0.279134 0.03249,-0.0061 0.136069,-0.06881 0.264883,-0.160364 0.116342,-0.0827 0.215192,-0.150358 0.219667,-0.150358 0.0044,0 0.0081,0.145558 0.0081,0.323461 v 0.323461 l -0.342823,0.24607 c -0.202119,0.145077 -0.356918,0.267111 -0.377172,0.297335 -0.103383,0.154281 0.0415,0.362204 0.228009,0.327216 0.03162,-0.0059 0.173245,-0.09694 0.373302,-0.239889 0.177297,-0.126682 0.330829,-0.235541 0.341183,-0.241908 0.01192,-0.0073 0.155458,0.08273 0.391657,0.245771 0.361928,0.249823 0.375053,0.257346 0.448868,0.257293 0.04878,-3.7e-5 0.09335,-0.01063 0.124338,-0.02951 z m 4.405608,-2.24358 c 0.149262,-0.07083 0.147982,-0.316909 -0.002,-0.388089 -0.04604,-0.02184 -0.232871,-0.02424 -1.894661,-0.02424 -1.66179,0 -1.848623,0.0024 -1.894661,0.02424 -0.148814,0.07062 -0.150268,0.326555 -0.0023,0.390916 0.04094,0.0178 0.343882,0.02128 1.894601,0.02177 1.693766,6.2e-4 1.850241,-0.0015 1.898959,-0.0246 z" id="path25" /><path style="fill:#4d4d4d;fill-opacity:1;stroke:none;stroke-width:0.780001;stroke-linecap:round;stroke-linejoin:round;stroke-dasharray:none;stroke-opacity:1" d="m 86.629245,59.10965 v -0.104338 l 0.06854,0.0058 c 0.0377,0.0032 0.10623,0.0058 0.152295,0.0058 h 0.08375 v 0.09854 0.09854 h -0.15229 -0.152294 z" id="path30" /><path style="fill:#4d4d4d;fill-opacity:1;stroke:none;stroke-width:0.780001;stroke-linecap:round;stroke-linejoin:round;stroke-dasharray:none;stroke-opacity:1" d="m 86.629245,60.562238 v -0.103024 l 0.06495,4.8e-5 c 0.03572,2.4e-5 0.104253,0.0027 0.152293,0.0058 l 0.08735,0.0058 v 0.09719 0.09719 h -0.152295 -0.152294 z" id="path31" /><path style="fill:#4d4d4d;fill-opacity:1;stroke:none;stroke-width:0.780001;stroke-linecap:round;stroke-linejoin:round;stroke-dasharray:none;stroke-opacity:1" d="m 88.483649,62.869045 v -0.223962 h 0.11646 0.116461 v 0.223962 0.223961 h -0.116461 -0.11646 z" id="path32" /></g></g></svg>';

  SVG_LAUNCHER_ICON_DARK =
    '<svg width="8.9767046mm" height="8.9767008mm" viewBox="0 0 8.9767046 8.9767008" version="1.1" id="svg1" xml:space="preserve" xmlns="http://www.w3.org/2000/svg" xmlns:svg="http://www.w3.org/2000/svg"><defs id="defs1" /><g id="layer1" transform="translate(-85.829456,-57.641576)"><g id="g33"><path style="fill:#f9f9f9;fill-opacity:1;stroke:none;stroke-width:0.780001;stroke-linecap:round;stroke-linejoin:round;stroke-dasharray:none;stroke-opacity:1" d="m 85.829453,62.129926 v -4.488354 l 2.100851,5e-6 c 1.155467,4e-6 3.175228,0.0045 4.488353,0.01004 l 2.387503,0.01003 v 4.478314 4.478311 h -4.488353 -4.488354 z m 7.87962,4.316799 c 0.0267,-0.01137 0.06268,-0.03684 0.07995,-0.05658 0.01727,-0.01975 0.161539,-0.314534 0.320597,-0.655099 l 0.289194,-0.619206 -5.5e-5,-3.009194 c -5.6e-5,-2.976087 -4.13e-4,-3.009734 -0.03004,-3.058363 -0.01649,-0.02705 -0.0521,-0.06266 -0.07915,-0.07915 -0.04714,-0.02874 -0.07724,-0.02998 -0.728317,-0.03003 -0.773398,-6.6e-5 -0.754634,-0.0029 -0.81823,0.121179 l -0.03395,0.0662 4.12e-4,2.821826 c 4.13e-4,2.736719 0.0012,2.823725 0.02891,2.884769 0.03457,0.07614 0.0852,0.111857 0.172513,0.121699 0.08279,0.0093 0.168354,-0.02902 0.207316,-0.09291 0.02744,-0.04501 0.02834,-0.131857 0.02839,-2.765885 l 5.6e-5,-2.719413 h 0.407346 0.407347 v 2.813606 2.813606 l -0.274617,0.584719 c -0.238838,0.508541 -0.274709,0.594547 -0.275337,0.660154 -0.0015,0.15977 0.150411,0.260846 0.297733,0.198074 z m -3.490265,-0.05307 c 0.02025,-0.0144 0.05039,-0.0444 0.06702,-0.06667 0.04151,-0.0556 0.04134,-0.176558 -4.13e-4,-0.233035 -0.01681,-0.02279 -0.174271,-0.163042 -0.3499,-0.311683 l -0.319324,-0.270252 v -0.199851 -0.199853 l 0.158412,-0.401458 0.158413,-0.401458 V 62.91415 61.518907 h 0.106091 c 0.125373,0 0.189753,-0.02351 0.245384,-0.08963 0.07875,-0.09359 0.04423,-0.268866 -0.06396,-0.324816 -0.04052,-0.02095 -0.171889,-0.02318 -1.153605,-0.0196 l -1.107872,0.0041 -0.04036,0.03771 c -0.06363,0.05946 -0.08709,0.117044 -0.07855,0.192809 0.0091,0.08059 0.04767,0.137387 0.117562,0.173025 0.04718,0.02405 0.117179,0.02638 0.794764,0.0264 l 0.743028,2.5e-5 v 1.347307 1.347309 l -0.15921,0.403148 -0.159214,0.403148 0.0046,0.338017 c 0.0042,0.314837 0.0067,0.340934 0.03599,0.380569 0.02616,0.03544 0.519286,0.464314 0.720243,0.626405 0.09291,0.07494 0.20055,0.08599 0.28086,0.02885 z m -3.302205,-0.08772 c 0.09562,-0.08046 0.08963,0.09776 0.08963,-2.664643 v -2.525353 l 0.105559,-0.0089 c 0.12617,-0.01058 0.188764,-0.04338 0.227786,-0.119392 0.02591,-0.05048 0.02874,-0.09168 0.02874,-0.419263 0,-0.327589 -0.0028,-0.368789 -0.02874,-0.419263 -0.03955,-0.07703 -0.105565,-0.111623 -0.229976,-0.120525 l -0.103369,-0.0074 v -0.18656 -0.186559 h 0.111992 c 0.0997,0 0.117317,-0.0044 0.160464,-0.04079 0.08392,-0.07062 0.08963,-0.102333 0.08963,-0.498323 0,-0.318213 -0.0031,-0.365011 -0.02752,-0.411603 -0.03842,-0.0734 -0.13501,-0.120459 -0.247243,-0.120459 h -0.08732 l -2.5e-5,-0.267793 c -1.9e-5,-0.225136 -0.0042,-0.276033 -0.0264,-0.319525 -0.03564,-0.06989 -0.09243,-0.108479 -0.173026,-0.117563 -0.07925,-0.0089 -0.140424,0.01785 -0.198555,0.08693 l -0.03951,0.04696 v 0.283945 0.283945 l -0.127031,0.0053 c -0.110454,0.0046 -0.132366,0.01023 -0.167902,0.04304 -0.07637,0.07048 -0.08224,0.105462 -0.08224,0.490324 0,0.392173 0.0058,0.424276 0.08963,0.4948 0.04375,0.03682 0.06011,0.04079 0.168007,0.04079 h 0.119537 v 0.188588 0.188584 h -0.11092 c -0.0902,0 -0.120496,0.0064 -0.162185,0.03425 -0.09756,0.06517 -0.104018,0.09623 -0.104045,0.500346 -2e-5,0.328997 0.0027,0.366576 0.02983,0.422764 0.04046,0.08358 0.09853,0.11444 0.234771,0.124742 l 0.112548,0.0085 v 2.540713 c 0,2.264308 0.0026,2.545631 0.02336,2.585894 0.05567,0.107663 0.231181,0.141955 0.324529,0.06341 z m 5.003366,-0.69781 c 0.06476,-0.03948 0.08173,-0.0683 0.174183,-0.295775 l 0.07934,-0.195214 v -3.009838 c 0,-2.982745 -2.07e-4,-3.010298 -0.03017,-3.060934 -0.01659,-0.02811 -0.05383,-0.06375 -0.08274,-0.07921 -0.04904,-0.02622 -0.098,-0.02811 -0.728693,-0.02811 -0.73091,0 -0.716599,-0.0015 -0.79532,0.08276 l -0.03771,0.04037 v 2.88671 2.886713 l 0.03771,0.04037 c 0.115443,0.123552 0.293922,0.104897 0.365834,-0.03824 0.02482,-0.0494 0.02638,-0.212301 0.02641,-2.75683 l 2.3e-5,-2.704328 h 0.399802 0.399804 v 2.825148 2.825148 l -0.06789,0.173248 c -0.03734,0.09529 -0.06786,0.197068 -0.06783,0.22618 1.67e-4,0.157599 0.192105,0.264242 0.327263,0.181832 z m -5.597154,-1.448397 c 0.09998,-0.06096 0.09503,0.01106 0.09503,-1.381061 0,-1.109183 -0.0028,-1.266704 -0.02336,-1.306435 -0.07058,-0.136485 -0.290973,-0.138661 -0.379393,-0.0037 -0.02557,0.03902 -0.0275,0.115251 -0.03173,1.256707 -0.0025,0.668341 -4.13e-4,1.243988 0.0047,1.279216 0.0098,0.068 0.06644,0.148885 0.119297,0.170268 0.05763,0.02331 0.164943,0.01587 0.215486,-0.01494 z m 1.161693,0 c 0.02656,-0.0162 0.06051,-0.05181 0.07543,-0.07915 0.0255,-0.04671 0.02713,-0.124932 0.02713,-1.301912 0,-1.176981 -0.0016,-1.255201 -0.02713,-1.301914 -0.07695,-0.140939 -0.293174,-0.145601 -0.383164,-0.0083 -0.0257,0.03921 -0.02723,0.11281 -0.02723,1.310173 0,1.19736 0.0015,1.27096 0.02723,1.310172 0.06364,0.09713 0.209568,0.130743 0.307729,0.07089 z m 1.55987,-0.657622 c 0.02485,-0.01285 0.05844,-0.0451 0.07463,-0.07166 0.02794,-0.04583 0.02945,-0.07992 0.02945,-0.666864 0,-0.586943 -0.0015,-0.621032 -0.02945,-0.666863 -0.06026,-0.09883 -0.20459,-0.129932 -0.307579,-0.06628 -0.04008,0.02477 -0.06169,0.0536 -0.08105,0.108122 l -0.0264,0.07435 h -0.109612 c -0.103596,0 -0.109614,-0.0019 -0.109666,-0.03395 -8.7e-5,-0.05138 -0.05294,-0.127416 -0.108656,-0.156345 -0.10961,-0.0569 -0.2463,-0.01688 -0.30007,0.08785 -0.02684,0.05227 -0.02874,0.09557 -0.02874,0.653258 0,0.654207 -0.0012,0.644509 0.09114,0.722225 l 0.04696,0.03952 h 0.406939 c 0.337884,0 0.414603,-0.004 0.452116,-0.02336 z m 2.513593,-1.33385 c 0.06016,-0.03668 0.09503,-0.102093 0.09503,-0.17826 0,-0.08877 -0.224821,-1.299499 -0.250539,-1.349232 -0.03365,-0.06508 -0.105663,-0.102382 -0.197771,-0.102448 -0.06648,-4.7e-5 -0.08692,0.0072 -0.131824,0.0466 -0.09878,0.08673 -0.09875,0.08774 0.02106,0.745402 0.05895,0.323614 0.114308,0.624101 0.123016,0.667747 0.01652,0.08278 0.07094,0.163043 0.125553,0.185133 0.05763,0.02332 0.164943,0.01587 0.215485,-0.01494 z m 2.25325,-0.02803 c 0.03168,-0.03168 0.06251,-0.07715 0.0685,-0.101055 0.01407,-0.05602 -0.213496,-1.320293 -0.251142,-1.395301 -0.03457,-0.06889 -0.09963,-0.105609 -0.187091,-0.105609 -0.127741,0 -0.219278,0.08242 -0.219397,0.197536 -9.9e-5,0.09339 0.225071,1.300803 0.252714,1.355121 0.03696,0.07262 0.100207,0.106779 0.197839,0.106847 0.07375,5.2e-5 0.08612,-0.0051 0.138575,-0.05754 z m -3.867547,-1.465572 c 0.06396,-0.03899 0.09502,-0.102999 0.09502,-0.195754 0,-0.06166 -0.0078,-0.08458 -0.04149,-0.121843 -0.02282,-0.02524 -0.211216,-0.162948 -0.418662,-0.306007 l -0.377172,-0.26011 -0.0041,-0.335863 -0.0041,-0.335864 0.177561,0.1228 c 0.3833,0.265081 0.376268,0.261089 0.457639,0.259861 0.08568,-0.0012 0.138485,-0.03042 0.180736,-0.09972 0.0383,-0.06281 0.03849,-0.169074 4.13e-4,-0.231497 -0.01873,-0.03072 -0.16732,-0.142648 -0.420592,-0.316825 l -0.391628,-0.269322 -0.0055,-0.174174 c -0.0062,-0.193038 -0.02155,-0.233798 -0.108212,-0.286641 -0.09508,-0.05797 -0.249141,-0.02512 -0.299955,0.06397 -0.01221,0.02141 -0.02272,0.109799 -0.02736,0.230293 l -0.0076,0.195542 -0.324369,0.231665 c -0.378136,0.270069 -0.387479,0.278094 -0.409553,0.351772 -0.04787,0.15977 0.08577,0.309713 0.248777,0.279134 0.03249,-0.0061 0.136069,-0.06881 0.264883,-0.160364 0.116342,-0.0827 0.215192,-0.150358 0.219667,-0.150358 0.0044,0 0.0081,0.145558 0.0081,0.323461 v 0.323461 l -0.342823,0.24607 c -0.202119,0.145077 -0.356918,0.267111 -0.377172,0.297335 -0.103383,0.154281 0.0415,0.362204 0.228009,0.327216 0.03162,-0.0059 0.173245,-0.09694 0.373302,-0.239889 0.177297,-0.126682 0.330829,-0.235541 0.341183,-0.241908 0.01192,-0.0073 0.155458,0.08273 0.391657,0.245771 0.361928,0.249823 0.375053,0.257346 0.448868,0.257293 0.04878,-3.7e-5 0.09335,-0.01063 0.124338,-0.02951 z m 4.405608,-2.24358 c 0.149262,-0.07083 0.147982,-0.316909 -0.002,-0.388089 -0.04604,-0.02184 -0.232871,-0.02424 -1.894661,-0.02424 -1.66179,0 -1.848623,0.0024 -1.894661,0.02424 -0.148814,0.07062 -0.150268,0.326555 -0.0023,0.390916 0.04094,0.0178 0.343882,0.02128 1.894601,0.02177 1.693766,6.2e-4 1.850241,-0.0015 1.898959,-0.0246 z" id="path25" /><path style="fill:#4d4d4d;fill-opacity:1;stroke:none;stroke-width:0.780001;stroke-linecap:round;stroke-linejoin:round;stroke-dasharray:none;stroke-opacity:1" d="m 86.629245,59.10965 v -0.104338 l 0.06854,0.0058 c 0.0377,0.0032 0.10623,0.0058 0.152295,0.0058 h 0.08375 v 0.09854 0.09854 h -0.15229 -0.152294 z" id="path30" /><path style="fill:#4d4d4d;fill-opacity:1;stroke:none;stroke-width:0.780001;stroke-linecap:round;stroke-linejoin:round;stroke-dasharray:none;stroke-opacity:1" d="m 86.629245,60.562238 v -0.103024 l 0.06495,4.8e-5 c 0.03572,2.4e-5 0.104253,0.0027 0.152293,0.0058 l 0.08735,0.0058 v 0.09719 0.09719 h -0.152295 -0.152294 z" id="path31" /><path style="fill:#4d4d4d;fill-opacity:1;stroke:none;stroke-width:0.780001;stroke-linecap:round;stroke-linejoin:round;stroke-dasharray:none;stroke-opacity:1" d="m 88.483649,62.869045 v -0.223962 h 0.11646 0.116461 v 0.223962 0.223961 h -0.116461 -0.11646 z" id="path32" /></g></g></svg>';

  SVG_LAUNCHER_ICON = SVG_LAUNCHER_ICON_LIGHT;

function GetDesktopIconSVG(AIsDark: Boolean): string;
begin
  if AIsDark then
    Result := SVG_DESKTOP_ICON_DARK
  else
    Result := SVG_DESKTOP_ICON_LIGHT;
end;

function ResolveLauncherIconSVG(AIsDark: Boolean = False): string;
var
  candidates: array[0..3] of string;
  i: Integer;
  sl: TStringList;
  baseName: string;
begin
  if AIsDark then
    baseName := 'kiranalogo.dark.svg'
  else
    baseName := 'kiranalogo.light.svg';

  candidates[0] := ExtractFilePath(ParamStr(0)) + 'assets/' + baseName;
  candidates[1] := 'assets/' + baseName;
  candidates[2] := '../.github/asset/' + baseName;
  candidates[3] := '/usr/share/shellsama/assets/' + baseName;

  for i := 0 to High(candidates) do
  begin
    if (candidates[i] <> '') and FileExists(candidates[i]) then
    begin
      sl := TStringList.Create();
      try
        sl.LoadFromFile(candidates[i]);
        Result := sl.Text;
        if Result <> '' then
          Exit();
      finally
        sl.Free();
      end;
    end;
  end;

  if AIsDark then
    Result := SVG_LAUNCHER_ICON_DARK
  else
    Result := SVG_LAUNCHER_ICON_LIGHT;
end;

procedure c_free(p: Pointer); cdecl; external 'c' name 'free';

function InternAtom(AConn: Pxcb_connection_t; const AName: string): Cardinal;
var
  cookie: xcb_intern_atom_cookie_t;
  reply: Pxcb_intern_atom_reply_t;
begin
  Result := 0;
  if AConn = nil then Exit;
  cookie := xcb_intern_atom(AConn, 0, Length(AName), PChar(AName));
  reply := xcb_intern_atom_reply(AConn, cookie, nil);
  if reply <> nil then
  begin
    Result := reply^.atom;
    c_free(reply);
  end;
end;

procedure TopPanelTickCallback(user_data: Pointer); cdecl;
begin
  if Assigned(user_data) then
    TShellTopPanel(user_data).Tick();
end;

// -----------------------------------------------------------------------------
// TShellTopPanel Implementation
// -----------------------------------------------------------------------------

constructor TShellTopPanel.Create(ALauncher: TShellLauncher = nil);
begin
  inherited Create();
  GTopPanelInstance := Self;
  FLauncher := ALauncher;
  FIsVisible := False;
  FShowingDesktop := False;
  FPanelHeight := 38;
  FLastClockSec := -1;
  FAnimTimerActive := False;
  FActiveApplet := pakNone;
  FTrackingActive := False;

  if FtIsLibLoaded() and Assigned(ft_screen_get_width) then
    FPanelWidth := FtApp().ScreenWidth
  else
    FPanelWidth := 1920;

  if FtIsLibLoaded() and Assigned(ft_backend_get_connection) then
  begin
    FConn := Pxcb_connection_t(ft_backend_get_connection());
    FScreen := Pxcb_screen_t(ft_backend_get_screen());
    if FScreen <> nil then
      FRootWindow := FScreen^.root
    else
      FRootWindow := 0;
  end;

  InitAtoms();

  FLastDarkMode := ShellSettings().DarkMode;
  if FtIsLibLoaded() then
    FtApp().DarkMode := ShellSettings().DarkMode;

  ShellSettings().OnDarkModeChange := @HandleSettingsDarkModeChange;
  ShellSettings().OnClockFormatChange := @HandleSettingsClockFormatChange;
  ShellSettings().OnShowDesktopChange := @HandleSettingsShowDesktopChange;

  SetupWindow();

  if FtIsLibLoaded() then
  begin
    if Assigned(ft_set_timer) then
      ft_set_timer(PANEL_TIMER_MS, @TopPanelTickCallback, Self)
    else if Assigned(ft_set_tick_callback) then
      ft_set_tick_callback(@TopPanelTickCallback, Self);
  end;
end;

destructor TShellTopPanel.Destroy();
begin
  if GTopPanelInstance = Self then
    GTopPanelInstance := nil;

  if FtIsLibLoaded() then
  begin
    if Assigned(ft_set_timer) then
      ft_set_timer(0, nil, nil)
    else if Assigned(ft_set_tick_callback) then
      ft_set_tick_callback(nil, nil);
  end;

  if Assigned(FTray) then
  begin
    FTray.Free();
    FTray := nil;
  end;

  if Assigned(FLanApplet) then
  begin
    FLanApplet.Free();
    FLanApplet := nil;
  end;

  if Assigned(FWiredApplet) then
  begin
    FWiredApplet.Free();
    FWiredApplet := nil;
  end;

  if Assigned(FBluetoothApplet) then
  begin
    FBluetoothApplet.Free();
    FBluetoothApplet := nil;
  end;

  if Assigned(FBatteryApplet) then
  begin
    FBatteryApplet.Free();
    FBatteryApplet := nil;
  end;

  if Assigned(FDisplayApplet) then
  begin
    FDisplayApplet.Free();
    FDisplayApplet := nil;
  end;

  if Assigned(FKeyboardApplet) then
  begin
    FKeyboardApplet.Free();
    FKeyboardApplet := nil;
  end;

  if Assigned(FVolumeApplet) then
  begin
    FVolumeApplet.Free();
    FVolumeApplet := nil;
  end;

  if Assigned(FClockApplet) then
  begin
    FClockApplet.Free();
    FClockApplet := nil;
  end;

  if Assigned(FSessionApplet) then
  begin
    FSessionApplet.Free();
    FSessionApplet := nil;
  end;

  if Assigned(FWorkspaceApplet) then
  begin
    FWorkspaceApplet.Free();
    FWorkspaceApplet := nil;
  end;

  if Assigned(FWindow) then
  begin
    FWindow.Free();
    FWindow := nil;
    FLauncherBtn := nil;
    FShowDesktopBtn := nil;
  end;

  inherited Destroy();
end;

procedure TShellTopPanel.HandleLauncherButtonClick(Sender: TFtButton);
begin
  if FTrackingActive then
    DismissAllApplets();
  OnLauncherClicked();
end;

procedure TShellTopPanel.HandleShowDesktopButtonClick(Sender: TFtButton);
begin
  if FTrackingActive then
    DismissAllApplets();
  ToggleShowDesktop();
end;

procedure TShellTopPanel.HandleWorkspaceButtonClick(Sender: TFtButton);
begin
  if FActiveApplet = pakWorkspace then
    DismissAllApplets()
  else
    ActivateApplet(pakWorkspace);
end;

procedure TShellTopPanel.HandleTrayLayoutChanged(Sender: TObject);
begin
  UpdateAppletPositions();
end;

procedure TShellTopPanel.UpdateAppletPositions();
var
  curX, trayW, trayX, clockW: Integer;
  showKeyboard: Boolean;
begin
  if not Assigned(FVolumeApplet) or not Assigned(FVolumeApplet.Button) then Exit;

  // 1. Rightmost anchor: Show Desktop button
  curX := FPanelWidth - TOPPANEL_RIGHT_INSET;
  if Assigned(FShowDesktopBtn) and FShowDesktopBtn.Visible then
  begin
    curX := curX - TOPPANEL_SHOW_DESKTOP_W;
    if (FShowDesktopBtn.X <> curX) or (FShowDesktopBtn.Width <> TOPPANEL_SHOW_DESKTOP_W) then
      FShowDesktopBtn.SetBounds(curX, 3, TOPPANEL_SHOW_DESKTOP_W, 32);
    curX := curX - TOPPANEL_GAP;
  end;

  // 2. Power / Session Applet
  if Assigned(FSessionApplet) and Assigned(FSessionApplet.Button) then
  begin
    curX := curX - TOPPANEL_SESSION_W;
    if (FSessionApplet.Button.X <> curX) or (FSessionApplet.Button.Width <> TOPPANEL_SESSION_W) then
      FSessionApplet.SetBounds(curX, 3, TOPPANEL_SESSION_W, 32);
    curX := curX - TOPPANEL_GAP;
  end;

  // 3. Clock Applet (Date & Time with uniform padding)
  if Assigned(FClockApplet) and Assigned(FClockApplet.Button) then
  begin
    clockW := FClockApplet.GetPreferredWidth();
    curX := curX - clockW;
    if (FClockApplet.Button.X <> curX) or (FClockApplet.Button.Width <> clockW) then
      FClockApplet.SetBounds(curX, 3, clockW, 32);
    curX := curX - TOPPANEL_GAP;
  end;

  // 4. Volume Applet
  if Assigned(FVolumeApplet) and Assigned(FVolumeApplet.Button) then
  begin
    curX := curX - TOPPANEL_VOLUME_W;
    if (FVolumeApplet.Button.X <> curX) or (FVolumeApplet.Button.Width <> TOPPANEL_VOLUME_W) then
      FVolumeApplet.SetBounds(curX, 3, TOPPANEL_VOLUME_W, 32);
  end;

  // Auto-hide keyboard applet if system tray hosts an input method client (IBus, Mozc, Fcitx, etc.)
  showKeyboard := True;
  if Assigned(FTray) and FTray.HasInputMethodClient() then
    showKeyboard := False;

  if Assigned(FKeyboardApplet) and Assigned(FKeyboardApplet.Button) then
  begin
    if showKeyboard <> FKeyboardApplet.Button.Visible then
    begin
      FKeyboardApplet.Button.Visible := showKeyboard;
      if not showKeyboard and (FActiveApplet = pakKeyboard) then
        DismissAllApplets();
    end;
  end;

  curX := FVolumeApplet.Button.X;

  if showKeyboard and Assigned(FKeyboardApplet) and Assigned(FKeyboardApplet.Button) then
  begin
    curX := curX - TOPPANEL_GAP - TOPPANEL_KEYBOARD_W;
    if (FKeyboardApplet.Button.X <> curX) or (FKeyboardApplet.Button.Width <> TOPPANEL_KEYBOARD_W) then
      FKeyboardApplet.SetBounds(curX, 3, TOPPANEL_KEYBOARD_W, 32);
  end;

  if Assigned(FDisplayApplet) and Assigned(FDisplayApplet.Button) then
  begin
    curX := curX - TOPPANEL_GAP - TOPPANEL_DISPLAY_W;
    if (FDisplayApplet.Button.X <> curX) or (FDisplayApplet.Button.Width <> TOPPANEL_DISPLAY_W) then
      FDisplayApplet.SetBounds(curX, 3, TOPPANEL_DISPLAY_W, 32);
  end;

  if Assigned(FBatteryApplet) and Assigned(FBatteryApplet.Button) then
  begin
    curX := curX - TOPPANEL_GAP - TOPPANEL_BATTERY_W;
    if (FBatteryApplet.Button.X <> curX) or (FBatteryApplet.Button.Width <> TOPPANEL_BATTERY_W) then
      FBatteryApplet.SetBounds(curX, 3, TOPPANEL_BATTERY_W, 32);
  end;

  if Assigned(FBluetoothApplet) and Assigned(FBluetoothApplet.Button) then
  begin
    curX := curX - TOPPANEL_GAP - TOPPANEL_BLUETOOTH_W;
    if (FBluetoothApplet.Button.X <> curX) or (FBluetoothApplet.Button.Width <> TOPPANEL_BLUETOOTH_W) then
      FBluetoothApplet.SetBounds(curX, 3, TOPPANEL_BLUETOOTH_W, 32);
  end;

  if Assigned(FWiredApplet) and Assigned(FWiredApplet.Button) then
  begin
    curX := curX - TOPPANEL_GAP - TOPPANEL_WIRED_W;
    if (FWiredApplet.Button.X <> curX) or (FWiredApplet.Button.Width <> TOPPANEL_WIRED_W) then
      FWiredApplet.SetBounds(curX, 3, TOPPANEL_WIRED_W, 32);
  end;

  if Assigned(FLanApplet) and Assigned(FLanApplet.Button) then
  begin
    curX := curX - TOPPANEL_GAP - TOPPANEL_LAN_W;
    if (FLanApplet.Button.X <> curX) or (FLanApplet.Button.Width <> TOPPANEL_LAN_W) then
      FLanApplet.SetBounds(curX, 3, TOPPANEL_LAN_W, 32);
  end;

  if Assigned(FTray) then
  begin
    trayW := FTray.Width;
    if Assigned(FLanApplet) and Assigned(FLanApplet.Button) then
      trayX := FLanApplet.Button.X - TOPPANEL_TRAY_GAP - trayW
    else
      trayX := curX - TOPPANEL_TRAY_GAP - trayW;
    FTray.SetPosition(trayX, (FPanelHeight - FTray.IconSize) div 2);
  end;
end;

procedure TShellTopPanel.HandleVolumeButtonClick(Sender: TFtButton);
begin
  if FActiveApplet = pakVolume then
    DismissAllApplets()
  else
    ActivateApplet(pakVolume);
end;

procedure TShellTopPanel.HandleVolumeButtonHover(Sender: TFtButton; Hovered: Boolean);
begin
  if Hovered and FTrackingActive and (FActiveApplet <> pakVolume) then
    ActivateApplet(pakVolume);
end;

procedure TShellTopPanel.HandleClockButtonClick(Sender: TFtButton);
begin
  if FActiveApplet = pakClock then
    DismissAllApplets()
  else
    ActivateApplet(pakClock);
end;

procedure TShellTopPanel.HandleClockButtonHover(Sender: TFtButton; Hovered: Boolean);
begin
  if Hovered and FTrackingActive and (FActiveApplet <> pakClock) then
    ActivateApplet(pakClock);
end;

procedure TShellTopPanel.HandleSessionButtonClick(Sender: TFtButton);
begin
  if FActiveApplet = pakSession then
    DismissAllApplets()
  else
    ActivateApplet(pakSession);
end;

procedure TShellTopPanel.HandleSessionButtonHover(Sender: TFtButton; Hovered: Boolean);
begin
  if Hovered and FTrackingActive and (FActiveApplet <> pakSession) then
    ActivateApplet(pakSession);
end;

procedure TShellTopPanel.HandleBatteryButtonClick(Sender: TFtButton);
begin
  if FActiveApplet = pakBattery then
    DismissAllApplets()
  else
    ActivateApplet(pakBattery);
end;

procedure TShellTopPanel.HandleBatteryButtonHover(Sender: TFtButton; Hovered: Boolean);
begin
  if Hovered and FTrackingActive and (FActiveApplet <> pakBattery) then
    ActivateApplet(pakBattery);
end;

procedure TShellTopPanel.HandleBluetoothButtonClick(Sender: TFtButton);
begin
  if FActiveApplet = pakBluetooth then
    DismissAllApplets()
  else
    ActivateApplet(pakBluetooth);
end;

procedure TShellTopPanel.HandleBluetoothButtonHover(Sender: TFtButton; Hovered: Boolean);
begin
  if Hovered and FTrackingActive and (FActiveApplet <> pakBluetooth) then
    ActivateApplet(pakBluetooth);
end;

procedure TShellTopPanel.HandleWiredButtonClick(Sender: TFtButton);
begin
  if FActiveApplet = pakWired then
    DismissAllApplets()
  else
    ActivateApplet(pakWired);
end;

procedure TShellTopPanel.HandleWiredButtonHover(Sender: TFtButton; Hovered: Boolean);
begin
  if Hovered and FTrackingActive and (FActiveApplet <> pakWired) then
    ActivateApplet(pakWired);
end;

procedure TShellTopPanel.HandleLanButtonClick(Sender: TFtButton);
begin
  if FActiveApplet = pakLan then
    DismissAllApplets()
  else
    ActivateApplet(pakLan);
end;

procedure TShellTopPanel.HandleLanButtonHover(Sender: TFtButton; Hovered: Boolean);
begin
  if Hovered and FTrackingActive and (FActiveApplet <> pakLan) then
    ActivateApplet(pakLan);
end;

procedure TShellTopPanel.HandleKeyboardButtonClick(Sender: TFtButton);
begin
  if not Assigned(FKeyboardApplet) or not Assigned(FKeyboardApplet.Button) or not FKeyboardApplet.Button.Visible then Exit;
  if FActiveApplet = pakKeyboard then
    DismissAllApplets()
  else
    ActivateApplet(pakKeyboard);
end;

procedure TShellTopPanel.HandleKeyboardButtonHover(Sender: TFtButton; Hovered: Boolean);
begin
  if not Assigned(FKeyboardApplet) or not Assigned(FKeyboardApplet.Button) or not FKeyboardApplet.Button.Visible then Exit;
  if Hovered and FTrackingActive and (FActiveApplet <> pakKeyboard) then
    ActivateApplet(pakKeyboard);
end;

procedure TShellTopPanel.HandleDisplayButtonClick(Sender: TFtButton);
begin
  if FActiveApplet = pakDisplay then
    DismissAllApplets()
  else
    ActivateApplet(pakDisplay);
end;

procedure TShellTopPanel.HandleDisplayButtonHover(Sender: TFtButton; Hovered: Boolean);
begin
  if Hovered and FTrackingActive and (FActiveApplet <> pakDisplay) then
    ActivateApplet(pakDisplay);
end;

procedure TShellTopPanel.HandleAppletDismiss(Sender: TObject);
begin
  DismissAllApplets();
end;

procedure TShellTopPanel.CloseAllApplets();
begin
  if Assigned(FVolumeApplet) and FVolumeApplet.IsPopupOpen() then
    FVolumeApplet.HidePopup();

  if Assigned(FKeyboardApplet) and FKeyboardApplet.IsPopupOpen() then
    FKeyboardApplet.HidePopup();

  if Assigned(FDisplayApplet) and FDisplayApplet.IsPopupOpen() then
    FDisplayApplet.HidePopup();

  if Assigned(FClockApplet) and FClockApplet.IsPopupOpen() then
    FClockApplet.HidePopup();

  if Assigned(FSessionApplet) and FSessionApplet.IsPopupOpen() then
    FSessionApplet.HidePopup();

  if Assigned(FBatteryApplet) and FBatteryApplet.IsPopupOpen() then
    FBatteryApplet.HidePopup();

  if Assigned(FBluetoothApplet) and FBluetoothApplet.IsPopupOpen() then
    FBluetoothApplet.HidePopup();

  if Assigned(FWiredApplet) and FWiredApplet.IsPopupOpen() then
    FWiredApplet.HidePopup();

  if Assigned(FLanApplet) and FLanApplet.IsPopupOpen() then
    FLanApplet.HidePopup();

  if Assigned(FWorkspaceApplet) and FWorkspaceApplet.IsPopupOpen() then
    FWorkspaceApplet.HidePopup();
end;

procedure TShellTopPanel.DismissAllApplets();
begin
  CloseAllApplets();
  FActiveApplet := pakNone;
  FTrackingActive := False;
  UpdateButtonStates();
end;

procedure TShellTopPanel.ActivateApplet(AKind: TPanelAppletKind);
begin
  CloseAllApplets();
  FActiveApplet := AKind;
  FTrackingActive := (AKind <> pakNone);

  case AKind of
    pakVolume:
      if Assigned(FVolumeApplet) then
        FVolumeApplet.ShowPopup();
    pakKeyboard:
      if Assigned(FKeyboardApplet) and Assigned(FKeyboardApplet.Button) and FKeyboardApplet.Button.Visible then
        FKeyboardApplet.ShowPopup();
    pakDisplay:
      if Assigned(FDisplayApplet) then
        FDisplayApplet.ShowPopup();
    pakClock:
      if Assigned(FClockApplet) then
        FClockApplet.ShowPopup();
    pakSession:
      if Assigned(FSessionApplet) then
        FSessionApplet.ShowPopup();
    pakBattery:
      if Assigned(FBatteryApplet) then
        FBatteryApplet.ShowPopup();
    pakBluetooth:
      if Assigned(FBluetoothApplet) then
        FBluetoothApplet.ShowPopup();
    pakWired:
      if Assigned(FWiredApplet) then
        FWiredApplet.ShowPopup();
    pakLan:
      if Assigned(FLanApplet) then
        FLanApplet.ShowPopup();
    pakWorkspace:
      if Assigned(FWorkspaceApplet) then
        FWorkspaceApplet.ShowPopup();
  end;

  UpdateButtonStates();
end;

procedure TShellTopPanel.UpdateButtonStates();
begin
  if Assigned(FVolumeApplet) and Assigned(FVolumeApplet.Button) then
    FVolumeApplet.Button.Toggled := (FActiveApplet = pakVolume);

  if Assigned(FKeyboardApplet) and Assigned(FKeyboardApplet.Button) then
    FKeyboardApplet.Button.Toggled := (FActiveApplet = pakKeyboard) and FKeyboardApplet.Button.Visible;

  if Assigned(FDisplayApplet) and Assigned(FDisplayApplet.Button) then
    FDisplayApplet.Button.Toggled := (FActiveApplet = pakDisplay);

  if Assigned(FClockApplet) and Assigned(FClockApplet.Button) then
    FClockApplet.Button.Toggled := (FActiveApplet = pakClock);

  if Assigned(FSessionApplet) and Assigned(FSessionApplet.Button) then
    FSessionApplet.Button.Toggled := (FActiveApplet = pakSession);

  if Assigned(FBatteryApplet) and Assigned(FBatteryApplet.Button) then
    FBatteryApplet.Button.Toggled := (FActiveApplet = pakBattery);

  if Assigned(FBluetoothApplet) and Assigned(FBluetoothApplet.Button) then
    FBluetoothApplet.Button.Toggled := (FActiveApplet = pakBluetooth);

  if Assigned(FWiredApplet) and Assigned(FWiredApplet.Button) then
    FWiredApplet.Button.Toggled := (FActiveApplet = pakWired);

  if Assigned(FLanApplet) and Assigned(FLanApplet.Button) then
    FLanApplet.Button.Toggled := (FActiveApplet = pakLan);

  if Assigned(FWorkspaceApplet) and Assigned(FWorkspaceApplet.Button) then
    FWorkspaceApplet.Button.Toggled := (FActiveApplet = pakWorkspace);
end;

function TShellTopPanel.GetClockWidget(): TFtWidget;
begin
  if Assigned(FClockApplet) then
    Result := FClockApplet.Button
  else
    Result := nil;
end;

procedure TShellTopPanel.InitAtoms();
begin
  if FConn = nil then Exit;
  FAtomNetShowingDesktop := InternAtom(FConn, '_NET_SHOWING_DESKTOP');
  FAtomSamarindaTheme := InternAtom(FConn, '_SAMARINDA_THEME');
  FAtomSamarindaThemeDark := InternAtom(FConn, '_SAMARINDA_THEME_DARK');
  FAtomNetWmTheme := InternAtom(FConn, '_NET_WM_THEME');
  PublishThemeToRoot(ShellSettings().DarkMode);
end;

procedure TShellTopPanel.PublishThemeToRoot(ADarkMode: Boolean);
var
  themeStr: string;
  darkVal: Cardinal;
begin
  if (FConn = nil) or (FRootWindow = 0) then Exit;

  if ADarkMode then
  begin
    themeStr := 'dark';
    darkVal := 1;
  end
  else
  begin
    themeStr := 'light';
    darkVal := 0;
  end;

  if FAtomSamarindaTheme <> 0 then
    xcb_change_property(FConn, XCB_PROP_MODE_REPLACE, FRootWindow,
                        FAtomSamarindaTheme, XCB_ATOM_STRING, 8,
                        Length(themeStr), PChar(themeStr));

  if FAtomSamarindaThemeDark <> 0 then
    xcb_change_property(FConn, XCB_PROP_MODE_REPLACE, FRootWindow,
                        FAtomSamarindaThemeDark, XCB_ATOM_CARDINAL, 32,
                        1, @darkVal);

  if FAtomNetWmTheme <> 0 then
    xcb_change_property(FConn, XCB_PROP_MODE_REPLACE, FRootWindow,
                        FAtomNetWmTheme, XCB_ATOM_STRING, 8,
                        Length(themeStr), PChar(themeStr));

  xcb_flush(FConn);
end;

procedure TShellTopPanel.SetupWindow();
var
  py: Integer;
begin
  if not FtIsLibLoaded() then Exit;

  py := PanelY();
  FWindow := TFtWindow.Create(FPanelWidth, FPanelHeight, 'shellsama-top-panel');
  if FWindow = nil then Exit;

  FWindow.WindowType := ftwtDock;
  FWindow.Borderless := True;
  FWindow.SkipTaskbar := True;
  FWindow.SetPosition(0, py);
  FWindow.BackgroundOpacity := 0.50;

  // Reserve top screen space via _NET_WM_STRUT & _NET_WM_STRUT_PARTIAL
  FWindow.SetStrutPartial(
    0, 0, FPanelHeight, 0,
    0, 0, 0, 0,
    0, FPanelWidth - 1, 0, 0
  );

  // 1. Launcher button on the left
  FLauncherBtn := TFtButton.Create(FWindow, 6, 3, 80, 32, 'Find');
  FLauncherBtn.IsToggle := True;
  FLauncherBtn.Flat := True;
  FLauncherBtn.CornerRadius := 6.0;
  FLauncherBtn.IconPosition := ftipLeft;
  FLauncherBtn.SetIconSize(22, 22);
  FLauncherBtn.IconGap := 6;
  FLauncherBtn.OnClick := @HandleLauncherButtonClick;

  // 1b. Task View / Virtual Desktops button
  FWorkspaceApplet := TShellWorkspaceApplet.Create(FWindow, 90, 3, 36, 32);
  FWorkspaceApplet.Button.OnClick := @HandleWorkspaceButtonClick;
  FWorkspaceApplet.OnDismiss := @HandleAppletDismiss;

  // 2. Show Desktop button on the extreme right
  FShowDesktopBtn := TFtButton.Create(FWindow,
    FPanelWidth - TOPPANEL_RIGHT_INSET - TOPPANEL_SHOW_DESKTOP_W,
    3, TOPPANEL_SHOW_DESKTOP_W, 32, '');
  FShowDesktopBtn.Flat := True;
  FShowDesktopBtn.CornerRadius := 6.0;
  FShowDesktopBtn.IconPosition := ftipOnly;
  FShowDesktopBtn.SetIconSize(18, 18);
  FShowDesktopBtn.OnClick := @HandleShowDesktopButtonClick;
  FShowDesktopBtn.Visible := ShellSettings().ShowDesktopButton;

  // 3. Power / Session Applet (Shutdown button)
  FSessionApplet := TShellSessionApplet.Create(FWindow,
    FPanelWidth - TOPPANEL_RIGHT_INSET - TOPPANEL_SHOW_DESKTOP_W - TOPPANEL_GAP - TOPPANEL_SESSION_W,
    3, TOPPANEL_SESSION_W, 32);
  FSessionApplet.Button.OnClick := @HandleSessionButtonClick;
  FSessionApplet.Button.OnHover := @HandleSessionButtonHover;

  // 4. Clock Applet (Date & Time + Calendar)
  FClockApplet := TShellClockApplet.Create(FWindow,
    FPanelWidth - TOPPANEL_RIGHT_INSET - TOPPANEL_SHOW_DESKTOP_W - TOPPANEL_GAP - TOPPANEL_SESSION_W - TOPPANEL_GAP - TOPPANEL_CLOCK_W,
    3, TOPPANEL_CLOCK_W, 32);
  FClockApplet.Button.OnClick := @HandleClockButtonClick;
  FClockApplet.Button.OnHover := @HandleClockButtonHover;
  FClockApplet.OnDismiss := @HandleAppletDismiss;

  // 5. Volume Applet
  FVolumeApplet := TShellVolumeApplet.Create(FWindow,
    FPanelWidth - TOPPANEL_RIGHT_INSET - TOPPANEL_SHOW_DESKTOP_W - TOPPANEL_GAP - TOPPANEL_SESSION_W - TOPPANEL_GAP - TOPPANEL_CLOCK_W - TOPPANEL_GAP - TOPPANEL_VOLUME_W,
    3, TOPPANEL_VOLUME_W, 32);
  FVolumeApplet.Button.OnClick := @HandleVolumeButtonClick;
  FVolumeApplet.Button.OnHover := @HandleVolumeButtonHover;
  FVolumeApplet.OnDismiss := @HandleAppletDismiss;

  // 6. Keyboard Applet (Input Method / Mozc)
  FKeyboardApplet := TShellKeyboardApplet.Create(FWindow,
    FVolumeApplet.Button.X - TOPPANEL_GAP - TOPPANEL_KEYBOARD_W,
    3, TOPPANEL_KEYBOARD_W, 32);
  FKeyboardApplet.Button.OnClick := @HandleKeyboardButtonClick;
  FKeyboardApplet.Button.OnHover := @HandleKeyboardButtonHover;
  FKeyboardApplet.OnDismiss := @HandleAppletDismiss;

  // 7. Display Applet (Monitors / External Displays)
  FDisplayApplet := TShellDisplayApplet.Create(FWindow,
    FKeyboardApplet.Button.X - TOPPANEL_GAP - TOPPANEL_DISPLAY_W,
    3, TOPPANEL_DISPLAY_W, 32);
  FDisplayApplet.Button.OnClick := @HandleDisplayButtonClick;
  FDisplayApplet.Button.OnHover := @HandleDisplayButtonHover;
  FDisplayApplet.OnDismiss := @HandleAppletDismiss;

  // 8. Battery Applet
  FBatteryApplet := TShellBatteryApplet.Create(FWindow,
    FDisplayApplet.Button.X - TOPPANEL_GAP - TOPPANEL_BATTERY_W,
    3, TOPPANEL_BATTERY_W, 32);
  FBatteryApplet.Button.OnClick := @HandleBatteryButtonClick;
  FBatteryApplet.Button.OnHover := @HandleBatteryButtonHover;
  FBatteryApplet.OnDismiss := @HandleAppletDismiss;

  // 7. Bluetooth Applet
  FBluetoothApplet := TShellBluetoothApplet.Create(FWindow,
    FBatteryApplet.Button.X - TOPPANEL_GAP - TOPPANEL_BLUETOOTH_W,
    3, TOPPANEL_BLUETOOTH_W, 32);
  FBluetoothApplet.Button.OnClick := @HandleBluetoothButtonClick;
  FBluetoothApplet.Button.OnHover := @HandleBluetoothButtonHover;
  FBluetoothApplet.OnDismiss := @HandleAppletDismiss;

  // 8. Wired Applet
  FWiredApplet := TShellWiredApplet.Create(FWindow,
    FBluetoothApplet.Button.X - TOPPANEL_GAP - TOPPANEL_WIRED_W,
    3, TOPPANEL_WIRED_W, 32);
  FWiredApplet.Button.OnClick := @HandleWiredButtonClick;
  FWiredApplet.Button.OnHover := @HandleWiredButtonHover;
  FWiredApplet.OnDismiss := @HandleAppletDismiss;

  // 9. LAN / Wi-Fi Applet
  FLanApplet := TShellLanApplet.Create(FWindow,
    FWiredApplet.Button.X - TOPPANEL_GAP - TOPPANEL_LAN_W,
    3, TOPPANEL_LAN_W, 32);
  FLanApplet.Button.OnClick := @HandleLanButtonClick;
  FLanApplet.Button.OnHover := @HandleLanButtonHover;
  FLanApplet.OnDismiss := @HandleAppletDismiss;

  // 10. System Tray Host
  FTray := TShellSystemTray.Create(FWindow, 0);
  FTray.IconSize := 22;
  FTray.IconGap := 4;
  FTray.StartY := (FPanelHeight - FTray.IconSize) div 2;
  FTray.OnLayoutChanged := @HandleTrayLayoutChanged;
  FTray.ClaimSelection();
  UpdateAppletPositions();

  ApplyThemeStyle();
  UpdateClock();
end;

function TShellTopPanel.PanelX(): Integer;
begin
  Result := 0;
end;

function TShellTopPanel.PanelY(): Integer;
begin
  Result := 0;
end;

function TShellTopPanel.PanelWidth(): Integer;
begin
  Result := FPanelWidth;
end;

function TShellTopPanel.PanelHeight(): Integer;
begin
  Result := FPanelHeight;
end;

function TShellTopPanel.GetBackgroundOpacity(): Double;
begin
  if Assigned(FWindow) then
    Result := FWindow.BackgroundOpacity
  else
    Result := 0.50;
end;

procedure TShellTopPanel.SetBackgroundOpacity(AValue: Double);
begin
  if Assigned(FWindow) then
    FWindow.BackgroundOpacity := AValue;
end;

procedure TShellTopPanel.Show();
begin
  if FWindow = nil then Exit;
  FWindow.Show();
  FIsVisible := True;
  UpdateClock();
end;

procedure TShellTopPanel.Hide();
begin
  if FWindow = nil then Exit;
  FWindow.Hide();
  FIsVisible := False;
end;

procedure TShellTopPanel.UpdateClock();
begin
  if Assigned(FClockApplet) then
    FClockApplet.UpdateClock();
end;

procedure TShellTopPanel.ApplyThemeStyle();
var
  isDark: Boolean;
begin
  if FtIsLibLoaded() then
    isDark := FtApp().DarkMode
  else
    isDark := ShellSettings().DarkMode;

  FLastDarkMode := isDark;

  if Assigned(FLauncherBtn) then
    FLauncherBtn.SetIconSVG(ResolveLauncherIconSVG(isDark));

  if Assigned(FWorkspaceApplet) then
    FWorkspaceApplet.ApplyThemeStyle();

  if Assigned(FShowDesktopBtn) then
    FShowDesktopBtn.SetIconSVG(GetDesktopIconSVG(isDark));

  if Assigned(FVolumeApplet) then
    FVolumeApplet.ApplyThemeStyle();

  if Assigned(FKeyboardApplet) then
    FKeyboardApplet.ApplyThemeStyle();

  if Assigned(FDisplayApplet) then
    FDisplayApplet.ApplyThemeStyle();

  if Assigned(FBatteryApplet) then
    FBatteryApplet.ApplyThemeStyle();

  if Assigned(FBluetoothApplet) then
    FBluetoothApplet.ApplyThemeStyle();

  if Assigned(FWiredApplet) then
    FWiredApplet.ApplyThemeStyle();

  if Assigned(FLanApplet) then
    FLanApplet.ApplyThemeStyle();

  if Assigned(FClockApplet) then
    FClockApplet.ApplyThemeStyle();

  if Assigned(FSessionApplet) then
    FSessionApplet.ApplyThemeStyle();

  if Assigned(FWindow) then
    FWindow.Invalidate();
end;

procedure TShellTopPanel.Tick();
begin
  UpdateClock();

  if Assigned(GlobalLockScreen) and GlobalLockScreen.IsLocked then
    GlobalLockScreen.Tick();

  if Assigned(FVolumeApplet) then
    FVolumeApplet.Tick();
  if Assigned(FKeyboardApplet) then
    FKeyboardApplet.Tick();
  if Assigned(FDisplayApplet) then
    FDisplayApplet.Tick();
  if Assigned(FBatteryApplet) then
    FBatteryApplet.Tick();
  if Assigned(FBluetoothApplet) then
    FBluetoothApplet.Tick();
  if Assigned(FWiredApplet) then
    FWiredApplet.Tick();
  if Assigned(FLanApplet) then
    FLanApplet.Tick();
  if Assigned(FWorkspaceApplet) then
    FWorkspaceApplet.Tick();

  UpdateAppletPositions();

  // If tracking mode is active, monitor whether the active popup was closed externally
  if FTrackingActive then
  begin
    case FActiveApplet of
      pakWorkspace:
        if Assigned(FWorkspaceApplet) and not FWorkspaceApplet.IsPopupOpen() then
          DismissAllApplets();
      pakVolume:
        if Assigned(FVolumeApplet) and not FVolumeApplet.IsPopupOpen() then
          DismissAllApplets();
      pakKeyboard:
        if Assigned(FKeyboardApplet) and not FKeyboardApplet.IsPopupOpen() then
          DismissAllApplets();
      pakDisplay:
        if Assigned(FDisplayApplet) and not FDisplayApplet.IsPopupOpen() then
          DismissAllApplets();
      pakClock:
        if Assigned(FClockApplet) and not FClockApplet.IsPopupOpen() then
          DismissAllApplets();
      pakSession:
        if Assigned(FSessionApplet) and not FSessionApplet.IsPopupOpen() then
          DismissAllApplets();
      pakBattery:
        if Assigned(FBatteryApplet) and not FBatteryApplet.IsPopupOpen() then
          DismissAllApplets();
      pakBluetooth:
        if Assigned(FBluetoothApplet) and not FBluetoothApplet.IsPopupOpen() then
          DismissAllApplets();
      pakWired:
        if Assigned(FWiredApplet) and not FWiredApplet.IsPopupOpen() then
          DismissAllApplets();
      pakLan:
        if Assigned(FLanApplet) and not FLanApplet.IsPopupOpen() then
          DismissAllApplets();
    end;
  end;

  // Sync launcher button toggled state
  if Assigned(FLauncherBtn) and Assigned(FLauncher) then
    FLauncherBtn.Toggled := FLauncher.IsVisible;

  // Drive the launcher's scroll animation, and switch the panel's own timer to frame rate
  // while that animation is in flight. Reverts to the idle interval as soon as it settles.
  if Assigned(FLauncher) and FLauncher.IsVisible then
    FLauncher.Tick();

  if (Assigned(GBottomPanelInstance) and GBottomPanelInstance.IsAnimating()) or
     (Assigned(FLauncher) and FLauncher.IsVisible and FLauncher.IsAnimating) then
  begin
    if not FAnimTimerActive then
    begin
      FAnimTimerActive := True;
      if Assigned(ft_set_timer) then
        ft_set_timer(PANEL_ANIM_TIMER_MS, @TopPanelTickCallback, Self);
    end;
  end
  else if FAnimTimerActive then
  begin
    FAnimTimerActive := False;
    if Assigned(ft_set_timer) then
      ft_set_timer(PANEL_TIMER_MS, @TopPanelTickCallback, Self);
  end;

  // Check for settings updates from configsama
  ShellSettings().CheckReload();

  if FtIsLibLoaded() and (FtApp().DarkMode <> FLastDarkMode) then
    ApplyThemeStyle();

  // Also drive the bottom panel if active
  if Assigned(GBottomPanelInstance) then
    GBottomPanelInstance.Tick();
end;

procedure TShellTopPanel.HandleSettingsDarkModeChange(Sender: TObject);
begin
  if FtIsLibLoaded() then
    FtApp().DarkMode := ShellSettings().DarkMode;
  PublishThemeToRoot(ShellSettings().DarkMode);
  ApplyThemeStyle();
  if Assigned(FLauncher) and Assigned(FLauncher.Window) then
    FLauncher.Window.Invalidate();
  if Assigned(GBottomPanelInstance) then
    GBottomPanelInstance.ApplyThemeStyle();
end;

procedure TShellTopPanel.HandleSettingsClockFormatChange(Sender: TObject);
begin
  if Assigned(FClockApplet) then
  begin
    FClockApplet.UpdateClock();
    UpdateAppletPositions();
  end;
end;

procedure TShellTopPanel.HandleSettingsShowDesktopChange(Sender: TObject);
begin
  if Assigned(FShowDesktopBtn) then
  begin
    FShowDesktopBtn.Visible := ShellSettings().ShowDesktopButton;
    UpdateAppletPositions();
    if Assigned(FWindow) then
      FWindow.Invalidate();
  end;
end;

procedure TShellTopPanel.ToggleShowDesktop();
var
  newVal: Cardinal;
  event: xcb_client_message_event_t;
  data32: PCardinalArray;
begin
  if (FConn = nil) or (FAtomNetShowingDesktop = 0) then Exit;

  FShowingDesktop := not FShowingDesktop;
  if FShowingDesktop then newVal := 1 else newVal := 0;

  FillChar(event, SizeOf(event), 0);
  event.response_type := XCB_CLIENT_MESSAGE;
  event.format := 32;
  event.window := FRootWindow;
  event.type_ := FAtomNetShowingDesktop;
  data32 := PCardinalArray(@event.data.raw[0]);
  data32^[0] := newVal;

  xcb_send_event(
    FConn,
    0,
    FRootWindow,
    XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT or XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
    PChar(@event)
  );
  xcb_flush(FConn);
end;

procedure TShellTopPanel.OnLauncherClicked();
begin
  if Assigned(FLauncher) then
    FLauncher.Toggle();
  if Assigned(FLauncherBtn) and Assigned(FLauncher) then
    FLauncherBtn.Toggled := FLauncher.IsVisible;
end;

end.
