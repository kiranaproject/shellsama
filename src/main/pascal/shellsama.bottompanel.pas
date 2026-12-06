{ Unit ShellSama.BottomPanel — Desktop Bottom Panel & Taskbar for Samarinda DE }

unit ShellSama.BottomPanel;

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}

interface

uses
  Classes, SysUtils, Math,
  Floria.XCB,
  ftpas.api, ftpas.types, ftpas,
  ShellSama.DesktopApps,
  ShellSama.Launcher;

type
  PCardinalArray = ^TCardinalArray;
  TCardinalArray = array[0..4] of Cardinal;

  TWindowIdArray = array of Cardinal;

  TWindowIconItem = record
    Window: Cardinal;
    Bitmap: TFtBitmap;
  end;

  TTaskItem = record
    Window     : Cardinal;
    Title      : string;
    IsActive   : Boolean;
    IsMinimized: Boolean;
    IsMaximized: Boolean;
    Button     : TFtButton;
    // Per-task context menu. One menu per task rather than one shared menu,
    // because the toolkit pops a widget's own menu and offers no hook before it
    // opens: a shared menu could not tell which task was right-clicked, and
    // OnPress only fires for the left button, so it is not a usable hook either.
    Menu       : TFtContextMenu;
    MenuMinimize: TFtMenuItem;
    MenuMaximize: TFtMenuItem;
    MenuClose   : TFtMenuItem;
  end;

  // A shell surface that lists tasks: the bottom taskbar and the dock both are
  // one. The EWMH plumbing below (client list, titles, icons, state, window
  // actions) is identical between them and is several hundred lines; a dock
  // implemented as a copy would drift from the taskbar the first time either
  // changed.
  TShellTaskSurface = class
  protected
    FWindow         : TFtWindow;
    FLauncher       : TShellLauncher;
    FIsVisible      : Boolean;
    FPanelHeight    : Integer;
    FPanelWidth     : Integer;

    FTasks          : array of TTaskItem;
    FActiveWindow   : Cardinal;
    FLastActiveWin  : Cardinal;
    // Window-id signature of the task set as of the last refresh. Lets Tick notice
    // a window appearing or disappearing without a full query every tick.
    FLastTaskSignature : AnsiString;

    // XCB connection details
    FConn           : Pxcb_connection_t;
    FScreen         : Pxcb_screen_t;
    FRootWindow     : Cardinal;

    // Cached EWMH atoms
    FAtomNetClientList        : Cardinal;
    FAtomNetActiveWindow      : Cardinal;
    FAtomNetWmName            : Cardinal;
    FAtomNetWmIcon            : Cardinal;
    FAtomNetWmState           : Cardinal;
    FAtomNetWmStateHidden     : Cardinal;
    FAtomNetWmStateMaxVert    : Cardinal;
    FAtomNetWmStateMaxHorz    : Cardinal;
    FAtomNetCloseWindow       : Cardinal;
    FAtomNetWmStateSkipTaskbar: Cardinal;
    FAtomNetWmWindowType      : Cardinal;
    FAtomNetWmWindowTypeDock  : Cardinal;
    FAtomNetWmWindowTypeDesk  : Cardinal;
    FAtomNetWmWindowTypeSplash: Cardinal;
    FAtomNetWmWindowTypeUtil  : Cardinal;
    FAtomNetWmWindowTypeTool  : Cardinal;
    FAtomNetWmWindowTypeMenu  : Cardinal;
    FAtomNetWmWindowTypeTip   : Cardinal;
    FAtomUtf8String           : Cardinal;
    FAtomWMChangeState        : Cardinal;
    FAtomWMName               : Cardinal;
    FAtomWMClass              : Cardinal;
    FAtomNetWmPid             : Cardinal;
    FAtomNetWmIconGeometry    : Cardinal;
    FAtomNetCurrentDesktop    : Cardinal;
    FAtomNetWmDesktop         : Cardinal;
    FCurrentDesktop           : Cardinal;

    // Window icon cache
    FWindowIconCache          : array of TWindowIconItem;



    // Task context menu
  protected
    procedure InitAtoms();
    procedure SetupWindow(); virtual;
    // Lays out one button per task. Virtual so a different presentation (icons
    // only, centred, no captions) can replace it without touching the task model.
    procedure LayoutButtons(); virtual;
    function QueryClientList(): TWindowIdArray;
    function QueryActiveWindow(): Cardinal;
    function QueryCurrentDesktop(): Cardinal;
    function QueryWindowDesktop(AWin: Cardinal): Cardinal;
    function QueryWindowTitle(AWin: Cardinal): string;
    function QueryWindowPid(AWin: Cardinal): Cardinal;
    // WM_CLASS for a window, as (instance, class). Empty strings when absent. Used to
    // decide which application a window belongs to.
    procedure QueryWindowClass(AWin: Cardinal; out AResName, AResClass: string);
    function ShouldShowTask(AWin: Cardinal): Boolean;
    function IsWindowMinimized(AWin: Cardinal): Boolean;
    function IsWindowMaximized(AWin: Cardinal): Boolean;
    procedure HandleTaskButtonClick(Sender: TObject); virtual;

    // Window title, so a dock is identifiable in a window list.
    function WindowTitle(): string; virtual;

    // How much screen the top panel reserves. Anything anchored above the dock must not
    // slide under it.
    function TopInset(): Integer;


  private
    procedure BuildTaskMenu(var ATask: TTaskItem);
    procedure HandleTaskMenuMinimize(Sender: TObject);
    procedure HandleTaskMenuMaximize(Sender: TObject);
    procedure HandleTaskMenuClose(Sender: TObject);
  protected
    // Refreshes a window menu's captions from the window's current state. Captions
    // rather than Enabled, because the toolkit paints enabled and disabled items
    // identically, so a disabled item looks clickable and then does nothing.
    procedure UpdateTaskMenuState(var ATask: TTaskItem);
    // Adds the three window actions to AMenu, each tagged with AWin so one handler shape
    // serves every window. Shared with the dock's preview tiles, which offer the same
    // actions for the same reasons.
    procedure AddWindowActions(AMenu: TFtContextMenu; AWin: Cardinal);
    // Locates one of the actions AddWindowActions added, by caption.
    function FindWindowAction(AMenu: TFtContextMenu; const ACaption: string): TFtMenuItem;
    // Called after one of the window actions has run. A subclass that presents those
    // actions somewhere transient -- the dock's preview popup -- closes that surface
    // here. Minimizing does not change the client list, so nothing else would notice.
    procedure WindowActionPerformed(AWin: Cardinal); virtual;
  public
    // Resize and reposition without destroying the window. Recreating it would drop
    // its strut and make every maximized client flash until the new one mapped.
    procedure ResizeWindow(AWidth, AHeight: Integer; AX: Integer = 0); virtual;

    // AWidth/AHeight of 0 mean "the taskbar's own geometry". A dock passes its own,
    // because the toolkit fixes a window's size at creation and offers no resize.
    constructor Create(ALauncher: TShellLauncher = nil;
                       APanelWidth: Integer = 0; APanelHeight: Integer = 0);
    destructor Destroy(); override;

    procedure Show();
    procedure Hide();
    procedure RefreshTasks();
    // Called on the panel timer. Virtual so a subclass can do per-tick work of its
    // own after the task list is up to date.
    procedure Tick(); virtual;
    // Cheap signature of the current task set, so the panel can notice a window
    // appearing or disappearing without a full refresh.
    function TaskSetSignature(): AnsiString;

    function QueryWindowIcon(AWin: Cardinal; APreferredSize: Integer = 18): TFtBitmap;
    function GetOrLoadWindowIcon(AWin: Cardinal; APreferredSize: Integer = 18): TFtBitmap;

    procedure ActivateWindow(AWin: Cardinal);
    procedure MinimizeWindow(AWin: Cardinal);
    procedure UnminimizeWindow(AWin: Cardinal);
    procedure MaximizeWindow(AWin: Cardinal);
    procedure RestoreWindow(AWin: Cardinal);
    procedure CloseWindow(AWin: Cardinal);
    procedure OnTaskClicked(AWin: Cardinal);
    procedure SetWindowIconGeometry(AWin: Cardinal; AX, AY, AWidth, AHeight: Integer);
    procedure ClearWindowIconGeometry(AWin: Cardinal);

    // Virtual: the base class calls these when it sets the window up, so a
    // subclass with different geometry (a dock) must be able to answer for itself.
    function PanelX(): Integer; virtual;
    function PanelY(): Integer; virtual;
    function PanelWidth(): Integer; virtual;
    function PanelHeight(): Integer; virtual;
    function ComputeStrutBottom(): Integer; virtual;
    function ComputeStrutLeft(): Integer; virtual;
    function ComputeStrutRight(): Integer; virtual;
    function IsAnimating(): Boolean; virtual;
    procedure UpdateStruts(); virtual;
    procedure ApplyThemeStyle(); virtual;
    function GetTaskCount(): Integer;
    // Window id at a task slot. The dock groups these by application.
    function GetTaskWindow(AIndex: Integer): Cardinal;
    function GetIconCacheCount(): Integer;
    function GetTaskIcon(AIndex: Integer): TFtBitmap;
    function GetBackgroundOpacity(): Double;
    procedure SetBackgroundOpacity(AValue: Double);

    property IsVisible     : Boolean         read FIsVisible;
    property BackgroundOpacity: Double       read GetBackgroundOpacity write SetBackgroundOpacity;
    property ActiveWindow  : Cardinal        read FActiveWindow;
    property TaskCount     : Integer         read GetTaskCount;
    property IconCacheCount: Integer         read GetIconCacheCount;
    property WindowWidget  : TFtWindow       read FWindow;
  end;

  TShellBottomPanel = class(TShellTaskSurface)
  public
    constructor Create(ALauncher: TShellLauncher = nil;
                       APanelWidth: Integer = 0; APanelHeight: Integer = 0);
  end;

var
  GBottomPanelInstance: TShellBottomPanel = nil;

implementation

uses
  ShellSama.TopPanel;

const
  PANEL_TIMER_MS = 250;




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

procedure PanelTickCallback(user_data: Pointer); cdecl;
begin
  if Assigned(user_data) then
    TShellBottomPanel(user_data).Tick();
end;

// True when a bitmap has no drawn pixels. Used to reject icons that applications
// publish but leave empty.
function IsBlankBitmap(ABmp: TFtBitmap): Boolean;
var
  p: PByte;
  i, n: Integer;
begin
  Result := True;
  if ABmp = nil then Exit;
  p := PByte(ABmp.Pixels);
  if p = nil then Exit;
  n := ABmp.Width * ABmp.Height * 4;
  for i := 0 to n - 1 do
    if p[i] <> 0 then
      Exit(False);
end;

// -----------------------------------------------------------------------------
// TShellTaskSurface Implementation
// -----------------------------------------------------------------------------

constructor TShellTaskSurface.Create(ALauncher: TShellLauncher;
  APanelWidth: Integer; APanelHeight: Integer);
begin
  inherited Create();
  FLauncher := ALauncher;
  FIsVisible := False;
  FPanelHeight := 38;
  FLastActiveWin := 0;
  FLastTaskSignature := '';
  FActiveWindow := 0;

  if APanelHeight > 0 then
    FPanelHeight := APanelHeight;

  if APanelWidth > 0 then
    FPanelWidth := APanelWidth
  else if FtIsLibLoaded() and Assigned(ft_screen_get_width) then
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
  SetupWindow();
  SetLength(FWindowIconCache, 0);

  if FtIsLibLoaded() and (GTopPanelInstance = nil) then
  begin
    if Assigned(ft_set_timer) then
      ft_set_timer(PANEL_TIMER_MS, @PanelTickCallback, Self)
    else if Assigned(ft_set_tick_callback) then
      ft_set_tick_callback(@PanelTickCallback, Self);
  end;
end;

destructor TShellTaskSurface.Destroy();
var
  i: Integer;
begin
  if GBottomPanelInstance = Self then
    GBottomPanelInstance := nil;

  if FtIsLibLoaded() and (GTopPanelInstance = nil) then
  begin
    if Assigned(ft_set_timer) then
      ft_set_timer(0, nil, nil)
    else if Assigned(ft_set_tick_callback) then
      ft_set_tick_callback(nil, nil);
  end;

  for i := 0 to High(FTasks) do
  begin
    if Assigned(FTasks[i].Button) then
    begin
      if Assigned(FTasks[i].Menu) then
        FTasks[i].Button.ContextMenuHandle := nil;
      FTasks[i].Button.Free();
      FTasks[i].Button := nil;
    end;
    if Assigned(FTasks[i].Menu) then
    begin
      FTasks[i].Menu.Free();
      FTasks[i].Menu := nil;
    end;
  end;
  SetLength(FTasks, 0);

  for i := 0 to High(FWindowIconCache) do
  begin
    if Assigned(FWindowIconCache[i].Bitmap) then
    begin
      FWindowIconCache[i].Bitmap.Free();
      FWindowIconCache[i].Bitmap := nil;
    end;
  end;
  SetLength(FWindowIconCache, 0);

  if Assigned(FWindow) then
  begin
    FWindow.Free();
    FWindow := nil;
  end;

  inherited Destroy();
end;

procedure TShellTaskSurface.HandleTaskButtonClick(Sender: TObject);
begin
  if Assigned(Sender) and (TFtButton(Sender).Tag <> 0) then
    OnTaskClicked(Cardinal(TFtButton(Sender).Tag));
end;

// Builds the per-task context menu.
//
// One menu per task rather than one shared menu: the toolkit pops a widget's own
// ContextMenu and gives no hook before it opens, and OnPress only fires for the
// left button, so a shared menu would have no way to learn which task was
// right-clicked. The cost is one native popup window per task, created lazily
// here and freed with the task.
procedure TShellTaskSurface.BuildTaskMenu(var ATask: TTaskItem);
var
  it: TFtMenuItem;
begin
  if ATask.Window = 0 then Exit;
  if Assigned(ATask.Menu) then Exit;
  if not FtIsLibLoaded() then Exit;

  ATask.Menu := TFtContextMenu.Create(FWindow);
  if ATask.Menu = nil then Exit;

  AddWindowActions(ATask.Menu, ATask.Window);
  // Captured by caption: UpdateTaskMenuState renames these to "Restore" later, and
  // looking them up again after that would fail.
  ATask.MenuMinimize := FindWindowAction(ATask.Menu, 'Minimize');
  ATask.MenuMaximize := FindWindowAction(ATask.Menu, 'Maximize');
  ATask.MenuClose := FindWindowAction(ATask.Menu, 'Close');
  // Looked up by caption, not index. An index would silently point at the wrong item if
  // AddWindowActions ever grows a row, and the failure would be a menu that renames or
  // closes the wrong thing.




  UpdateTaskMenuState(ATask);
end;

function TShellTaskSurface.FindWindowAction(AMenu: TFtContextMenu;
  const ACaption: string): TFtMenuItem;
var
  i: Integer;
  it: TFtMenuItem;
begin
  Result := nil;
  if AMenu = nil then Exit;

  // By caption rather than by index: an index would silently point at the wrong action
  // if AddWindowActions ever grows a row, and that failure renames or closes the wrong
  // window rather than crashing.
  for i := 0 to AMenu.ItemCount - 1 do
  begin
    it := AMenu.Items[i];
    if (it <> nil) and SameText(it.Text, ACaption) then
      Exit(it);
  end;
end;

procedure TShellTaskSurface.WindowActionPerformed(AWin: Cardinal);
begin
  // Nothing to do by default: the task list stays up after an action.
end;

procedure TShellTaskSurface.AddWindowActions(AMenu: TFtContextMenu; AWin: Cardinal);
var
  it: TFtMenuItem;
begin
  if (AMenu = nil) or (AWin = 0) then Exit;

  it := AMenu.AddItem('Minimize', @HandleTaskMenuMinimize);
  if it <> nil then it.Tag := Int64(AWin);

  it := AMenu.AddItem('Maximize', @HandleTaskMenuMaximize);
  if it <> nil then it.Tag := Int64(AWin);

  AMenu.AddSeparator();

  it := AMenu.AddItem('Close', @HandleTaskMenuClose);
  if it <> nil then it.Tag := Int64(AWin);
end;

procedure TShellTaskSurface.UpdateTaskMenuState(var ATask: TTaskItem);
begin
  if not Assigned(ATask.Menu) then Exit;

  // Captions reflect current state, the way MATE and KDE do it, so the user is
  // never offered an action that would do nothing.
  //
  // Note: TFtMenuItem.Enabled blocks the click but the toolkit paints enabled and
  // disabled items identically, so a disabled "Minimize" would look clickable and
  // silently do nothing. Toggling the caption avoids that entirely.
  if Assigned(ATask.MenuMinimize) then
  begin
    if ATask.IsMinimized then
      ATask.MenuMinimize.Text := 'Restore'
    else
      ATask.MenuMinimize.Text := 'Minimize';
  end;

  if Assigned(ATask.MenuMaximize) then
  begin
    if ATask.IsMaximized then
      ATask.MenuMaximize.Text := 'Restore'
    else
      ATask.MenuMaximize.Text := 'Maximize';
  end;
end;

procedure TShellTaskSurface.HandleTaskMenuMinimize(Sender: TObject);
var
  win: Cardinal;
begin
  if not Assigned(Sender) then Exit;
  win := Cardinal(TFtMenuItem(Sender).Tag);
  // Re-read the state rather than trusting the cached flag: the window may have
  // been minimized or restored since the menu was built.
  if IsWindowMinimized(win) then
  begin
    UnminimizeWindow(win);
    ActivateWindow(win);
  end
  else
    MinimizeWindow(win);

  WindowActionPerformed(win);
end;

procedure TShellTaskSurface.HandleTaskMenuMaximize(Sender: TObject);
var
  win: Cardinal;
begin
  if not Assigned(Sender) then Exit;
  win := Cardinal(TFtMenuItem(Sender).Tag);
  // Toggle rather than trusting the cached flag: the window may have been
  // maximized or restored by its own titlebar since the menu was built.
  if IsWindowMaximized(win) then
    RestoreWindow(win)
  else
    MaximizeWindow(win);

  WindowActionPerformed(win);
end;

procedure TShellTaskSurface.HandleTaskMenuClose(Sender: TObject);
var
  win: Cardinal;
begin
  if not Assigned(Sender) then Exit;
  win := Cardinal(TFtMenuItem(Sender).Tag);
  CloseWindow(win);
  WindowActionPerformed(win);
end;

procedure TShellTaskSurface.InitAtoms();
begin
  if FConn = nil then Exit;

  FAtomNetClientList         := InternAtom(FConn, '_NET_CLIENT_LIST');
  FAtomNetActiveWindow       := InternAtom(FConn, '_NET_ACTIVE_WINDOW');
  FAtomNetWmName             := InternAtom(FConn, '_NET_WM_NAME');
  FAtomNetWmIcon             := InternAtom(FConn, '_NET_WM_ICON');
  FAtomNetWmState            := InternAtom(FConn, '_NET_WM_STATE');
  FAtomNetWmStateHidden      := InternAtom(FConn, '_NET_WM_STATE_HIDDEN');
  FAtomNetWmStateMaxVert     := InternAtom(FConn, '_NET_WM_STATE_MAXIMIZED_VERT');
  FAtomNetWmStateMaxHorz     := InternAtom(FConn, '_NET_WM_STATE_MAXIMIZED_HORZ');
  FAtomNetCloseWindow        := InternAtom(FConn, '_NET_CLOSE_WINDOW');
  FAtomNetWmStateSkipTaskbar := InternAtom(FConn, '_NET_WM_STATE_SKIP_TASKBAR');
  FAtomNetWmWindowType       := InternAtom(FConn, '_NET_WM_WINDOW_TYPE');
  FAtomNetWmWindowTypeDock   := InternAtom(FConn, '_NET_WM_WINDOW_TYPE_DOCK');
  FAtomNetWmWindowTypeDesk   := InternAtom(FConn, '_NET_WM_WINDOW_TYPE_DESKTOP');
  FAtomNetWmWindowTypeSplash := InternAtom(FConn, '_NET_WM_WINDOW_TYPE_SPLASH');
  FAtomNetWmWindowTypeUtil   := InternAtom(FConn, '_NET_WM_WINDOW_TYPE_UTILITY');
  FAtomNetWmWindowTypeTool   := InternAtom(FConn, '_NET_WM_WINDOW_TYPE_TOOLBAR');
  FAtomNetWmWindowTypeMenu   := InternAtom(FConn, '_NET_WM_WINDOW_TYPE_MENU');
  FAtomNetWmWindowTypeTip    := InternAtom(FConn, '_NET_WM_WINDOW_TYPE_TOOLTIP');
  FAtomUtf8String            := InternAtom(FConn, 'UTF8_STRING');
  FAtomWMChangeState         := InternAtom(FConn, 'WM_CHANGE_STATE');
  FAtomWMName                := InternAtom(FConn, 'WM_NAME');
  FAtomWMClass               := InternAtom(FConn, 'WM_CLASS');
  FAtomNetWmPid              := InternAtom(FConn, '_NET_WM_PID');
  FAtomNetWmIconGeometry     := InternAtom(FConn, '_NET_WM_ICON_GEOMETRY');
  FAtomNetCurrentDesktop     := InternAtom(FConn, '_NET_CURRENT_DESKTOP');
  FAtomNetWmDesktop          := InternAtom(FConn, '_NET_WM_DESKTOP');
end;

function TShellTaskSurface.TopInset(): Integer;
begin
  if Assigned(GTopPanelInstance) then
    Result := GTopPanelInstance.PanelHeight()
  else
    Result := 0;
end;

function TShellTaskSurface.WindowTitle(): string;
begin
  Result := 'shellsama-bottom-panel';
end;

// Resize and reposition the panel window without destroying it.
//
// This replaces an earlier RebuildWindow, which freed and recreated the window. That
// was wrong for a dock: destroying the window drops its _NET_WM_STRUT, so wmsama
// recomputes the work area without it, every maximized client expands into the gap,
// and then snaps back when the replacement window maps. Visible as a flicker on
// every task change.
procedure TShellTaskSurface.ResizeWindow(AWidth, AHeight: Integer; AX: Integer = 0);
begin
  if (FWindow = nil) or not FtIsLibLoaded() then Exit;
  if (AWidth <= 0) or (AHeight <= 0) then Exit;

  FPanelWidth := AWidth;
  FPanelHeight := AHeight;

  FWindow.SetSize(AWidth, AHeight);
  // 0 is the only meaningful "leave the X alone" value here: the taskbar spans the
  // screen from 0 and has nothing to move.
  if AX <> 0 then
    FWindow.SetPosition(AX, PanelY())
  else
    FWindow.SetPosition(PanelX(), PanelY());

  UpdateStruts();

  FWindow.Invalidate();
end;

procedure TShellTaskSurface.SetupWindow();
var
  px, py: Integer;
begin
  if not FtIsLibLoaded() then Exit;

  px := PanelX();
  py := PanelY();
  FWindow := TFtWindow.Create(PanelWidth(), PanelHeight(), WindowTitle());
  if FWindow = nil then Exit;

  FWindow.WindowType := ftwtDock;
  FWindow.Borderless := True;
  FWindow.SkipTaskbar := True;
  FWindow.SetPosition(px, py);
  FWindow.BackgroundOpacity := 0.90;

  UpdateStruts();

  RefreshTasks();
end;

function TShellTaskSurface.ComputeStrutBottom(): Integer;
begin
  Result := FPanelHeight;
end;

function TShellTaskSurface.ComputeStrutLeft(): Integer;
begin
  Result := 0;
end;

function TShellTaskSurface.ComputeStrutRight(): Integer;
begin
  Result := 0;
end;

function TShellTaskSurface.IsAnimating(): Boolean;
begin
  Result := False;
end;

procedure TShellTaskSurface.UpdateStruts();
var
  curX, curY, strBot, strLeft, strRight: Integer;
begin
  if (FWindow = nil) or not FtIsLibLoaded() then Exit;
  curX := FWindow.X;
  curY := FWindow.Y;
  strBot := ComputeStrutBottom();
  strLeft := ComputeStrutLeft();
  strRight := ComputeStrutRight();

  if strLeft > 0 then
    FWindow.SetStrutPartial(
      strLeft, 0, 0, 0,
      curY, curY + FPanelHeight - 1, 0, 0, 0, 0, 0, 0
    )
  else if strRight > 0 then
    FWindow.SetStrutPartial(
      0, strRight, 0, 0,
      0, 0, curY, curY + FPanelHeight - 1, 0, 0, 0, 0
    )
  else
    FWindow.SetStrutPartial(
      0, 0, 0, strBot,
      0, 0, 0, 0, 0, 0,
      curX, curX + FPanelWidth - 1
    );
end;

procedure TShellTaskSurface.ApplyThemeStyle();
begin
  if Assigned(FWindow) then
    FWindow.Invalidate();
end;

function TShellTaskSurface.PanelX(): Integer;
begin
  Result := 0;
end;

function TShellTaskSurface.PanelY(): Integer;
var
  sh: Integer;
begin
  if FtIsLibLoaded() and Assigned(ft_screen_get_height) then
    sh := FtApp().ScreenHeight
  else
    sh := 1080;
  Result := sh - FPanelHeight;
end;

function TShellTaskSurface.PanelWidth(): Integer;
begin
  Result := FPanelWidth;
end;

function TShellTaskSurface.PanelHeight(): Integer;
begin
  Result := FPanelHeight;
end;

function TShellTaskSurface.GetTaskWindow(AIndex: Integer): Cardinal;
begin
  Result := 0;
  if (AIndex >= 0) and (AIndex < Length(FTasks)) then
    Result := FTasks[AIndex].Window;
end;

function TShellTaskSurface.GetTaskCount(): Integer;
begin
  Result := Length(FTasks);
end;

function TShellTaskSurface.GetIconCacheCount(): Integer;
begin
  Result := Length(FWindowIconCache);
end;

function TShellTaskSurface.GetTaskIcon(AIndex: Integer): TFtBitmap;
begin
  Result := nil;
  if (AIndex >= 0) and (AIndex < Length(FTasks)) then
    Result := GetOrLoadWindowIcon(FTasks[AIndex].Window, 18);
end;

function TShellTaskSurface.GetBackgroundOpacity(): Double;
begin
  if Assigned(FWindow) then
    Result := FWindow.BackgroundOpacity
  else
    Result := 0.90;
end;

procedure TShellTaskSurface.SetBackgroundOpacity(AValue: Double);
begin
  if Assigned(FWindow) then
    FWindow.BackgroundOpacity := AValue;
end;

procedure TShellTaskSurface.Show();
begin
  if FWindow = nil then Exit;
  FWindow.Show();
  FIsVisible := True;
  RefreshTasks();
end;

procedure TShellTaskSurface.Hide();
begin
  if FWindow = nil then Exit;
  FWindow.Hide();
  FIsVisible := False;
end;

function TShellTaskSurface.QueryClientList(): TWindowIdArray;
var
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
  len, i: Integer;
  pWins: Pxcb_window_t;
begin
  SetLength(Result, 0);
  if (FConn = nil) or (FRootWindow = 0) or (FAtomNetClientList = 0) then Exit;

  cookie := xcb_get_property(FConn, 0, FRootWindow, FAtomNetClientList, XCB_ATOM_WINDOW, 0, 1024);
  reply := xcb_get_property_reply(FConn, cookie, nil);
  if reply = nil then Exit;

  try
    len := xcb_get_property_value_length(reply) div SizeOf(xcb_window_t);
    if len > 0 then
    begin
      pWins := Pxcb_window_t(xcb_get_property_value(reply));
      SetLength(Result, len);
      for i := 0 to len - 1 do
        Result[i] := pWins[i];
    end;
  finally
    c_free(reply);
  end;
end;

function TShellTaskSurface.QueryActiveWindow(): Cardinal;
var
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
begin
  Result := 0;
  if (FConn = nil) or (FRootWindow = 0) or (FAtomNetActiveWindow = 0) then Exit;

  cookie := xcb_get_property(FConn, 0, FRootWindow, FAtomNetActiveWindow, XCB_ATOM_WINDOW, 0, 1);
  reply := xcb_get_property_reply(FConn, cookie, nil);
  if reply = nil then Exit;

  try
    if xcb_get_property_value_length(reply) >= SizeOf(xcb_window_t) then
      Result := Pxcb_window_t(xcb_get_property_value(reply))^;
  finally
    c_free(reply);
  end;
end;

function TShellTaskSurface.QueryCurrentDesktop(): Cardinal;
var
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
begin
  Result := 0;
  if (FConn = nil) or (FRootWindow = 0) or (FAtomNetCurrentDesktop = 0) then Exit;

  cookie := xcb_get_property(FConn, 0, FRootWindow, FAtomNetCurrentDesktop, XCB_ATOM_CARDINAL, 0, 1);
  reply := xcb_get_property_reply(FConn, cookie, nil);
  if reply = nil then Exit;

  try
    if xcb_get_property_value_length(reply) >= SizeOf(Cardinal) then
      Result := PCardinal(xcb_get_property_value(reply))^;
  finally
    c_free(reply);
  end;
end;

function TShellTaskSurface.QueryWindowDesktop(AWin: Cardinal): Cardinal;
var
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
begin
  Result := $FFFFFFFF;
  if (FConn = nil) or (AWin = 0) or (FAtomNetWmDesktop = 0) then Exit;

  cookie := xcb_get_property(FConn, 0, AWin, FAtomNetWmDesktop, XCB_ATOM_CARDINAL, 0, 1);
  reply := xcb_get_property_reply(FConn, cookie, nil);
  if reply = nil then Exit;

  try
    if xcb_get_property_value_length(reply) >= SizeOf(Cardinal) then
      Result := PCardinal(xcb_get_property_value(reply))^;
  finally
    c_free(reply);
  end;
end;

function TShellTaskSurface.QueryWindowPid(AWin: Cardinal): Cardinal;
var
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
begin
  Result := 0;
  if (FConn = nil) or (AWin = 0) or (FAtomNetWmPid = 0) then Exit;

  cookie := xcb_get_property(FConn, 0, AWin, FAtomNetWmPid, XCB_ATOM_CARDINAL, 0, 1);
  reply := xcb_get_property_reply(FConn, cookie, nil);
  if reply = nil then Exit;

  try
    if xcb_get_property_value_length(reply) >= SizeOf(Cardinal) then
      Result := PCardinal(xcb_get_property_value(reply))^;
  finally
    c_free(reply);
  end;
end;

procedure TShellTaskSurface.QueryWindowClass(AWin: Cardinal; out AResName, AResClass: string);
var
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
  len: Integer;
  pStr, pNext: PChar;
  pid: Cardinal;
  procFile: TextFile;
  commLine, titleStr: string;
begin
  AResName := '';
  AResClass := '';
  if (FConn = nil) or (AWin = 0) then Exit;

  if FAtomWMClass <> 0 then
  begin
    cookie := xcb_get_property(FConn, 0, AWin, FAtomWMClass, XCB_ATOM_STRING, 0, 128);
    reply := xcb_get_property_reply(FConn, cookie, nil);
    if reply <> nil then
    begin
      try
        len := xcb_get_property_value_length(reply);
        if len > 0 then
        begin
          pStr := PChar(xcb_get_property_value(reply));
          // WM_CLASS is two NUL-terminated strings: instance, then class.
          AResName := StrPas(pStr);
          pNext := pStr + Length(AResName) + 1;
          if (pNext - pStr) < len then
            AResClass := StrPas(pNext);
        end;
      finally
        c_free(reply);
      end;
    end;
  end;

  // Fallback 1: Query process PID from _NET_WM_PID and read /proc/<pid>/comm
  if (AResName = '') and (AResClass = '') then
  begin
    pid := QueryWindowPid(AWin);
    if pid > 0 then
    begin
      if FileExists('/proc/' + IntToStr(pid) + '/comm') then
      begin
        try
          AssignFile(procFile, '/proc/' + IntToStr(pid) + '/comm');
          Reset(procFile);
          if not Eof(procFile) then
            ReadLn(procFile, commLine);
          CloseFile(procFile);
          commLine := Trim(commLine);
          if commLine <> '' then
          begin
            AResName := LowerCase(commLine);
            AResClass := commLine;
            if Length(AResClass) > 0 then
              AResClass[1] := UpCase(AResClass[1]);
          end;
        except
        end;
      end;
    end;
  end;

  // Fallback 2: Infer identity from window title
  if (AResName = '') and (AResClass = '') then
  begin
    titleStr := QueryWindowTitle(AWin);
    if titleStr <> '' then
    begin
      if Pos(' — ', titleStr) > 0 then
        titleStr := Copy(titleStr, Pos(' — ', titleStr) + 4, Length(titleStr))
      else if Pos(' - ', titleStr) > 0 then
        titleStr := Copy(titleStr, Pos(' - ', titleStr) + 3, Length(titleStr));
      titleStr := Trim(titleStr);
      if titleStr <> '' then
      begin
        AResName := LowerCase(StringReplace(titleStr, ' ', '', [rfReplaceAll]));
        AResClass := titleStr;
      end;
    end;
  end;

  // Fallback 3: Unique window identifier
  if (AResName = '') and (AResClass = '') then
  begin
    AResName := 'window-' + IntToStr(AWin);
    AResClass := 'Window';
  end;
end;

function TShellTaskSurface.QueryWindowTitle(AWin: Cardinal): string;
var
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
  len: Integer;
  pStr: PChar;
begin
  Result := '';
  if (FConn = nil) or (AWin = 0) then Exit;

  // 1. Try _NET_WM_NAME (UTF8_STRING)
  if (FAtomNetWmName <> 0) and (FAtomUtf8String <> 0) then
  begin
    cookie := xcb_get_property(FConn, 0, AWin, FAtomNetWmName, FAtomUtf8String, 0, 256);
    reply := xcb_get_property_reply(FConn, cookie, nil);
    if reply <> nil then
    begin
      try
        len := xcb_get_property_value_length(reply);
        if len > 0 then
        begin
          pStr := PChar(xcb_get_property_value(reply));
          SetString(Result, pStr, len);
          Exit;
        end;
      finally
        c_free(reply);
      end;
    end;
  end;

  // 2. Fallback to WM_NAME (STRING)
  if FAtomWMName <> 0 then
  begin
    cookie := xcb_get_property(FConn, 0, AWin, FAtomWMName, XCB_ATOM_STRING, 0, 256);
    reply := xcb_get_property_reply(FConn, cookie, nil);
    if reply <> nil then
    begin
      try
        len := xcb_get_property_value_length(reply);
        if len > 0 then
        begin
          pStr := PChar(xcb_get_property_value(reply));
          SetString(Result, pStr, len);
        end;
      finally
        c_free(reply);
      end;
    end;
  end;
end;

function TShellTaskSurface.QueryWindowIcon(AWin: Cardinal; APreferredSize: Integer = 18): TFtBitmap;
var
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
  pData: PCardinal;
  valLen, numCards, offset, w, h, iconLen: Integer;
  bestW, bestH, bestOffset: Integer;
  candFound: Boolean;
  rawBmp: TFtBitmap;
  resName, resClass, iconPath: string;
  pStr, pNext: PChar;
  strLen: Integer;
  desktopApp: TDesktopApp;
begin
  Result := nil;
  if not FtIsLibLoaded() then Exit;

  // 1. Try _NET_WM_ICON
  if (FConn <> nil) and (AWin <> 0) and (FAtomNetWmIcon <> 0) then
  begin
    cookie := xcb_get_property(FConn, 0, AWin, FAtomNetWmIcon, XCB_ATOM_CARDINAL, 0, 131072);
    reply := xcb_get_property_reply(FConn, cookie, nil);
    if reply <> nil then
    begin
      try
        valLen := xcb_get_property_value_length(reply);
        numCards := valLen div SizeOf(Cardinal);
        if numCards >= 2 then
        begin
          pData := PCardinal(xcb_get_property_value(reply));
          offset := 0;
          candFound := False;
          bestW := 0;
          bestH := 0;
          bestOffset := 0;

          while offset + 2 <= numCards do
          begin
            w := Integer(pData[offset]);
            h := Integer(pData[offset + 1]);
            if (w <= 0) or (h <= 0) or (w > 1024) or (h > 1024) then Break;
            iconLen := w * h;
            if (offset + 2 + iconLen > numCards) or (iconLen < 0) then Break;

            if (w = APreferredSize) and (h = APreferredSize) then
            begin
              candFound := True;
              bestW := w;
              bestH := h;
              bestOffset := offset;
              Break;
            end;

            if not candFound then
            begin
              candFound := True;
              bestW := w;
              bestH := h;
              bestOffset := offset;
            end
            else if bestW < APreferredSize then
            begin
              if (w >= APreferredSize) or (w > bestW) then
              begin
                bestW := w;
                bestH := h;
                bestOffset := offset;
              end;
            end
            else
            begin
              if (w >= APreferredSize) and (w < bestW) then
              begin
                bestW := w;
                bestH := h;
                bestOffset := offset;
              end;
            end;

            Inc(offset, 2 + iconLen);
          end;

          if candFound and (bestW > 0) and (bestH > 0) then
          begin
            try
              rawBmp := TFtBitmap.CreateFromBGRA(@pData[bestOffset + 2], bestW, bestH);
              if Assigned(rawBmp) then
              begin
                if (bestW = APreferredSize) and (bestH = APreferredSize) then
                  Result := rawBmp
                else
                begin
                  Result := rawBmp.CreateScaled(APreferredSize, APreferredSize);
                  rawBmp.Free();
                end;
              end;
            except
              Result := nil;
            end;
            if Result <> nil then Exit;
          end;
        end;
      finally
        c_free(reply);
      end;
    end;
  end;

  // 2. Try WM_CLASS match to desktop apps / pixmaps
  if (Result = nil) and (AWin <> 0) then
  begin
    QueryWindowClass(AWin, resName, resClass);
    if (resName <> '') or (resClass <> '') then
    begin
      // A. Match against TDesktopAppList
      if Assigned(FLauncher) and Assigned(FLauncher.AppList) then
      begin
        if FLauncher.AppList.FindAppByClass(resName, resClass, desktopApp) then
        begin
          if desktopApp.Icon <> '' then
          begin
            iconPath := ResolveIconPath(desktopApp.Icon, APreferredSize);
            if iconPath <> '' then
              Result := LoadIconBitmap(iconPath, APreferredSize, APreferredSize);
          end;
        end;
      end;

      // B. Direct name resolution from resName
      if (Result = nil) and (resName <> '') then
      begin
        iconPath := ResolveIconPath(LowerCase(resName), APreferredSize);
        if iconPath <> '' then
          Result := LoadIconBitmap(iconPath, APreferredSize, APreferredSize);
      end;

      // C. Direct name resolution from resClass
      if (Result = nil) and (resClass <> '') then
      begin
        iconPath := ResolveIconPath(LowerCase(resClass), APreferredSize);
        if iconPath <> '' then
          Result := LoadIconBitmap(iconPath, APreferredSize, APreferredSize);
      end;

      // D. Known desktop alias mapping
      if Result = nil then
      begin
        if (LowerCase(resName) = 'consolesama') or (LowerCase(resClass) = 'consolesama') then
          iconPath := ResolveIconPath('utilities-terminal', APreferredSize)
        else if (LowerCase(resName) = 'filesama') or (LowerCase(resClass) = 'filesama') then
          iconPath := ResolveIconPath('system-file-manager', APreferredSize)
        else if (LowerCase(resName) = 'configsama') or (LowerCase(resClass) = 'configsama') then
          iconPath := ResolveIconPath('preferences-system', APreferredSize);

        if iconPath <> '' then
          Result := LoadIconBitmap(iconPath, APreferredSize, APreferredSize);
      end;
    end;
  end;

  // A bitmap that is entirely zero is an icon the application published but did not
  // draw. xterm does this: it advertises _NET_WM_ICON and leaves it blank, so the
  // lookup "succeeds" and the fallback below never runs. The result is a task with
  // no visible icon at all. Treat blank as missing.
  if (Result <> nil) and IsBlankBitmap(Result) then
  begin
    Result.Free();
    Result := nil;
  end;

  // 3. Fallback generic window icon
  if Result = nil then
    Result := CreateFallbackIcon(APreferredSize, APreferredSize);
end;

function TShellTaskSurface.GetOrLoadWindowIcon(AWin: Cardinal; APreferredSize: Integer = 18): TFtBitmap;
var
  i: Integer;
begin
  Result := nil;
  if AWin = 0 then Exit;

  for i := 0 to High(FWindowIconCache) do
  begin
    if FWindowIconCache[i].Window = AWin then
    begin
      Result := FWindowIconCache[i].Bitmap;
      Exit;
    end;
  end;

  Result := QueryWindowIcon(AWin, APreferredSize);
  SetLength(FWindowIconCache, Length(FWindowIconCache) + 1);
  FWindowIconCache[High(FWindowIconCache)].Window := AWin;
  FWindowIconCache[High(FWindowIconCache)].Bitmap := Result;
end;

function TShellTaskSurface.ShouldShowTask(AWin: Cardinal): Boolean;
var
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
  atoms: Pxcb_atom_t;
  count, i: Integer;
  winDesk: Cardinal;
begin
  if (FConn = nil) or (AWin = 0) then Exit(False);

  // 1. Exclude self panel window
  if Assigned(FWindow) and (AWin = Cardinal(PtrUInt(FWindow.NativeHandle))) then
    Exit(False);

  // 2. Exclude launcher window if active
  if Assigned(FLauncher) and Assigned(FLauncher.Window) and
     (AWin = Cardinal(PtrUInt(FLauncher.Window.NativeHandle))) then
    Exit(False);

  // 3. Check _NET_WM_STATE for _NET_WM_STATE_SKIP_TASKBAR
  if (FAtomNetWmState <> 0) and (FAtomNetWmStateSkipTaskbar <> 0) then
  begin
    cookie := xcb_get_property(FConn, 0, AWin, FAtomNetWmState, XCB_ATOM_ATOM, 0, 64);
    reply := xcb_get_property_reply(FConn, cookie, nil);
    if reply <> nil then
    begin
      count := xcb_get_property_value_length(reply) div SizeOf(xcb_atom_t);
      if count > 0 then
      begin
        atoms := Pxcb_atom_t(xcb_get_property_value(reply));
        for i := 0 to count - 1 do
        begin
          if atoms[i] = FAtomNetWmStateSkipTaskbar then
          begin
            c_free(reply);
            Exit(False);
          end;
        end;
      end;
      c_free(reply);
    end;
  end;

  // 4. Check _NET_WM_WINDOW_TYPE (ignore docks, desktop, splash, utilities, toolbars, menus, tooltips)
  if FAtomNetWmWindowType <> 0 then
  begin
    cookie := xcb_get_property(FConn, 0, AWin, FAtomNetWmWindowType, XCB_ATOM_ATOM, 0, 16);
    reply := xcb_get_property_reply(FConn, cookie, nil);
    if reply <> nil then
    begin
      count := xcb_get_property_value_length(reply) div SizeOf(xcb_atom_t);
      if count > 0 then
      begin
        atoms := Pxcb_atom_t(xcb_get_property_value(reply));
        for i := 0 to count - 1 do
        begin
          if (atoms[i] = FAtomNetWmWindowTypeDock) or
             (atoms[i] = FAtomNetWmWindowTypeDesk) or
             (atoms[i] = FAtomNetWmWindowTypeSplash) or
             (atoms[i] = FAtomNetWmWindowTypeUtil) or
             (atoms[i] = FAtomNetWmWindowTypeTool) or
             (atoms[i] = FAtomNetWmWindowTypeMenu) or
             (atoms[i] = FAtomNetWmWindowTypeTip) then
          begin
            c_free(reply);
            Exit(False);
          end;
        end;
      end;
      c_free(reply);
    end;
  end;

  // 5. Filter windows on different virtual desktops
  if FAtomNetWmDesktop <> 0 then
  begin
    winDesk := QueryWindowDesktop(AWin);
    if (winDesk <> $FFFFFFFF) and (winDesk <> FCurrentDesktop) then
      Exit(False);
  end;

  Result := True;
end;

function TShellTaskSurface.IsWindowMinimized(AWin: Cardinal): Boolean;
var
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
  atoms: Pxcb_atom_t;
  count, i: Integer;
begin
  Result := False;
  if (FConn = nil) or (AWin = 0) or (FAtomNetWmState = 0) or (FAtomNetWmStateHidden = 0) then Exit;

  cookie := xcb_get_property(FConn, 0, AWin, FAtomNetWmState, XCB_ATOM_ATOM, 0, 64);
  reply := xcb_get_property_reply(FConn, cookie, nil);
  if reply = nil then Exit;

  try
    count := xcb_get_property_value_length(reply) div SizeOf(xcb_atom_t);
    if count > 0 then
    begin
      atoms := Pxcb_atom_t(xcb_get_property_value(reply));
      for i := 0 to count - 1 do
      begin
        if atoms[i] = FAtomNetWmStateHidden then
          Exit(True);
      end;
    end;
  finally
    c_free(reply);
  end;
end;

function TShellTaskSurface.IsWindowMaximized(AWin: Cardinal): Boolean;
var
  cookie: xcb_get_property_cookie_t;
  reply: Pxcb_get_property_reply_t;
  atoms: Pxcb_atom_t;
  count, i: Integer;
begin
  Result := False;
  if (FConn = nil) or (AWin = 0) or (FAtomNetWmState = 0) then Exit;
  if (FAtomNetWmStateMaxVert = 0) and (FAtomNetWmStateMaxHorz = 0) then Exit;

  cookie := xcb_get_property(FConn, 0, AWin, FAtomNetWmState, XCB_ATOM_ATOM, 0, 64);
  reply := xcb_get_property_reply(FConn, cookie, nil);
  if reply = nil then Exit;

  try
    count := xcb_get_property_value_length(reply) div SizeOf(xcb_atom_t);
    if count > 0 then
    begin
      atoms := Pxcb_atom_t(xcb_get_property_value(reply));
      for i := 0 to count - 1 do
      begin
        // Either axis counts as maximized for menu purposes: the WM sets both,
        // and a half-maximized window should still offer "Restore".
        if (atoms[i] = FAtomNetWmStateMaxVert) or (atoms[i] = FAtomNetWmStateMaxHorz) then
          Exit(True);
      end;
    end;
  finally
    c_free(reply);
  end;
end;

procedure TShellTaskSurface.RefreshTasks();
var
  rawWins: array of Cardinal;
  validWins: array of Cardinal;
  i, j: Integer;
  title: string;
  found: Boolean;
  oldTasks: array of TTaskItem;
begin
  rawWins := QueryClientList();
  FActiveWindow := QueryActiveWindow();

  // Filter windows eligible for taskbar
  SetLength(validWins, 0);
  for i := 0 to High(rawWins) do
  begin
    if ShouldShowTask(rawWins[i]) then
    begin
      SetLength(validWins, Length(validWins) + 1);
      validWins[High(validWins)] := rawWins[i];
    end;
  end;

  // Preserve existing task items if matching
  oldTasks := Copy(FTasks);
  SetLength(FTasks, Length(validWins));

  for i := 0 to High(validWins) do
  begin
    FTasks[i].Window := validWins[i];
    FTasks[i].IsActive := (validWins[i] = FActiveWindow);
    FTasks[i].IsMinimized := IsWindowMinimized(validWins[i]);
    FTasks[i].IsMaximized := IsWindowMaximized(validWins[i]);

    // Check if previously existed
    found := False;
    for j := 0 to High(oldTasks) do
    begin
      if oldTasks[j].Window = validWins[i] then
      begin
        FTasks[i].Title := oldTasks[j].Title;
        FTasks[i].Button := oldTasks[j].Button;
        FTasks[i].Menu := oldTasks[j].Menu;
        FTasks[i].MenuMinimize := oldTasks[j].MenuMinimize;
        FTasks[i].MenuMaximize := oldTasks[j].MenuMaximize;
        FTasks[i].MenuClose := oldTasks[j].MenuClose;
        oldTasks[j].Button := nil; // transfer ownership
        oldTasks[j].Menu := nil;
        found := True;
        Break;
      end;
    end;

    title := QueryWindowTitle(validWins[i]);
    if title = '' then
      title := 'Window ' + IntToStr(validWins[i]);
    FTasks[i].Title := title;

    if not found then
    begin
      // SetLength reuses the array, so an overwritten slot still holds the old
      // record's pointers. Clear them or the panel would free a menu twice.
      FTasks[i].Button := nil;
      FTasks[i].Menu := nil;
      FTasks[i].MenuMinimize := nil;
      FTasks[i].MenuMaximize := nil;
      FTasks[i].MenuClose := nil;
    end;
  end;

  // Destroy remaining unused buttons
  for j := 0 to High(oldTasks) do
  begin
    if Assigned(oldTasks[j].Button) then
    begin
      // Detach before freeing: the button holds a raw pointer to the menu and
      // must not outlive it.
      if Assigned(oldTasks[j].Menu) then
        oldTasks[j].Button.ContextMenuHandle := nil;
      oldTasks[j].Button.Free();
      oldTasks[j].Button := nil;
    end;
    if Assigned(oldTasks[j].Menu) then
    begin
      oldTasks[j].Menu.Free();
      oldTasks[j].Menu := nil;
    end;
  end;

  // Evict stale entries from icon cache
  i := 0;
  while i < Length(FWindowIconCache) do
  begin
    found := False;
    for j := 0 to High(validWins) do
    begin
      if validWins[j] = FWindowIconCache[i].Window then
      begin
        found := True;
        Break;
      end;
    end;
    if not found then
    begin
      if Assigned(FWindowIconCache[i].Bitmap) then
        FWindowIconCache[i].Bitmap.Free();
      for j := i to Length(FWindowIconCache) - 2 do
        FWindowIconCache[j] := FWindowIconCache[j + 1];
      SetLength(FWindowIconCache, Length(FWindowIconCache) - 1);
    end
    else
      Inc(i);
  end;

  // Every task gets a context menu, and its captions are refreshed here so a
  // window maximized via its own titlebar is still offered "Restore".
  for i := 0 to High(FTasks) do
  begin
    BuildTaskMenu(FTasks[i]);
    UpdateTaskMenuState(FTasks[i]);
  end;

  LayoutButtons();
end;

procedure TShellTaskSurface.LayoutButtons();
var
  startX, endX, availW, numTasks: Integer;
  btnW, btnX, i: Integer;
  dispTitle: string;
  iconBmp: TFtBitmap;
begin
  if FWindow = nil then Exit;

  startX := 6;
  endX := FPanelWidth - 6;

  availW := Max(100, endX - startX);
  numTasks := Length(FTasks);

  if numTasks = 0 then
  begin
    // Nothing to lay out, but the area still has to be repainted: the last task's
    // button was just freed and its pixels would otherwise stay on screen.
    if FWindow <> nil then
      FWindow.Invalidate();
    Exit;
  end;

  btnW := Min(180, Max(70, (availW - (numTasks - 1) * 4) div numTasks));

  for i := 0 to numTasks - 1 do
  begin
    btnX := startX + i * (btnW + 4);
    dispTitle := FTasks[i].Title;
    if Length(dispTitle) > 22 then
      dispTitle := Copy(dispTitle, 1, 20) + '..';

    iconBmp := GetOrLoadWindowIcon(FTasks[i].Window, 18);

    if FTasks[i].Button = nil then
    begin
      FTasks[i].Button := TFtButton.Create(FWindow, btnX, 3, btnW, 32, dispTitle);
      FTasks[i].Button.IsToggle := True;
      FTasks[i].Button.CornerRadius := 6.0;
      FTasks[i].Button.Alignment := fttaLeft;
      FTasks[i].Button.PaddingX := 8.0;
      FTasks[i].Button.Tag := PtrInt(FTasks[i].Window);
      FTasks[i].Button.OnClick := @HandleTaskButtonClick;
    end
    else
    begin
      FTasks[i].Button.SetBounds(btnX, 3, btnW, 32);
      FTasks[i].Button.Text := dispTitle;
      FTasks[i].Button.Alignment := fttaLeft;
      FTasks[i].Button.PaddingX := 8.0;
    end;

    // Right-click on the task button opens its context menu. The toolkit walks up
    // from the hit widget to find this, so it must be attached to the button.
    if Assigned(FTasks[i].Menu) then
      FTasks[i].Button.ContextMenuHandle := FTasks[i].Menu.Handle;

    if Assigned(iconBmp) then
    begin
      FTasks[i].Button.SetIconBitmap(iconBmp, False);
      FTasks[i].Button.SetIconSize(18, 18);
      FTasks[i].Button.IconGap := 6;
    end
    else
      FTasks[i].Button.ClearIcon();

    FTasks[i].Button.Toggled := FTasks[i].IsActive;
    SetWindowIconGeometry(FTasks[i].Window, PanelX() + btnX, PanelY() + 3, btnW, 32);
  end;

  // Repaint the task area explicitly.
  if FWindow <> nil then
    FWindow.Invalidate();
end;

procedure TShellTaskSurface.Tick();
var
  curActive: Cardinal;
  sig: AnsiString;
begin
  // Refresh when EITHER the active window changes OR the set of windows changes.
  sig := TaskSetSignature();
  if sig <> FLastTaskSignature then
  begin
    FLastTaskSignature := sig;
    FLastActiveWin := QueryActiveWindow();
    RefreshTasks();
    Exit;
  end;

  curActive := QueryActiveWindow();
  if curActive <> FLastActiveWin then
  begin
    FLastActiveWin := curActive;
    RefreshTasks();
  end;
end;

// Identity of the current task set, cheap enough to compute every tick.
//
// Built from the window ids only: titles and states change far more often than
// the set itself, and those are handled by RefreshTasks' own state refresh.
function TShellTaskSurface.TaskSetSignature(): AnsiString;
var
  wins: array of Cardinal;
  i: Integer;
begin
  FCurrentDesktop := QueryCurrentDesktop();
  wins := QueryClientList();
  Result := 'D:' + IntToStr(FCurrentDesktop) + ';';
  for i := 0 to High(wins) do
  begin
    if not ShouldShowTask(wins[i]) then Continue;
    Result := Result + IntToHex(QWord(wins[i]), 8) + ',';
  end;
end;


procedure TShellTaskSurface.OnTaskClicked(AWin: Cardinal);
begin
  if AWin = 0 then Exit;

  if AWin = QueryActiveWindow() then
  begin
    // Active window clicked -> minimize it
    MinimizeWindow(AWin);
  end
  else
  begin
    // Inactive or minimized window clicked -> activate it
    ActivateWindow(AWin);
  end;
  RefreshTasks();
end;

procedure TShellTaskSurface.ActivateWindow(AWin: Cardinal);
var
  ev: xcb_client_message_event_t;
  data32: PCardinalArray;
begin
  if (FConn = nil) or (AWin = 0) or (FAtomNetActiveWindow = 0) then Exit;

  FillChar(ev, SizeOf(ev), 0);
  ev.response_type := XCB_CLIENT_MESSAGE;
  ev.format := 32;
  ev.window := AWin;
  ev.type_ := FAtomNetActiveWindow;
  data32 := PCardinalArray(@ev.data.raw[0]);
  data32^[0] := 1; // 1 = application request
  data32^[1] := XCB_CURRENT_TIME;

  xcb_send_event(FConn, 0, FRootWindow,
                 XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT or XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
                 PAnsiChar(@ev));
  xcb_flush(FConn);
end;

procedure TShellTaskSurface.MinimizeWindow(AWin: Cardinal);
var
  ev: xcb_client_message_event_t;
  data32: PCardinalArray;
begin
  if (FConn = nil) or (AWin = 0) then Exit;

  // 1. Send EWMH _NET_WM_STATE add _NET_WM_STATE_HIDDEN
  if (FAtomNetWmState <> 0) and (FAtomNetWmStateHidden <> 0) then
  begin
    FillChar(ev, SizeOf(ev), 0);
    ev.response_type := XCB_CLIENT_MESSAGE;
    ev.format := 32;
    ev.window := AWin;
    ev.type_ := FAtomNetWmState;
    data32 := PCardinalArray(@ev.data.raw[0]);
    data32^[0] := 1; // _NET_WM_STATE_ADD
    data32^[1] := FAtomNetWmStateHidden;
    data32^[2] := 0;
    data32^[3] := 1; // application
    xcb_send_event(FConn, 0, FRootWindow,
                   XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT or XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
                   PAnsiChar(@ev));
  end;

  // 2. Also send ICCCM WM_CHANGE_STATE IconicState (3)
  if FAtomWMChangeState <> 0 then
  begin
    FillChar(ev, SizeOf(ev), 0);
    ev.response_type := XCB_CLIENT_MESSAGE;
    ev.format := 32;
    ev.window := AWin;
    ev.type_ := FAtomWMChangeState;
    data32 := PCardinalArray(@ev.data.raw[0]);
    data32^[0] := 3; // IconicState
    xcb_send_event(FConn, 0, FRootWindow,
                   XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT or XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
                   PAnsiChar(@ev));
  end;

  xcb_flush(FConn);
end;

procedure TShellTaskSurface.UnminimizeWindow(AWin: Cardinal);
var
  ev: xcb_client_message_event_t;
  data32: PCardinalArray;
begin
  if (FConn = nil) or (AWin = 0) or (FAtomNetWmState = 0) or (FAtomNetWmStateHidden = 0) then Exit;

  // _NET_WM_STATE_REMOVE of _NET_WM_STATE_HIDDEN. The WM maps the window and
  // clears the flag; the caller also activates, because unminimizing alone does
  // not raise or focus on every window manager.
  FillChar(ev, SizeOf(ev), 0);
  ev.response_type := XCB_CLIENT_MESSAGE;
  ev.format := 32;
  ev.window := AWin;
  ev.type_ := FAtomNetWmState;
  data32 := PCardinalArray(@ev.data.raw[0]);
  data32^[0] := 0; // _NET_WM_STATE_REMOVE
  data32^[1] := FAtomNetWmStateHidden;
  data32^[2] := 0;
  data32^[3] := 2; // source indication: pager
  xcb_send_event(FConn, 0, FRootWindow,
                 XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT or XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
                 PAnsiChar(@ev));
  xcb_flush(FConn);
end;

procedure TShellTaskSurface.MaximizeWindow(AWin: Cardinal);
var
  ev: xcb_client_message_event_t;
  data32: PCardinalArray;
begin
  if (FConn = nil) or (AWin = 0) or (FAtomNetWmState = 0) then Exit;

  // _NET_WM_STATE_ADD with both maximized atoms. The WM only checks that either
  // atom appears in the property list, so one message is enough.
  FillChar(ev, SizeOf(ev), 0);
  ev.response_type := XCB_CLIENT_MESSAGE;
  ev.format := 32;
  ev.window := AWin;
  ev.type_ := FAtomNetWmState;
  data32 := PCardinalArray(@ev.data.raw[0]);
  data32^[0] := 1; // _NET_WM_STATE_ADD
  data32^[1] := FAtomNetWmStateMaxVert;
  data32^[2] := FAtomNetWmStateMaxHorz;
  data32^[3] := 2; // source indication: pager
  xcb_send_event(FConn, 0, FRootWindow,
                 XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT or XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
                 PAnsiChar(@ev));
  xcb_flush(FConn);
end;

procedure TShellTaskSurface.RestoreWindow(AWin: Cardinal);
var
  ev: xcb_client_message_event_t;
  data32: PCardinalArray;
begin
  if (FConn = nil) or (AWin = 0) or (FAtomNetWmState = 0) then Exit;

  FillChar(ev, SizeOf(ev), 0);
  ev.response_type := XCB_CLIENT_MESSAGE;
  ev.format := 32;
  ev.window := AWin;
  ev.type_ := FAtomNetWmState;
  data32 := PCardinalArray(@ev.data.raw[0]);
  data32^[0] := 0; // _NET_WM_STATE_REMOVE
  data32^[1] := FAtomNetWmStateMaxVert;
  data32^[2] := FAtomNetWmStateMaxHorz;
  data32^[3] := 2;
  xcb_send_event(FConn, 0, FRootWindow,
                 XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT or XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
                 PAnsiChar(@ev));
  xcb_flush(FConn);
end;

procedure TShellTaskSurface.CloseWindow(AWin: Cardinal);
var
  ev: xcb_client_message_event_t;
  data32: PCardinalArray;
begin
  if (FConn = nil) or (AWin = 0) or (FAtomNetCloseWindow = 0) then Exit;

  // _NET_CLOSE_WINDOW asks the WM to close the window politely, which lets the
  // application prompt about unsaved work. Deliberately not xcb_kill_client:
  // that would terminate the connection and lose the user's data.
  FillChar(ev, SizeOf(ev), 0);
  ev.response_type := XCB_CLIENT_MESSAGE;
  ev.format := 32;
  ev.window := AWin;
  ev.type_ := FAtomNetCloseWindow;
  data32 := PCardinalArray(@ev.data.raw[0]);
  data32^[0] := 2; // source indication: pager
  data32^[1] := XCB_CURRENT_TIME;
  xcb_send_event(FConn, 0, FRootWindow,
                 XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT or XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
                 PAnsiChar(@ev));
  xcb_flush(FConn);
end;

procedure TShellTaskSurface.SetWindowIconGeometry(AWin: Cardinal; AX, AY, AWidth, AHeight: Integer);
var
  geom: array[0..3] of Cardinal;
begin
  if (FConn = nil) or (AWin = 0) or (FAtomNetWmIconGeometry = 0) then Exit;
  geom[0] := AX;
  geom[1] := AY;
  geom[2] := AWidth;
  geom[3] := AHeight;
  xcb_change_property(FConn, XCB_PROP_MODE_REPLACE, AWin,
                      FAtomNetWmIconGeometry, XCB_ATOM_CARDINAL, 32, 4, @geom[0]);
  xcb_flush(FConn);
end;

procedure TShellTaskSurface.ClearWindowIconGeometry(AWin: Cardinal);
begin
  if (FConn = nil) or (AWin = 0) or (FAtomNetWmIconGeometry = 0) then Exit;
  xcb_delete_property(FConn, AWin, FAtomNetWmIconGeometry);
  xcb_flush(FConn);
end;

// -----------------------------------------------------------------------------
// TShellBottomPanel Implementation
// -----------------------------------------------------------------------------

constructor TShellBottomPanel.Create(ALauncher: TShellLauncher;
  APanelWidth: Integer; APanelHeight: Integer);
begin
  inherited Create(ALauncher, APanelWidth, APanelHeight);
  GBottomPanelInstance := Self;
end;

end.
