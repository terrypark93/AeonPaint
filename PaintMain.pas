unit PaintMain;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types, System.Math,
  System.Generics.Collections, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.ExtCtrls, Vcl.StdCtrls, Vcl.Buttons, Vcl.ComCtrls, Vcl.Menus, Vcl.CheckLst, PaintAppearance, PaintLayers, PaintBrushes;

type
  TTool = (ptSelect, ptPencil, ptBrush, ptErase, ptFill, ptPicker, ptText,
    ptLine, ptRect, ptOval, ptRound);
  TCommand = (acNew, acOpen, acSave, acSaveAs, acExit, acUndo, acRedo, acCut,
    acCopy, acPaste, acDelete, acAll, acCrop, acResize, acCanvas, acCW,
    acMirror, acFlip, acZoomIn, acZoomOut, acActual, acFont, acInk, acPaper,
    acCopyVisible, acInverseSelection, acRemoveBG, acHeal, acCCW, acHalf, acInvert,
    acNewTab, acCloseTab, acNextTab, acPrevTab, acExport, acAbout);
  TPaintDocument = class
    MoveBase, Mask: TBitmap;
    Layers: TLayerStack;
    UndoList, RedoList: TObjectList<TLayerStack>;
    FileName: string;
    Number, Zoom: Integer;
    ViewOrigin: TPoint;
    Tool: TTool;
    Selection: TRect;
    HasSelection, Dirty: Boolean;
    Tab: TPanel;
    Title: TLabel;
    CloseButton: TSpeedButton;
    function Doc: TBitmap;
    destructor Destroy; override;
    function DisplayName: string;
  end;
  TTaperSection = record
    A,B: TPointF;
    MidDistance: Double;
  end;
  TPaintForm = class(TForm)
  private
    Work, Piece, CompositeBuffer: TBitmap;
    StrokeCoverage: TBytes;
    LastInkPoint, LastInkInput, ShapeStart: TPointF;
    LayerList: TCheckListBox;
    LayerButtons: array[0..3] of TPaintButton;
    Current: TPaintDocument;
    Documents: TObjectList<TPaintDocument>;
    TabBar: TPanel;
    AddButton, PrevButton, NextButton: TSpeedButton;
    DocumentNumber, FirstVisible: Integer;
    ContextMenu: TPopupMenu;
    View: TPaintBox;
    Scroll: TScrollBox;
    Status: TPanel;
    Coordinates, SelectionSize, CanvasSize: TPanel;
    LastViewOrigin: TPoint;
    ZoomSlider: TTrackBar;
    WheelRemainder: Integer;
    MinusButton, PlusButton: TSpeedButton;
    UndoButton, RedoButton: TPaintButton;
    ToolButtons: array[TTool] of TSpeedButton;
    WidthBox, ZoomBox: TComboBox;
    WidthSlider: TTrackBar;
    BrushPopup: TPopupMenu;
    BrushStyle: TInkStyle;
    Handwriting: TCheckBox;
    TaperTail: TList<TTaperSection>;
    StrokeLength: Double;
    GrainSeed: Cardinal;
    Filled: TCheckBox;
    InkButton, PaperButton: TPaintButton;
    TextFont: TFont;
    Ink, Paper, StrokeColor: TColor;
    Dragging, Moving: Boolean;
    StartPt, LastPt: TPoint;
    Target: TRect;
    procedure RefreshLayers;
    procedure LayerClick(Sender: TObject);
    procedure DrawLayer(Sender: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure LayerCheck(Sender: TObject);
    procedure LayerCommand(Sender: TObject);
    procedure CommitStack(var Stack: TLayerStack);
    procedure ResizeOtherLayers(Stack: TLayerStack; W,H: Integer);
    procedure CropLayers;
    procedure AddDocument(var Image: TBitmap; const Path: string; Loaded: TLayerStack=nil);
    procedure OpenDocument(const Path: string);
    procedure ActivateDocument(Page: TPaintDocument);
    procedure ArrangeTabs(Sender: TObject);
    procedure TabClick(Sender: TObject);
    procedure CloseClick(Sender: TObject);
    procedure CloseDocument(Page: TPaintDocument);
    procedure DeferredClose(var Msg: TMessage); message WM_APP + 23;
    procedure BuildContextMenu;
    procedure ContextOpening(Sender: TObject);
    function SelectionBase: TBitmap;
    procedure EditPixels(C: TCommand);
    procedure BuildUI;
    procedure UpdateView;
    procedure PickTool(Value: TTool);
    procedure ToolClick(Sender: TObject);
    procedure CommandClick(Sender: TObject);
    procedure ColorClick(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
    procedure DrawBrushItem(Sender: TObject; C: TCanvas; Area: TRect; Selected: Boolean);
    procedure MeasureBrushItem(Sender: TObject; C: TCanvas; var Width,Height: Integer);
    procedure BrushChanged(Sender: TObject);
    procedure WidthChanged(Sender: TObject);
    procedure ZoomChanged(Sender: TObject);
    procedure SetZoomIndex(Index: Integer);
    procedure HandleWheel(var Msg: TMsg; var Handled: Boolean);
    procedure PlaceCanvas(const Origin: TPoint);
    procedure ShowCoordinates(X,Y: Integer);
    procedure RefreshCoordinates;
    procedure LeaveCanvas(Sender: TObject);
    procedure ShowSelectionSize;
    procedure PaintCanvas(Sender: TObject);
    procedure Down(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
    procedure Move(Sender: TObject; Shift: TShiftState; X,Y: Integer);
    procedure Up(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
    procedure KeyPressed(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure Closing(Sender: TObject; var CanClose: Boolean);
    procedure CancelDrag;
    procedure ClearSelection;
    procedure Commit(var B: TBitmap);
    procedure History(FromList, ToList: TObjectList<TLayerStack>);
    procedure DrawEraseStroke(P: TPoint);
    procedure DrawInkStroke(X,Y: Integer);
    procedure DrawInkSegment(const EndPoint: TPointF);
    procedure InvalidateStroke(R: TRect; Width: Integer);
    function ShapePoint(X,Y: Integer): TPointF;
    procedure DrawShape(const P: TPointF);
    function Selected(VisibleLayers: Boolean=False): TBitmap;
    function ImagePoint(X,Y: Integer): TPoint;
    function MayReplace: Boolean;
    function Save(Choose: Boolean; ExportOnly: Boolean=False): Boolean;
    procedure Execute(C: TCommand);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

var PaintForm: TPaintForm;

implementation

{$R *.dfm}
{$POINTERMATH ON}

uses System.UITypes, System.StrUtils, Vcl.Clipbrd, Vcl.Imaging.pngimage, Vcl.Imaging.jpeg, System.IOUtils,
  PaintClipboard, PaintPixels, PaintAbout, Vcl.AppEvnts, Winapi.GDIPAPI, Winapi.GDIPOBJ;

type
  TLayerCheckList = class(TCheckListBox)
  private
    function CheckRowAt(X,Y: Integer): Integer;
    procedure WMLButtonDown(var Msg: TWMLButtonDown); message WM_LBUTTONDOWN;
    procedure WMLButtonDblClk(var Msg: TWMLButtonDblClk); message WM_LBUTTONDBLCLK;
  end;

  TPaintWorkspace = class(TScrollBox)
  protected
    procedure PaintWindow(DC: HDC); override;
    procedure WMEraseBkgnd(var Msg: TWMEraseBkgnd); message WM_ERASEBKGND;
  end;

const
  Names: array[TTool] of string = ('선택','연필','붓','지우개','채우기',
    '스포이트','텍스트','직선','사각형','타원','둥근 사각형');
  Zooms: array[0..7] of Integer = (25,50,75,100,150,200,400,800);
  ToolCursorBase = 100;
  WorkspaceScrollbarStyle: TStyleElements = [seBorder];
  CursorNames: array[TTool] of string = ('SELECT','PENCIL','BRUSH','ERASE','FILL',
    'PICKER','TEXT','LINE','RECT','OVAL','ROUND');
  Formats = 'PNG 이미지 (*.png)|*.png|JPEG 이미지 (*.jpg)|*.jpg;*.jpeg|비트맵 (*.bmp)|*.bmp';
  ProjectFormat = 'AeonPaint 레이어 파일 (*.aeon)|*.aeon';
  Palette: array[0..11] of TColor = ($222222,$777777,$FFFFFF,$3846D9,$0078EF,
    $00C8EE,$489534,$9AA000,$CB792F,$A34247,$B74D96,$628CC4);

function TLayerCheckList.CheckRowAt(X,Y: Integer): Integer;
begin
  Result := ItemAtPos(Point(X,Y),True);
  if Result<0 then Exit;
  if X>=ItemRect(Result).Left+GetCheckWidth then Result := -1;
end;

procedure TLayerCheckList.WMLButtonDown(var Msg: TWMLButtonDown);
var Row: Integer;
begin
  Row := CheckRowAt(Msg.XPos,Msg.YPos);
  if Row<0 then begin inherited; Exit; end;
  // Toggle the checkbox without changing the active drawing layer.
  Checked[Row] := not Checked[Row];
  ClickCheck;
end;

procedure TLayerCheckList.WMLButtonDblClk(var Msg: TWMLButtonDblClk);
begin
  if CheckRowAt(Msg.XPos,Msg.YPos)<0 then inherited;
end;

procedure TPaintWorkspace.WMEraseBkgnd(var Msg: TWMEraseBkgnd);
begin
  // PaintWindow covers the workspace, and the opaque canvas supplies its own pixels.
  Msg.Result := 1;
end;

procedure TPaintWorkspace.PaintWindow(DC: HDC);
var Saved,I: Integer; R: TRect;
begin
  Saved := SaveDC(DC);
  try
    for I := 0 to ControlCount-1 do
      if Controls[I].Visible and (csOpaque in Controls[I].ControlStyle) then
      begin
        R := Controls[I].BoundsRect;
        ExcludeClipRect(DC,R.Left,R.Top,R.Right,R.Bottom);
      end;
    Winapi.Windows.FillRect(DC,ClientRect,Brush.Handle);
  finally
    RestoreDC(DC,Saved);
  end;
end;

function Blank(W,H: Integer; Color: TColor): TBitmap;
begin
  CheckSize(W,H);
  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf32bit;
    Result.SetSize(W,H);
    Result.Canvas.Brush.Color := Color;
    Result.Canvas.FillRect(Rect(0,0,W,H));
  except
    Result.Free;
    raise;
  end;
end;

function Clone(B: TBitmap): TBitmap;
begin
  Result := TBitmap.Create;
  try
    Result.Assign(B);
  except
    Result.Free;
    raise;
  end;
end;

constructor TPaintForm.Create(AOwner: TComponent);
var Image: TBitmap;
begin
  inherited Create(AOwner);
  Caption := 'AeonPaint';
  Font.Name := '맑은 고딕';
  Font.Size := 9;
  Position := poScreenCenter;
  ClientWidth := 1160;
  ClientHeight := 720;
  Constraints.MinWidth := 905;
  Constraints.MinHeight := 540;
  KeyPreview := True;
  OnKeyDown := KeyPressed;
  OnCloseQuery := Closing;
  Documents := TObjectList<TPaintDocument>.Create;
  TaperTail := TList<TTaperSection>.Create;
  TextFont := TFont.Create;
  TextFont.Assign(Font);
  TextFont.Size := 18;
  Ink := Palette[0];
  Paper := clWhite;
  BuildUI;
  Image := Blank(960,540,Paper);
  try AddDocument(Image,''); finally Image.Free; end;
end;

destructor TPaintForm.Destroy;
begin
  TaperTail.Free;
  CompositeBuffer.Free;
  Piece.Free;
  Work.Free;
  TextFont.Free;
  Documents.Free;
  inherited;
end;

procedure TPaintForm.BuildUI;
const
  LayerIcons: array[0..3] of TPaintIcon = (piLayerAdd,piLayerDelete,piLayerUp,piLayerDown);
  LayerHints: array[0..3] of string = ('투명 레이어 추가','레이어 삭제','위로 이동','아래로 이동');
var
  Bar, Options, Rail, Body, ZoomPanel, LayerPanel, LayerHeader: TPanel;
  Logo: TImage;
  MenuBar: TMainMenu;
  Group: TMenuItem;
  T: TTool;
  Swatch: TPanel;
  I, Row: Integer;
  procedure MenuGroup(const S: string);
  begin
    Group := TMenuItem.Create(Self);
    Group.Caption := S;
    MenuBar.Items.Add(Group);
  end;
  procedure Item(const S: string; C: TCommand; const Keys: string = '');
  var M: TMenuItem;
  begin
    M := TMenuItem.Create(Self);
    M.Caption := S;
    M.Tag := Ord(C);
    M.ShortCut := TextToShortCut(Keys);
    M.OnClick := CommandClick;
    Group.Add(M);
  end;
  function Panel(Host: TWinControl; Side: TAlign; Size: Integer; Tone: TColor): TPanel;
  begin
    Result := TPanel.Create(Self);
    Result.Parent := Host;
    Result.BevelOuter := bvNone;
    Result.ParentBackground := False;
    Result.StyleElements := [];
    Result.Color := Tone;
    if Side = alLeft then Result.Width := Size else Result.Height := Size;
    Result.Align := Side;
  end;
  procedure LabelAt(Host: TPanel; const S: string; X,Y,Size: Integer; Tone: TColor);
  var L: TLabel;
  begin
    L := TLabel.Create(Self);
    L.Parent := Host;
    L.StyleElements := [];
    L.Font.Name := '맑은 고딕';
    L.Font.Size := Size;
    L.Font.Color := Tone;
    if Size >= 14 then L.Font.Style := [fsBold];
    L.Caption := S;
    L.Left := X;
    L.Top := Y;
  end;
  function IconButton(Host: TPanel; const S: string; Icon: TPaintIcon;
    X,Y: Integer; Handler: TNotifyEvent; Value: Integer): TPaintButton;
  begin
    Result := TPaintButton.Create(Self);
    Result.Parent := Host;
    Result.Flat := True;
    Result.SetBounds(X,Y,36,36);
    Result.Icon := Icon;
    Result.Caption := S;
    Result.Hint := S;
    Result.ShowHint := True;
    Result.Cursor := crHandPoint;
    Result.Tag := Value;
    Result.OnClick := Handler;
  end;
  function Combo(Host: TPanel; X,Y,W: Integer): TComboBox;
  begin
    Result := TComboBox.Create(Self);
    Result.Parent := Host;
    Result.SetBounds(X,Y,W,26);
    Result.Style := csDropDownList;
  end;
  function Readout(X,W: Integer): TPanel;
  begin
    Result := TPanel.Create(Self);
    Result.Parent := Status;
    Result.ParentBackground := False;
    Result.StyleElements := [];
    Result.Color := Navy;
    Result.Font.Color := PaleBlue;
    Result.BevelOuter := bvNone;
    Result.Alignment := taLeftJustify;
    Result.SetBounds(X,0,W,Status.Height);
  end;
  function ZoomButton(X: Integer; const Sign,Tip: string; C: TCommand): TSpeedButton;
  begin
    Result := TSpeedButton.Create(Self);
    Result.Parent := ZoomPanel;
    Result.SetBounds(X,4,28,28);
    Result.Caption := Sign;
    Result.Flat := True;
    Result.Font.Size := 13;
    Result.Hint := Tip;
    Result.ShowHint := True;
    Result.Tag := Ord(C);
    Result.OnClick := CommandClick;
  end;
begin
  MenuBar := TMainMenu.Create(Self);
  Menu := MenuBar;
  MenuGroup('파일(&F)');
  Item('새 탭',acNewTab,'Ctrl+T'); Item('탭 닫기',acCloseTab,'Ctrl+W');
  Item('새 그림',acNew,'Ctrl+N'); Item('열기…',acOpen,'Ctrl+O');
  Item('저장',acSave,'Ctrl+S'); Item('다른 이름으로 저장…',acSaveAs,'F12');
  Item('보이는 레이어를 이미지로 내보내기…',acExport,'Ctrl+Shift+E');
  Item('끝내기',acExit,'Alt+F4');
  MenuGroup('편집(&E)');
  Item('실행 취소',acUndo,'Ctrl+Z'); Item('다시 실행',acRedo,'Ctrl+Y');
  Item('잘라내기',acCut,'Ctrl+X'); Item('복사',acCopy,'Ctrl+C');
  Item('붙여넣기',acPaste,'Ctrl+V'); Item('선택 삭제',acDelete,'Del');
  Item('모두 선택',acAll,'Ctrl+A');
  Item('표시되는 레이어 복사',acCopyVisible,'Ctrl+Shift+C');
  Item('색 반전',acInvert,'Ctrl+Shift+I');
  MenuGroup('이미지(&I)');
  Item('선택 영역 자르기',acCrop,'Ctrl+Shift+X'); Item('이미지 크기 조정…',acResize,'Ctrl+Alt+W');
  Item('캔버스 크기…',acCanvas,'Ctrl+E'); Item('오른쪽 90° 회전',acCW);
  Item('좌우 뒤집기',acMirror); Item('상하 뒤집기',acFlip);
  MenuGroup('보기(&V)');
  Item('다음 탭',acNextTab,'Ctrl+Tab'); Item('이전 탭',acPrevTab,'Ctrl+Shift+Tab');
  Item('확대',acZoomIn); Item('축소',acZoomOut); Item('실제 크기',acActual,'Ctrl+0');
  MenuGroup('서식(&T)');
  Item('텍스트 글꼴…',acFont); Item('전경색…',acInk); Item('배경색…',acPaper);
  MenuGroup('도움말(&H)');
  Item('AeonPaint 정보…',acAbout,'F1');

  Bar := Panel(Self,alTop,54,Navy);
  Logo := TImage.Create(Self);
  Logo.Parent := Bar;
  Logo.SetBounds(12,11,32,32);
  Logo.Picture.Icon.Assign(Application.Icon);
  Logo.Stretch := True;
  LabelAt(Bar,'AeonPaint',52,9,17,PaleBlue);
  IconButton(Bar,'새 그림 (Ctrl+N)',piNew,166,9,CommandClick,Ord(acNew));
  IconButton(Bar,'열기 (Ctrl+O)',piOpen,206,9,CommandClick,Ord(acOpen));
  IconButton(Bar,'저장 (Ctrl+S)',piSave,246,9,CommandClick,Ord(acSave));
  UndoButton := IconButton(Bar,'실행 취소 (Ctrl+Z)',piUndo,310,9,CommandClick,Ord(acUndo));
  RedoButton := IconButton(Bar,'다시 실행 (Ctrl+Y)',piRedo,350,9,CommandClick,Ord(acRedo));
  IconButton(Bar,'붙여넣기 (Ctrl+V)',piPaste,410,9,CommandClick,Ord(acPaste));

  TabBar := Panel(Self,alTop,38,PanelBlue);
  TabBar.Top := 0;
  AddButton := TSpeedButton.Create(Self);
  AddButton.Parent := TabBar;
  AddButton.Caption := '+';
  AddButton.Font.Size := 14;
  AddButton.Hint := '새 탭 (Ctrl+T)';
  AddButton.ShowHint := True;
  AddButton.Tag := Ord(acNewTab);
  AddButton.OnClick := CommandClick;
  PrevButton := TSpeedButton.Create(Self);
  PrevButton.Parent := TabBar;
  PrevButton.Caption := '‹';
  PrevButton.Tag := Ord(acPrevTab);
  PrevButton.OnClick := CommandClick;
  NextButton := TSpeedButton.Create(Self);
  NextButton.Parent := TabBar;
  NextButton.Caption := '›';
  NextButton.Tag := Ord(acNextTab);
  NextButton.OnClick := CommandClick;
  TabBar.OnResize := ArrangeTabs;
  Status := Panel(Self,alBottom,36,Navy);
  Coordinates := Readout(12,155);
  SelectionSize := Readout(170,175);
  CanvasSize := Readout(348,242);
  ZoomPanel := Panel(Status,alRight,0,Navy);
  ZoomPanel.Width := 270;
  ZoomBox := Combo(ZoomPanel,0,6,70);
  for I in Zooms do ZoomBox.Items.Add(IntToStr(I)+'%');
  ZoomBox.ItemIndex := 3;
  ZoomBox.OnChange := ZoomChanged;
  MinusButton := ZoomButton(76,'−','축소',acZoomOut);
  ZoomSlider := TTrackBar.Create(Self);
  ZoomSlider.Parent := ZoomPanel;
  ZoomSlider.SetBounds(105,5,128,27);
  ZoomSlider.TickStyle := tsNone;
  ZoomSlider.Min := Low(Zooms);
  ZoomSlider.Max := High(Zooms);
  ZoomSlider.PageSize := 1;
  ZoomSlider.Position := 3;
  ZoomSlider.Hint := '확대/축소 배율';
  ZoomSlider.ShowHint := True;
  ZoomSlider.OnChange := ZoomChanged;
  PlusButton := ZoomButton(234,'+','확대',acZoomIn);
  Body := Panel(Self,alClient,0,WorkspaceBlue);
  Rail := Panel(Body,alLeft,112,PanelBlue);
  LabelAt(Rail,'도구',17,17,10,SkyBlue);
  LabelAt(Rail,'도형',17,238,10,SkyBlue);
  for T := Low(TTool) to High(TTool) do
  begin
    I := Ord(T);
    if T < ptLine then Row := 48 + I div 2 * 44
    else begin Dec(I,Ord(ptLine)); Row := 268 + I div 2 * 44; end;
    ToolButtons[T] := IconButton(Rail,Names[T],TPaintIcon(Ord(T)),
      14 + (I mod 2)*46,Row,ToolClick,Ord(T));
    ToolButtons[T].GroupIndex := 1;
  end;
  BrushPopup := TPopupMenu.Create(Self);
  BrushPopup.OwnerDraw := True;
  BrushPopup.AutoHotkeys := maManual;
  for var Kind := Low(TInkStyle) to High(TInkStyle) do
  begin
    var Entry := TMenuItem.Create(BrushPopup);
    Entry.Caption := BrushNames[Kind];
    Entry.Tag := Ord(Kind);
    Entry.OnClick := BrushChanged;
    Entry.OnMeasureItem := MeasureBrushItem;
    Entry.OnDrawItem := DrawBrushItem;
    BrushPopup.Items.Add(Entry);
  end;
  ToolButtons[ptBrush].Hint := '붓 · 브러시 스타일 선택';
  Options := Panel(Body,alTop,50,HoverBlue);
  LabelAt(Options,'색상',12,14,10,PaleBlue);
  InkButton := IconButton(Options,'전경색',piInk,48,7,CommandClick,Ord(acInk));
  PaperButton := IconButton(Options,'배경색',piPaper,84,7,CommandClick,Ord(acPaper));
  for I := Low(Palette) to High(Palette) do
  begin
    Swatch := TPanel.Create(Self);
    Swatch.Parent := Options;
    Swatch.SetBounds(130+I*19,16,16,17);
    Swatch.ParentBackground := False;
    Swatch.StyleElements := [];
    Swatch.Cursor := crHandPoint;
    Swatch.Color := Palette[I];
    Swatch.BevelOuter := bvNone;
    Swatch.Hint := '왼쪽 클릭: 전경색 / 오른쪽 클릭: 배경색';
    Swatch.ShowHint := True;
    Swatch.OnMouseDown := ColorClick;
  end;
  LabelAt(Options,'굵기',374,14,10,PaleBlue);
  WidthBox := Combo(Options,414,12,64);
  for I := 1 to 32 do WidthBox.Items.Add(IntToStr(I)+' px');
  WidthBox.ItemIndex := 0;
  WidthSlider := TTrackBar.Create(Self);
  WidthSlider.Parent := Options;
  WidthSlider.SetBounds(484,11,132,29);
  WidthSlider.Min := 1;
  WidthSlider.Max := WidthBox.Items.Count;
  WidthSlider.Position := 1;
  WidthSlider.PageSize := 4;
  WidthSlider.TickStyle := tsNone;
  WidthSlider.Hint := '선 굵기';
  WidthSlider.ShowHint := True;
  WidthSlider.OnChange := WidthChanged;
  WidthBox.OnChange := WidthChanged;
  Filled := TCheckBox.Create(Self);
  Filled.Parent := Options;
  Filled.SetBounds(624,12,102,26);
  Filled.Caption := '도형 채우기';
  Handwriting := TCheckBox.Create(Self);
  Handwriting.Parent := Options;
  Handwriting.SetBounds(624,12,130,26);
  Handwriting.Caption := '손글씨 스타일';
  Handwriting.Hint := '획의 시작과 끝을 가늘게 그립니다';
  Handwriting.ShowHint := True;
  Scroll := TPaintWorkspace.Create(Self);
  LayerPanel := Panel(Body,alRight,0,PanelBlue);
  LayerPanel.Width := 212;
  LayerHeader := Panel(LayerPanel,alTop,68,PanelBlue);
  LabelAt(LayerHeader,'레이어',10,4,11,PaleBlue);
  for I := 0 to High(LayerButtons) do
  begin
    LayerButtons[I] := IconButton(LayerHeader,LayerHints[I],LayerIcons[I],
      8+I*49,27,LayerCommand,I);
    LayerButtons[I].Width := 44;
  end;
  LayerList := TLayerCheckList.Create(Self);
  LayerList.Parent := LayerPanel;
  LayerList.Style := lbOwnerDrawFixed;
  LayerList.ItemHeight := MulDiv(54,CurrentPPI,96);
  LayerList.BorderStyle := bsNone;
  LayerList.StyleElements := WorkspaceScrollbarStyle;
  LayerList.Color := PanelBlue;
  LayerList.Font.Color := PaleBlue;
  LayerList.OnDrawItem := DrawLayer;
  LayerList.Align := alClient;
  LayerList.Hint := '체크하면 표시 · 이름을 두 번 클릭하면 이름 변경';
  LayerList.ShowHint := True;
  LayerList.OnClick := LayerClick;
  LayerList.OnClickCheck := LayerCheck;
  LayerList.OnDblClick := LayerCommand;
  Scroll.Parent := Body;
  Scroll.Align := alClient;
  Scroll.BorderStyle := bsNone;
  // VCL styles the non-client scrollbars; PaintWindow draws the canvas workspace.
  Scroll.StyleElements := WorkspaceScrollbarStyle;
  Scroll.Color := WorkspaceBlue;
  Scroll.ParentBackground := False;
  // Doc/Work are already complete off-screen buffers.
  Scroll.DoubleBuffered := False;
  View := TPaintBox.Create(Self);
  View.ControlStyle := View.ControlStyle+[csOpaque];
  View.Parent := Scroll;
  View.SetBounds(24,24,1,1);
  for T := Low(TTool) to High(TTool) do
  begin
    var H := LoadImage(HInstance,PChar('CUR_'+CursorNames[T]),IMAGE_CURSOR,
      GetSystemMetrics(SM_CXCURSOR),GetSystemMetrics(SM_CYCURSOR),0);
    if H=0 then RaiseLastOSError;
    Screen.Cursors[ToolCursorBase+Ord(T)] := H;
  end;
  TApplicationEvents.Create(Self).OnMessage := HandleWheel;
  View.OnPaint := PaintCanvas;
  View.OnMouseDown := Down;
  View.OnMouseMove := Move;
  View.OnMouseLeave := LeaveCanvas;
  View.OnMouseUp := Up;
  BuildContextMenu;
  View.PopupMenu := ContextMenu;
end;

destructor TPaintDocument.Destroy;
begin
  Tab.Free;
  Mask.Free;
  MoveBase.Free;
  Layers.Free;
  UndoList.Free;
  RedoList.Free;
  inherited;
end;

function TPaintDocument.DisplayName: string;
begin
  Result := ExtractFileName(FileName);
  if Result='' then Result := Format('제목 없음 %d',[Number]);
end;

function TPaintDocument.Doc: TBitmap;
begin
  Result := Layers.Layer.Image;
end;

procedure TPaintForm.AddDocument(var Image: TBitmap; const Path: string; Loaded: TLayerStack);
var Page: TPaintDocument;
begin
  Inc(DocumentNumber);
  Page := TPaintDocument.Create;
  try
    Page.Number := DocumentNumber;
    if Loaded=nil then
    begin
      Page.Layers := TLayerStack.Create;
      Page.Layers.Add(TPaintLayer.Create);
      Page.Layers.Layer.Name := '배경';
      Page.Layers.Layer.Replace(Image);
    end else Page.Layers := Loaded;
    Page.UndoList := TObjectList<TLayerStack>.Create;
    Page.RedoList := TObjectList<TLayerStack>.Create;
    Page.FileName := Path;
    Page.Zoom := 100;
    Page.ViewOrigin := Point(24,24);
    Page.Tool := ptPencil;
    Page.Tab := TPanel.Create(TabBar);
    Page.Tab.Parent := TabBar;
    Page.Tab.BevelOuter := bvNone;
    Page.Tab.StyleElements := [];
    Page.Tab.ParentBackground := False;
    Page.Tab.Tag := NativeInt(Page);
    Page.Tab.OnClick := TabClick;
    Page.Title := TLabel.Create(Page.Tab);
    Page.Title.Parent := Page.Tab;
    Page.Title.AutoSize := False;
    Page.Title.Layout := tlCenter;
    Page.Title.EllipsisPosition := epEndEllipsis;
    Page.Title.ShowAccelChar := False;
    Page.Title.ShowHint := True;
    Page.Title.StyleElements := [];
    Page.Title.Tag := NativeInt(Page);
    Page.Title.OnClick := TabClick;
    Page.CloseButton := TSpeedButton.Create(Page.Tab);
    Page.CloseButton.Parent := Page.Tab;
    Page.CloseButton.Flat := True;
    Page.CloseButton.Caption := '×';
    Page.CloseButton.Hint := '탭 닫기';
    Page.CloseButton.ShowHint := True;
    Page.CloseButton.Tag := NativeInt(Page);
    Page.CloseButton.OnClick := CloseClick;
    Documents.Add(Page);
  except
    Page.Free;
    raise;
  end;
  ActivateDocument(Page);
end;

procedure TPaintForm.OpenDocument(const Path: string);
var Page: TPaintDocument; Picture: TPicture; Image: TBitmap;
begin
  for Page in Documents do
    if SameFileName(Page.FileName,Path) then
    begin
      ActivateDocument(Page);
      Exit;
    end;
  Image := nil;
  if SameText(ExtractFileExt(Path),'.aeon') then
  begin
    AddDocument(Image,Path,TLayerStack.ReadProject(Path));
    Exit;
  end;
  Picture := TPicture.Create;
  try
    Picture.LoadFromFile(Path);
    Image := Blank(Picture.Width,Picture.Height,clWhite);
    Image.Canvas.Draw(0,0,Picture.Graphic);
    AddDocument(Image,Path);
  finally
    Image.Free;
    Picture.Free;
  end;
end;

procedure TPaintForm.ActivateDocument(Page: TPaintDocument);
var I: Integer;
begin
  if Current<>Page then
  begin
    CancelDrag;
    if Assigned(Current) then
    begin
      Current.ViewOrigin := Point(View.Left,View.Top);
    end;
    Current := Page;
    RefreshLayers;
    for I := Low(Zooms) to High(Zooms) do
      if Zooms[I]=Current.Zoom then ZoomBox.ItemIndex := I;
    ToolButtons[Current.Tool].Down := True;
    View.Cursor := ToolCursorBase+Ord(Current.Tool);
    WheelRemainder := 0;
    UpdateView;
    PlaceCanvas(Page.ViewOrigin);
  end;
  ArrangeTabs(nil);
end;

procedure TPaintForm.ArrangeTabs(Sender: TObject);
var I,N,Slots,W,X,ButtonW,Available,Active: Integer; P: TPaintDocument;
begin
  if (Current=nil) or (csDestroying in ComponentState) then Exit;
  ButtonW := MulDiv(34,CurrentPPI,96);
  N := Documents.Count;
  Available := Max(1,TabBar.ClientWidth-ButtonW-12);
  Slots := Max(1,Available div MulDiv(118,CurrentPPI,96));
  if N>Slots then
  begin
    Dec(Available,ButtonW*2);
    Slots := Max(1,Available div MulDiv(118,CurrentPPI,96));
  end;
  W := Min(MulDiv(174,CurrentPPI,96),Available div Min(N,Slots));
  Active := Documents.IndexOf(Current);
  FirstVisible := EnsureRange(FirstVisible,Max(0,Active-Slots+1),Min(Active,Max(0,N-Slots)));
  X := 6;
  for I := 0 to N-1 do
  begin
    P := Documents[I];
    P.Tab.Visible := (I>=FirstVisible) and (I<FirstVisible+Slots);
    if not P.Tab.Visible then Continue;
    P.Tab.SetBounds(X,3,W-3,TabBar.Height-5);
    P.Title.SetBounds(9,0,W-ButtonW-13,P.Tab.Height);
    P.CloseButton.SetBounds(P.Tab.Width-ButtonW,2,ButtonW-2,P.Tab.Height-4);
    if P=Current then begin P.Tab.Color := HoverBlue; P.Title.Font.Color := clWhite; end
    else begin P.Tab.Color := Navy; P.Title.Font.Color := PaleBlue; end;
    Inc(X,W);
  end;
  AddButton.SetBounds(X,3,ButtonW,TabBar.Height-5);
  PrevButton.Visible := N>Slots;
  NextButton.Visible := N>Slots;
  PrevButton.SetBounds(TabBar.Width-2*ButtonW-4,3,ButtonW,TabBar.Height-5);
  NextButton.SetBounds(TabBar.Width-ButtonW-4,3,ButtonW,TabBar.Height-5);
end;

procedure TPaintForm.TabClick(Sender: TObject);
begin
  ActivateDocument(TPaintDocument(TComponent(Sender).Tag));
end;

procedure TPaintForm.CloseClick(Sender: TObject);
begin
  PostMessage(Handle,WM_APP+23,TPaintDocument(TComponent(Sender).Tag).Number,0);
end;

procedure TPaintForm.DeferredClose(var Msg: TMessage);
var Page: TPaintDocument;
begin
  for Page in Documents do
    if Page.Number=Integer(Msg.WParam) then begin CloseDocument(Page); Exit; end;
end;

procedure TPaintForm.CloseDocument(Page: TPaintDocument);
var I: Integer; Next: TPaintDocument;
begin
  if Documents.Count=1 then begin Close; Exit; end;
  Next := Current;
  if Page=Current then
  begin
    I := Documents.IndexOf(Page);
    if I<Documents.Count-1 then Inc(I) else Dec(I);
    Next := Documents[I];
  end;
  ActivateDocument(Page);
  if not MayReplace then Exit;
  ActivateDocument(Next);
  Documents.Remove(Page);
  ArrangeTabs(nil);
end;

procedure TPaintForm.BuildContextMenu;
var Root,Sub: TMenuItem;
  function Add(Parent: TMenuItem; const Title: string; C: TCommand; const Keys: string = ''): TMenuItem;
  begin
    Result := TMenuItem.Create(ContextMenu);
    Result.Caption := Title;
    Result.Tag := Ord(C);
    Result.ShortCut := TextToShortCut(Keys);
    Result.OnClick := CommandClick;
    Parent.Add(Result);
  end;
begin
  ContextMenu := TPopupMenu.Create(Self);
  Root := ContextMenu.Items;
  Add(Root,'잘라내기',acCut,'Ctrl+X'); Add(Root,'복사',acCopy,'Ctrl+C');
  Add(Root,'붙여넣기',acPaste,'Ctrl+V'); Root.Add(NewLine);
  Add(Root,'표시되는 레이어 복사',acCopyVisible,'Ctrl+Shift+C');
  Add(Root,'자르기',acCrop,'Ctrl+Shift+X'); Root.Add(NewLine);
  Add(Root,'모두 선택',acAll,'Ctrl+A'); Add(Root,'선택 영역 반전',acInverseSelection);
  Add(Root,'삭제',acDelete,'Del'); Root.Add(NewLine);
  Add(Root,'배경 제거',acRemoveBG); Add(Root,'주변 무늬로 지우기',acHeal);
  Sub := Add(Root,'회전',acCW);
  Add(Sub,'오른쪽 90°',acCW); Add(Sub,'왼쪽 90°',acCCW); Add(Sub,'180°',acHalf);
  Sub := Add(Root,'대칭 이동',acMirror);
  Add(Sub,'좌우 뒤집기',acMirror); Add(Sub,'상하 뒤집기',acFlip);
  Add(Root,'크기 조정…',acResize,'Ctrl+Alt+W'); Add(Root,'색 반전',acInvert,'Ctrl+Shift+I');
  ContextMenu.OnPopup := ContextOpening;
end;

procedure TPaintForm.ContextOpening(Sender: TObject);
var I: Integer; M: TMenuItem;
begin
  for I := 0 to ContextMenu.Items.Count-1 do
  begin
    M := ContextMenu.Items[I];
    case TCommand(M.Tag) of
      acCut,acCopy,acDelete,acCrop: M.Enabled := Current.HasSelection;
      acPaste: M.Enabled := IsClipboardFormatAvailable(CF_BITMAP) or
        IsClipboardFormatAvailable(CF_DIB) or IsClipboardFormatAvailable(CF_DIBV5) or
        IsClipboardFormatAvailable(RegisterClipboardFormat('PNG'));
      acHeal: M.Enabled := Current.HasSelection and ((Current.Mask<>nil) or
        (Current.Selection.Width<Current.Doc.Width) or (Current.Selection.Height<Current.Doc.Height));
    end;
  end;
end;

procedure TPaintForm.UpdateView;
var S: string;
begin
  Handwriting.Visible := Current.Tool in [ptPencil,ptBrush];
  Filled.Visible := not Handwriting.Visible;
  S := Current.DisplayName;
  if Current.Dirty then S := S+' *';
  Current.Title.Caption := S;
  Current.Title.Hint := Current.FileName;
  Caption := S+' — AeonPaint';
  View.Width := Max(1,MulDiv(Current.Doc.Width,Current.Zoom,100));
  View.Height := Max(1,MulDiv(Current.Doc.Height,Current.Zoom,100));
  RefreshCoordinates;
  var A := Current.Doc.Width;
  var B := Current.Doc.Height;
  while B<>0 do
  begin
    var Remainder := A mod B;
    A := B;
    B := Remainder;
  end;
  CanvasSize.Caption := Format('캔버스  %d × %d px  (%d:%d)',
    [Current.Doc.Width,Current.Doc.Height,Current.Doc.Width div A,Current.Doc.Height div A]);
  ShowSelectionSize;
  ZoomSlider.Position := ZoomBox.ItemIndex;
  MinusButton.Enabled := ZoomBox.ItemIndex>Low(Zooms);
  PlusButton.Enabled := ZoomBox.ItemIndex<High(Zooms);
  InkButton.ColorSample := Ink;
  PaperButton.ColorSample := Paper;
  InkButton.Invalidate;
  PaperButton.Invalidate;
  UndoButton.Enabled := Current.UndoList.Count > 0;
  RedoButton.Enabled := Current.RedoList.Count > 0;
  View.Invalidate;
end;

procedure TPaintForm.CancelDrag;
begin
  StrokeCoverage := nil;
  TaperTail.Clear;
  StrokeLength := 0;
  Dragging := False;
  Moving := False;
  FreeAndNil(Work);
  FreeAndNil(Piece);
  if Assigned(Current) then ShowSelectionSize;
  if Assigned(View) then View.Invalidate;
end;

procedure TPaintForm.ClearSelection;
begin
  Current.HasSelection := False;
  FreeAndNil(Current.Mask);
  FreeAndNil(Current.MoveBase);
end;

procedure TPaintForm.PickTool(Value: TTool);
begin
  CancelDrag;
  if Value <> ptSelect then ClearSelection;
  Current.Tool := Value;
  View.Cursor := ToolCursorBase+Ord(Value);
  ToolButtons[Current.Tool].Down := True;
  UpdateView;
end;

procedure TPaintForm.ToolClick(Sender: TObject);
begin
  PickTool(TTool(TComponent(Sender).Tag));
  if Current.Tool=ptBrush then
  begin
    var Button := ToolButtons[ptBrush];
    var Anchor := Button.ClientToScreen(Point(Button.Width,0));
    BrushPopup.Popup(Anchor.X,Anchor.Y);
  end;
end;

procedure TPaintForm.CommandClick(Sender: TObject);
begin
  Execute(TCommand(TComponent(Sender).Tag));
end;

procedure TPaintForm.ColorClick(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
begin
  if Button = mbRight then Paper := TPanel(Sender).Color else Ink := TPanel(Sender).Color;
  UpdateView;
end;

procedure TPaintForm.BrushChanged(Sender: TObject);
begin
  BrushStyle := TInkStyle(TMenuItem(Sender).Tag);
  PickTool(ptBrush);
end;

procedure TPaintForm.MeasureBrushItem(Sender: TObject; C: TCanvas; var Width,Height: Integer);
begin
  Width := MulDiv(222,CurrentPPI,96);
  Height := MulDiv(36,CurrentPPI,96);
end;

procedure TPaintForm.DrawBrushItem(Sender: TObject; C: TCanvas; Area: TRect; Selected: Boolean);
const PW = 72; PH = 22;
var Index: Integer; Bitmap: TBitmap; Seg: TBrushSegment; P,Q: TPointF;
    Coverage: array[0..PH-1,0..PW-1] of Byte;
    Arc: array[5..PW-6] of Double;
    BG,FG: Cardinal; Row: PCardinal; K: Integer; Target: TRect;
  function Blend(Back,Front: Byte): Cardinal;
  begin Result := (Back*(255-K)+Front*K+127) div 255; end;
begin
  Index := TMenuItem(Sender).Tag;
  if Selected then C.Brush.Color := HoverBlue else C.Brush.Color := PanelBlue;
  C.Font.Color := PaleBlue;
  C.FillRect(Area);
  if TInkStyle(Index)=BrushStyle then
  begin
    var Back := C.Brush.Color;
    C.Brush.Color := SkyBlue;
    C.FillRect(Rect(Area.Left+3,Area.Top+6,Area.Left+6,Area.Bottom-6));
    C.Brush.Color := Back;
  end;
  C.TextOut(Area.Left+12,Area.Top+(Area.Height-C.TextHeight('가')) div 2,BrushNames[TInkStyle(Index)]);
  FillChar(Coverage,SizeOf(Coverage),0);
  Arc[5] := 0;
  P := PointF(5,PH/2);
  for var X := 6 to PW-6 do
  begin
    Q := PointF(X,PH/2-4*Sin((X-5)*2*Pi/(PW-11)));
    Arc[X] := Arc[X-1]+Hypot(Q.X-P.X,Q.Y-P.Y);
    P := Q;
  end;
  P := PointF(5,PH/2);
  for var X := 6 to PW-6 do
  begin
    Q := PointF(X,PH/2-4*Sin((X-5)*2*Pi/(PW-11)));
    var Diameter: Double := 8;
    if Handwriting.Checked then
    begin
      var Mid := (Arc[X-1]+Arc[X])*0.5;
      Diameter := HandwritingWidth(Diameter,Mid,Arc[High(Arc)]-Mid);
    end;
    Seg.Init(P,Q,Diameter,TInkStyle(Index),71);
    for var J := 0 to PH-1 do
      for var I := Max(0,X-7) to Min(PW-1,X+6) do
        Coverage[J,I] := Max(Integer(Coverage[J,I]),Seg.Coverage(I,J));
    P := Q;
  end;
  BG := ColorToRGB(C.Brush.Color); FG := ColorToRGB(PaleBlue);
  Bitmap := TBitmap.Create;
  try
    Bitmap.PixelFormat := pf32bit;
    Bitmap.SetSize(PW,PH);
    for var J := 0 to PH-1 do
    begin
      Row := Bitmap.ScanLine[J];
      for var I := 0 to PW-1 do
      begin
        K := Coverage[J,I];
        Row[I] := (Blend(GetRValue(BG),GetRValue(FG)) shl 16) or
          (Blend(GetGValue(BG),GetGValue(FG)) shl 8) or Blend(GetBValue(BG),GetBValue(FG));
      end;
    end;
    Target := Area;
    Target.Right := Area.Right-4;
    Target.Left := Target.Right-MulDiv(PW,CurrentPPI,96);
    Target.Top := Area.CenterPoint.Y-MulDiv(PH,CurrentPPI,96) div 2;
    Target.Bottom := Target.Top+MulDiv(PH,CurrentPPI,96);
    C.StretchDraw(Target,Bitmap);
  finally Bitmap.Free; end;
end;

procedure TPaintForm.WidthChanged(Sender: TObject);
begin
  if Sender=WidthSlider then
    WidthBox.ItemIndex := WidthSlider.Position-1
  else if WidthBox.ItemIndex>=0 then
    WidthSlider.Position := WidthBox.ItemIndex+1;
end;

procedure TPaintForm.ZoomChanged(Sender: TObject);
begin
  if Sender=ZoomSlider then SetZoomIndex(ZoomSlider.Position)
  else SetZoomIndex(ZoomBox.ItemIndex);
end;

procedure TPaintForm.SetZoomIndex(Index: Integer);
begin
  if Current=nil then Exit;
  Index := EnsureRange(Index,Low(Zooms),High(Zooms));
  if Current.Zoom=Zooms[Index] then Exit;
  CancelDrag;
  Current.Zoom := Zooms[Index];
  ZoomBox.ItemIndex := Index;
  UpdateView;
end;

procedure TPaintForm.PlaceCanvas(const Origin: TPoint);
var X,Y: Integer;
begin
  // Keep enough workspace on either side even when the image fits the viewport.
  X := Max(24,Origin.X);
  Y := Max(24,Origin.Y);
  Scroll.DisableAlign;
  try
    Scroll.HorzScrollBar.Position := 0;
    Scroll.VertScrollBar.Position := 0;
    View.SetBounds(X,Y,View.Width,View.Height);
    if Origin.X<X then
      Scroll.HorzScrollBar.Margin := Max(0,Scroll.Width-Origin.X-View.Width)
    else Scroll.HorzScrollBar.Margin := 0;
    if Origin.Y<Y then
      Scroll.VertScrollBar.Margin := Max(0,Scroll.Height-Origin.Y-View.Height)
    else Scroll.VertScrollBar.Margin := 0;
  finally
    Scroll.EnableAlign;
  end;
  Scroll.HorzScrollBar.Position := X-Origin.X;
  Scroll.VertScrollBar.Position := Y-Origin.Y;
  RefreshCoordinates;
end;

procedure TPaintForm.HandleWheel(var Msg: TMsg; var Handled: Boolean);
var Pt,OnImage,InViewport: TPoint; Index,Steps,OldZoom: Integer;
begin
  if Msg.message<>WM_MOUSEWHEEL then Exit;
  if (Msg.wParam and MK_CONTROL)=0 then begin WheelRemainder := 0; Exit; end;
  if (Current=nil) or (Screen.ActiveForm<>Self) then Exit;
  Pt := SmallPointToPoint(TSmallPoint(Longint(Msg.lParam)));
  OnImage := View.ScreenToClient(Pt);
  if (WindowFromPoint(Pt)<>Scroll.Handle) or not View.ClientRect.Contains(OnImage) then Exit;
  Handled := True;
  if Dragging then Exit;
  Inc(WheelRemainder,SmallInt(HiWord(Msg.wParam)));
  Steps := WheelRemainder div WHEEL_DELTA;
  WheelRemainder := WheelRemainder mod WHEEL_DELTA;
  Index := EnsureRange(ZoomBox.ItemIndex+Steps,Low(Zooms),High(Zooms));
  if Index=ZoomBox.ItemIndex then Exit;
  InViewport := Scroll.ScreenToClient(Pt);
  OldZoom := Current.Zoom;
  SetZoomIndex(Index);
  PlaceCanvas(Point(InViewport.X-MulDiv(OnImage.X,Current.Zoom,OldZoom),
    InViewport.Y-MulDiv(OnImage.Y,Current.Zoom,OldZoom)));
end;

procedure TPaintForm.ShowCoordinates(X,Y: Integer);
var P: TPoint;
begin
  if (Current=nil) or not View.ClientRect.Contains(Point(X,Y)) then
    LeaveCanvas(nil)
  else
  begin
    P := ImagePoint(X,Y);
    Coordinates.Caption := Format('좌표  %d, %d px',[P.X,P.Y]);
  end;
end;

procedure TPaintForm.LeaveCanvas(Sender: TObject);
begin
  Coordinates.Caption := '좌표  —';
end;

procedure TPaintForm.RefreshCoordinates;
var P: TPoint;
begin
  P := Mouse.CursorPos;
  if WindowFromPoint(P)<>Scroll.Handle then LeaveCanvas(nil)
  else
  begin
    P := View.ScreenToClient(P);
    ShowCoordinates(P.X,P.Y);
  end;
end;

procedure TPaintForm.ShowSelectionSize;
var R: TRect;
begin
  if Dragging and (Current.Tool=ptSelect) then R := Target
  else if Current.HasSelection then R := Current.Selection
  else
  begin
    SelectionSize.Caption := '선택  —';
    Exit;
  end;
  SelectionSize.Caption := Format('선택  %d × %d px',[R.Width,R.Height]);
end;

procedure TPaintForm.RefreshLayers;
var P: TPaintLayer; Row,First: Integer;
begin
  First := LayerList.TopIndex;
  LayerList.Items.BeginUpdate;
  try
    LayerList.Clear;
    for var I := Current.Layers.Count-1 downto 0 do
    begin
      P := Current.Layers[I];
      Row := LayerList.Items.Add(P.Name);
      LayerList.Checked[Row] := P.Visible;
    end;
    LayerList.ItemIndex := Current.Layers.Count-1-Current.Layers.Active;
    if (First>=0) and (First<LayerList.Count) then LayerList.TopIndex := First;
  finally LayerList.Items.EndUpdate; end;
  LayerButtons[1].Enabled := Current.Layers.Count>1;
  LayerButtons[2].Enabled := Current.Layers.Active<Current.Layers.Count-1;
  LayerButtons[3].Enabled := Current.Layers.Active>0;
end;

procedure TPaintForm.LayerCheck(Sender: TObject);
var Index: Integer; Stack: TLayerStack;
begin
  for var Row := 0 to LayerList.Count-1 do
  begin
    Index := Current.Layers.Count-1-Row;
    if LayerList.Checked[Row]=Current.Layers[Index].Visible then Continue;
    CancelDrag;
    Stack := Current.Layers.CopyStack;
    try
      Stack[Index].Visible := LayerList.Checked[Row];
      if Index=Stack.Active then ClearSelection;
      CommitStack(Stack);
    finally Stack.Free; end;
    Exit;
  end;
end;

procedure TPaintForm.DrawLayer(Sender: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
var P: TPaintLayer; C: TCanvas; Frame,TextBox: TRect;
    Pad,W,H,X,Y: Integer; IsActive: Boolean;
begin
  if (Current=nil) or (Index<0) or (Index>=Current.Layers.Count) then Exit;
  P := Current.Layers[Current.Layers.Count-1-Index];
  C := LayerList.Canvas;
  IsActive := odSelected in State;
  if IsActive then C.Brush.Color := HoverBlue else C.Brush.Color := PanelBlue;
  C.FillRect(Rect);
  Pad := MulDiv(7,LayerList.CurrentPPI,96);
  Frame := Rect;
  InflateRect(Frame,0,-Pad);
  Inc(Frame.Left,Pad);
  Frame.Right := Frame.Left+MulDiv(58,LayerList.CurrentPPI,96);
  C.Brush.Color := Navy;
  if IsActive then C.Pen.Color := SkyBlue else C.Pen.Color := SubtleBlue;
  C.RoundRect(Frame.Left,Frame.Top,Frame.Right,Frame.Bottom,6,6);
  W := Frame.Width-6; H := Frame.Height-6;
  if Int64(P.Image.Width)*H>Int64(P.Image.Height)*W then
    H := Max(1,MulDiv(P.Image.Height,W,P.Image.Width))
  else
    W := Max(1,MulDiv(P.Image.Width,H,P.Image.Height));
  X := Frame.Left+(Frame.Width-W) div 2;
  Y := Frame.Top+(Frame.Height-H) div 2;
  C.Draw(X,Y,P.Thumbnail(W,H));
  TextBox := Rect;
  TextBox.Left := Frame.Right+Pad+2;
  Dec(TextBox.Right,Pad);
  C.Font.Assign(LayerList.Font);
  if IsActive then C.Font.Style := [fsBold];
  if not P.Visible then C.Font.Color := $B8A799;
  C.Brush.Style := bsClear;
  DrawText(C.Handle,PChar(P.Name),Length(P.Name),TextBox,
    DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  C.Brush.Style := bsSolid;
  C.Pen.Color := Navy;
  C.MoveTo(Rect.Left,Rect.Bottom-1);
  C.LineTo(Rect.Right,Rect.Bottom-1);
end;

procedure TPaintForm.LayerClick(Sender: TObject);
var Index: Integer;
begin
  if LayerList.ItemIndex<0 then Exit;
  Index := Current.Layers.Count-1-LayerList.ItemIndex;
  if Index=Current.Layers.Active then Exit;
  CancelDrag;
  ClearSelection;
  Current.Layers.Active := Index;
  RefreshLayers;
  UpdateView;
end;

procedure TPaintForm.LayerCommand(Sender: TObject);
var Stack: TLayerStack; P: TPaintLayer; B: TBitmap; S: string; Index: Integer;
begin
  CancelDrag;
  Index := Current.Layers.Active;
  S := Current.Layers.Layer.Name;
  if Sender=LayerList then
  begin
    if not InputQuery('레이어 이름 변경','이름',S) then Exit;
    S := Trim(S);
    if (S='') or (S=Current.Layers.Layer.Name) then Exit;
    if Length(UTF8String(S))>65536 then raise Exception.Create('레이어 이름이 너무 깁니다.');
  end;
  Stack := Current.Layers.CopyStack;
  try
    if Sender=LayerList then Stack.Layer.Name := S
    else case TComponent(Sender).Tag of
      0: begin
        P := TPaintLayer.Create; Stack.Insert(Index+1,P);
        Stack.Active := Index+1;
        P.Name := Format('레이어 %d',[Stack.Count]);
        P.Transparent := True;
        B := P.Surface(Current.Doc.Width,Current.Doc.Height,Paper);
        P.Replace(B);
      end;
      1: begin
        if Stack.Count<2 then Exit;
        Stack.Delete(Index); Stack.Active := Min(Index,Stack.Count-1);
      end;
      2: begin
        if Index>=Stack.Count-1 then Exit;
        Stack.Exchange(Index,Index+1); Stack.Active := Index+1;
      end;
      3: begin
        if Index=0 then Exit;
        Stack.Exchange(Index,Index-1); Stack.Active := Index-1;
      end;
    end;
    ClearSelection;
    CommitStack(Stack);
  finally Stack.Free; end;
end;

procedure TPaintForm.CommitStack(var Stack: TLayerStack);
var Bytes: Int64; Old: TLayerStack;
begin
  Current.UndoList.Add(Current.Layers);
  Current.Layers := Stack; Stack := nil;
  Current.RedoList.Clear;
  Bytes := 0;
  for Old in Current.UndoList do Inc(Bytes,Int64(Old.Layer.Image.Width)*Old.Layer.Image.Height*4*Old.Count);
  while (Current.UndoList.Count>1) and ((Bytes>192*1024*1024) or (Current.UndoList.Count>32)) do
  begin
    Old := Current.UndoList[0];
    Dec(Bytes,Int64(Old.Layer.Image.Width)*Old.Layer.Image.Height*4*Old.Count);
    Current.UndoList.Delete(0);
  end;
  Current.Dirty := True;
  RefreshLayers;
  UpdateView;
end;

procedure TPaintForm.ResizeOtherLayers(Stack: TLayerStack; W,H: Integer);
var B: TBitmap; P: TPaintLayer;
begin
  for P in Stack do
    if (P<>Stack.Layer) and ((P.Image.Width<>W) or (P.Image.Height<>H)) then
    begin
      B := P.Surface(W,H,Paper);
      try B.Canvas.Draw(0,0,P.Image); P.Replace(B); finally B.Free; end;
    end;
end;

procedure TPaintForm.Commit(var B: TBitmap);
var Stack: TLayerStack;
begin
  Stack := Current.Layers.CopyStack;
  try
    ResizeOtherLayers(Stack,B.Width,B.Height);
    Stack.Layer.Replace(B);
    CommitStack(Stack);
  finally Stack.Free; end;
end;

procedure TPaintForm.CropLayers;
var Stack: TLayerStack; Src,B: TBitmap; R: TRect;
begin
  R := Current.Selection;
  Stack := Current.Layers.CopyStack;
  try
    for var P in Stack do
    begin
      Src := P.Surface(R.Width,R.Height,Paper);
      try
        Src.Canvas.CopyRect(Rect(0,0,R.Width,R.Height),P.Image.Canvas,R);
        if Current.Mask=nil then P.Replace(Src)
        else
        begin
          B := P.Surface(R.Width,R.Height,Paper);
          try Overlay(B,Src,Current.Mask,0,0); P.Replace(B); finally B.Free; end;
        end;
      finally Src.Free; end;
    end;
    CommitStack(Stack);
    ClearSelection;
  finally Stack.Free; end;
end;

procedure TPaintForm.History(FromList, ToList: TObjectList<TLayerStack>);
begin
  if FromList.Count=0 then Exit;
  ClearSelection;
  ToList.Add(Current.Layers);
  Current.Layers := FromList.Extract(FromList.Last);
  Current.Dirty := True;
  RefreshLayers;
  UpdateView;
end;

function TPaintForm.Selected(VisibleLayers: Boolean): TBitmap;
var R: TRect; Src,Flat: TBitmap;
begin
  R := Current.Selection;
  if not Current.HasSelection then R := Rect(0,0,Current.Doc.Width,Current.Doc.Height);
  Src := Blank(R.Width,R.Height,Paper);
  Flat := nil;
  try
    if VisibleLayers then Flat := Current.Layers.Flatten;
    if Flat<>nil then Src.Canvas.CopyRect(Rect(0,0,R.Width,R.Height),Flat.Canvas,R)
    else Src.Canvas.CopyRect(Rect(0,0,R.Width,R.Height),Current.Doc.Canvas,R);
    if Current.Mask=nil then begin Result := Src; Src := nil; end
    else begin
      if VisibleLayers then Result := Blank(R.Width,R.Height,Paper)
      else Result := Current.Layers.Layer.Surface(R.Width,R.Height,Paper);
      Overlay(Result,Src,Current.Mask,0,0);
    end;
  finally Flat.Free; Src.Free; end;
end;

function TPaintForm.SelectionBase: TBitmap;
var Erased: TBitmap;
begin
  if Assigned(Current.MoveBase) then Exit(Clone(Current.MoveBase));
  Result := Clone(Current.Doc);
  try
    Erased := Current.Layers.Layer.Surface(Current.Selection.Width,Current.Selection.Height,Paper);
    try Overlay(Result,Erased,Current.Mask,Current.Selection.Left,Current.Selection.Top);
    finally Erased.Free; end;
  except Result.Free; raise; end;
end;

function TPaintForm.ImagePoint(X,Y: Integer): TPoint;
begin
  Result := Point(EnsureRange(X*100 div Current.Zoom,0,Current.Doc.Width-1),
    EnsureRange(Y*100 div Current.Zoom,0,Current.Doc.Height-1));
end;

function BoundsOf(A,B: TPoint): TRect;
begin
  Result := Rect(Min(A.X,B.X),Min(A.Y,B.Y),Max(A.X,B.X)+1,Max(A.Y,B.Y)+1);
end;

function DrawScaledBitmap(DC: HDC; Source: TBitmap; W,H: Integer): Boolean;
var First: PByte; Stride: Integer; Bitmap: TGPBitmap;
    Graphics: TGPGraphics; Attributes: TGPImageAttributes;
begin
  // Paint bitmaps use 32-bit DIBs. Ignore the reserved alpha byte when displaying RGB.
  First := Source.ScanLine[0];
  Stride := Source.Width*4;
  if Source.Height>1 then Stride := NativeInt(Source.ScanLine[1])-NativeInt(First);
  Bitmap := TGPBitmap.Create(Source.Width,Source.Height,Stride,PixelFormat32bppRGB,First);
  try
    if Bitmap.GetLastStatus<>Ok then Exit(False);
    Graphics := TGPGraphics.Create(DC);
    try
      if (W>Source.Width) or (H>Source.Height) then
        Graphics.SetInterpolationMode(InterpolationModeHighQualityBicubic)
      else
        Graphics.SetInterpolationMode(InterpolationModeHighQualityBilinear);
      Graphics.SetPixelOffsetMode(PixelOffsetModeHalf);
      Attributes := TGPImageAttributes.Create;
      try
        Attributes.SetWrapMode(WrapModeTileFlipXY);
        Result := Graphics.DrawImage(Bitmap,MakeRect(0,0,W,H),0,0,
          Source.Width,Source.Height,UnitPixel,Attributes)=Ok;
      finally Attributes.Free; end;
    finally Graphics.Free; end;
  finally Bitmap.Free; end;
end;

procedure TPaintForm.PaintCanvas(Sender: TObject);
var R,ScreenR,Clip: TRect; C: TCanvas; X,Y,L,T: Integer; Row,Prev: PCardinal;
    Source: TBitmap;
  procedure Edge(X1,Y1,X2,Y2: Integer);
  begin
    C.MoveTo(MulDiv(R.Left+X1,Current.Zoom,100),MulDiv(R.Top+Y1,Current.Zoom,100));
    C.LineTo(MulDiv(R.Left+X2,Current.Zoom,100),MulDiv(R.Top+Y2,Current.Zoom,100));
  end;
begin
  C := View.Canvas;
  var Origin := View.ClientToScreen(Point(0,0));
  if (Origin.X<>LastViewOrigin.X) or (Origin.Y<>LastViewOrigin.Y) then
  begin
    LastViewOrigin := Origin;
    RefreshCoordinates;
  end;
  if Current=nil then Exit;
  if Assigned(Work) then Source := Work else Source := Current.Doc;
  if (Current.Layers.Count>1) or Current.Layers.Layer.Transparent or not Current.Layers.Layer.Visible then
  begin
    if CompositeBuffer=nil then
    begin
      CompositeBuffer := TBitmap.Create;
      CompositeBuffer.PixelFormat := pf32bit;
    end;
    CompositeBuffer.SetSize(Current.Doc.Width,Current.Doc.Height);
    Clip := C.ClipRect;
    // Include the scaling filter's neighbouring samples at dirty-region edges.
    R := Rect(MulDiv(Clip.Left,Source.Width,View.Width)-8,
      MulDiv(Clip.Top,Source.Height,View.Height)-8,
      MulDiv(Clip.Right,Source.Width,View.Width)+8,
      MulDiv(Clip.Bottom,Source.Height,View.Height)+8);
    Current.Layers.Composite(CompositeBuffer,Work,R);
    Source := CompositeBuffer;
  end;
  if Current.Zoom=100 then
  begin
    Clip := C.ClipRect;
    BitBlt(C.Handle,Clip.Left,Clip.Top,Clip.Width,Clip.Height,
      Source.Canvas.Handle,Clip.Left,Clip.Top,SRCCOPY);
  end else if not DrawScaledBitmap(C.Handle,Source,View.Width,View.Height) then
  begin
    SetStretchBltMode(C.Handle,HALFTONE);
    SetBrushOrgEx(C.Handle,0,0,nil);
    StretchBlt(C.Handle,0,0,View.Width,View.Height,Source.Canvas.Handle,
      0,0,Source.Width,Source.Height,SRCCOPY);
  end;
  if not Current.HasSelection and not (Dragging and (Current.Tool = ptSelect)) then Exit;
  if Dragging then R := Target else R := Current.Selection;
  ScreenR := Rect(MulDiv(R.Left,Current.Zoom,100),MulDiv(R.Top,Current.Zoom,100),
    MulDiv(R.Right,Current.Zoom,100),MulDiv(R.Bottom,Current.Zoom,100));
  C.Brush.Style := bsClear;
  C.Pen.Width := 1;
  C.Pen.Style := psSolid;
  C.Pen.Color := clWhite;
  C.Rectangle(ScreenR);
  C.Pen.Color := $713812;
  C.Pen.Style := psDash;
  SetBkMode(C.Handle,TRANSPARENT);
  C.Rectangle(ScreenR);
  if Assigned(Current.Mask) then
  begin
    Clip := C.ClipRect;
    L := Max(0,Clip.Left*100 div Current.Zoom-R.Left-1);
    T := Max(0,Clip.Top*100 div Current.Zoom-R.Top-1);
    C.Pen.Style := psSolid;
    C.Pen.Color := $C67A24;
    for Y := T to Min(Current.Mask.Height-1,Clip.Bottom*100 div Current.Zoom-R.Top+1) do
    begin
      Row := Current.Mask.ScanLine[Y]; Prev := nil;
      if Y>0 then Prev := Current.Mask.ScanLine[Y-1];
      for X := L to Min(Current.Mask.Width-1,Clip.Right*100 div Current.Zoom-R.Left+1) do
      begin
        if (X>0) and ((Row[X]=0)<>(Row[X-1]=0)) then Edge(X,Y,X,Y+1);
        if (Prev<>nil) and ((Row[X]=0)<>(Prev[X]=0)) then Edge(X,Y,X+1,Y);
      end;
    end;
  end;
  C.Brush.Style := bsSolid;
  C.Pen.Style := psSolid;
end;

procedure TPaintForm.DrawInkStroke(X,Y: Integer);
var Input,Start,AfterCorner,Tail: TPointF; DX,DY,Length,Trim,T: Double;
begin
  Input.X := EnsureRange((X+0.5)*100/Current.Zoom-0.5,0.0,Double(Work.Width-1));
  Input.Y := EnsureRange((Y+0.5)*100/Current.Zoom-0.5,0.0,Double(Work.Height-1));
  if StrokeCoverage=nil then
  begin
    SetLength(StrokeCoverage,Work.Width*Work.Height);
    Inc(GrainSeed);
    LastInkPoint := Input;
    LastInkInput := Input;
    DrawInkSegment(Input);
    Exit;
  end;
  DX := Input.X-LastInkInput.X; DY := Input.Y-LastInkInput.Y;
  Length := Hypot(DX,DY);
  if Length=0 then Exit;
  // Round the join locally, keeping long gestures and tight bends close to the input.
  Trim := Min(0.5,1.5/Length);
  AfterCorner := PointF(LastInkInput.X+DX*Trim,LastInkInput.Y+DY*Trim);
  Tail := PointF(Input.X-DX*Trim,Input.Y-DY*Trim);
  Start := LastInkPoint;
  for var I := 1 to 3 do
  begin
    T := I/3;
    DrawInkSegment(PointF(Sqr(1-T)*Start.X+2*(1-T)*T*LastInkInput.X+Sqr(T)*AfterCorner.X,
      Sqr(1-T)*Start.Y+2*(1-T)*T*LastInkInput.Y+Sqr(T)*AfterCorner.Y));
  end;
  if (Tail.X<>LastInkPoint.X) or (Tail.Y<>LastInkPoint.Y) then DrawInkSegment(Tail);
  LastInkInput := Input;
end;

procedure TPaintForm.DrawInkSegment(const EndPoint: TPointF);
var A,B: TPointF;
    Kind: TInkStyle;
    W,Steps: Integer;
    DX,DY,Length,TaperDistance,Reach: Double;
    InkPixel: Cardinal;
    Dirty: TRect;
  procedure Raster(const A,B: TPointF; Diameter: Double);
  var Seg: TBrushSegment; Bounds: TRect; Base,Dest: PCardinal; Seen: PByte;
      BasePixel: Cardinal; Coverage,I,J: Integer;
  begin
    Seg.Init(A,B,Diameter,Kind,GrainSeed);

    Bounds := Rect(Max(0,Floor(Min(A.X,B.X)-Reach)),Max(0,Floor(Min(A.Y,B.Y)-Reach)),
      Min(Work.Width,Ceil(Max(A.X,B.X)+Reach)+1),Min(Work.Height,Ceil(Max(A.Y,B.Y)+Reach)+1));
    for J := Bounds.Top to Bounds.Bottom-1 do
    begin
      Base := Current.Doc.ScanLine[J]; Dest := Work.ScanLine[J];
      Seen := @StrokeCoverage[J*Work.Width];
      for I := Bounds.Left to Bounds.Right-1 do
      begin
        Coverage := Seg.Coverage(I,J);
        // Composite once against the pre-stroke pixel so joins do not darken.
        if Coverage<=Seen[I] then Continue;
        Seen[I] := Coverage;
        BasePixel := Base[I];
        if not Current.Layers.Layer.Transparent then BasePixel := BasePixel and $FFFFFF;
        Dest[I] := CompositePixel(InkPixel or (Cardinal(255-Coverage) shl 24),BasePixel);
      end;
    end;
    Dirty.Union(Bounds);
  end;
begin
  W := WidthSlider.Position;
  Kind := inkRound;
  if Current.Tool=ptBrush then
  begin
    Inc(W,3);
    Kind := BrushStyle;
  end;
  var RGB := ColorToRGB(StrokeColor);
  InkPixel := (GetRValue(RGB) shl 16) or (GetGValue(RGB) shl 8) or GetBValue(RGB);
  Reach := (W+1)*0.5;
  DX := EndPoint.X-LastInkPoint.X;
  DY := EndPoint.Y-LastInkPoint.Y;
  Length := Hypot(DX,DY);
  Dirty := TRect.Empty;
  if Handwriting.Checked then
  begin
    if (Length=0) and (StrokeLength>0) then Exit;
    Steps := Max(1,Ceil(Length/2));
    TaperDistance := TaperLength(W);
    A := LastInkPoint;
    for var I := 1 to Steps do
    begin
      B := PointF(LastInkPoint.X+DX*I/Steps,LastInkPoint.Y+DY*I/Steps);
      var Section: TTaperSection;
      Section.A := A;
      Section.B := B;
      Section.MidDistance := StrokeLength+Length*(I-0.5)/Steps;
      TaperTail.Add(Section);
      A := B;
    end;
    StrokeLength := StrokeLength+Length;
    // Only the recent tail grows wider as the pointer moves forward.
    var Finished := 0;
    for var Section in TaperTail do
    begin
      var FromEnd := StrokeLength-Section.MidDistance;
      Raster(Section.A,Section.B,HandwritingWidth(W,Section.MidDistance,FromEnd));
      if FromEnd>=Min(TaperDistance,Section.MidDistance) then Inc(Finished);
    end;
    if Finished>0 then TaperTail.DeleteRange(0,Finished);
  end else
  begin
    Steps := Max(1,Ceil(Max(Abs(DX),Abs(DY))/32));
    A := LastInkPoint;
    for var I := 1 to Steps do
    begin
      B := PointF(LastInkPoint.X+DX*I/Steps,LastInkPoint.Y+DY*I/Steps);
      Raster(A,B,W);
      A := B;
    end;
  end;
  if not Dirty.IsEmpty then InvalidateStroke(Dirty,0);
  LastInkPoint := EndPoint;
end;

procedure TPaintForm.DrawEraseStroke(P: TPoint);
var C: TCanvas; W, Radius: Integer;
  procedure EraseTransparent;
  var Steps,I,X,Y,CX,CY,Span: Integer; Row: PCardinal;
  begin
    Radius := W div 2;
    Steps := Max(1,Max(Abs(P.X-LastPt.X),Abs(P.Y-LastPt.Y)));
    for I := 0 to Steps do
    begin
      CX := LastPt.X+MulDiv(P.X-LastPt.X,I,Steps);
      CY := LastPt.Y+MulDiv(P.Y-LastPt.Y,I,Steps);
      for Y := Max(0,CY-Radius) to Min(Work.Height-1,CY+Radius) do
      begin
        Span := Trunc(Sqrt(Sqr(Radius)-Sqr(Y-CY)));
        Row := Work.ScanLine[Y];
        for X := Max(0,CX-Span) to Min(Work.Width-1,CX+Span) do Row[X] := EmptyPixel;
      end;
    end;
  end;
begin
  C := Work.Canvas;
  W := WidthSlider.Position;
  Inc(W,8);
  if Current.Layers.Layer.Transparent then EraseTransparent
  else
  begin
    C.Pen.Color := StrokeColor;
    C.Pen.Width := W;
    C.MoveTo(LastPt.X,LastPt.Y);
    C.LineTo(P.X,P.Y);
    if W = 1 then C.Pixels[P.X,P.Y] := StrokeColor
    else
    begin
      Radius := W div 2;
      C.Pen.Width := 1;
      C.Brush.Color := StrokeColor;
      C.Ellipse(P.X-Radius,P.Y-Radius,P.X-Radius+W,P.Y-Radius+W);
    end;
  end;
  InvalidateStroke(BoundsOf(LastPt,P),W);
end;

procedure TPaintForm.InvalidateStroke(R: TRect; Width: Integer);
begin
  // Bicubic enlargement also changes display pixels just outside the stroke.
  InflateRect(R,(Width+1) div 2+2,(Width+1) div 2+2);
  R := Rect(MulDiv(R.Left,Current.Zoom,100)-1,MulDiv(R.Top,Current.Zoom,100)-1,
    MulDiv(R.Right,Current.Zoom,100)+1,MulDiv(R.Bottom,Current.Zoom,100)+1);
  OffsetRect(R,View.Left,View.Top);
  Winapi.Windows.InvalidateRect(Scroll.Handle,@R,False);
end;

function TPaintForm.ShapePoint(X,Y: Integer): TPointF;
begin
  Result.X := EnsureRange((X+0.5)*100/Current.Zoom,0.5,Current.Doc.Width-0.5);
  Result.Y := EnsureRange((Y+0.5)*100/Current.Zoom,0.5,Current.Doc.Height-0.5);
end;

procedure TPaintForm.DrawShape(const P: TPointF);
const BandHeight = 128;
var Path: TGPGraphicsPath; Pen: TGPPen; Fill: TGPSolidBrush;
    Pixels: TArray<Cardinal>; Area: TRect;
    Ink,Pixel,Base: Cardinal; Dest: PCardinal;
    L,T,W,H,D: Single; Width,Y,Rows: Integer;
    Dot,Closed: Boolean;

  function OpaqueColor(Color: TColor): Cardinal;
  var RGB: Cardinal;
  begin
    RGB := ColorToRGB(Color);
    Result := $FF000000 or (GetRValue(RGB) shl 16) or (GetGValue(RGB) shl 8) or GetBValue(RGB);
  end;

  procedure PaintBand;
  var Bitmap: TGPBitmap; G: TGPGraphics;
  begin
    FillChar(Pixels[0],Area.Width*Rows*SizeOf(Cardinal),0);
    Bitmap := TGPBitmap.Create(Area.Width,Rows,Area.Width*4,PixelFormat32bppARGB,PByte(@Pixels[0]));
    try
      G := TGPGraphics.Create(Bitmap);
      try
        G.SetSmoothingMode(SmoothingModeAntiAlias);
        G.SetPixelOffsetMode(PixelOffsetModeHalf);
        G.TranslateTransform(-Area.Left,-Y);
        if Dot then G.FillEllipse(Fill,L-Width/2,T-Width/2,Single(Width),Single(Width))
        else
        begin
          if Closed and Filled.Checked then G.FillPath(Fill,Path);
          G.DrawPath(Pen,Path);
        end;
        if G.GetLastStatus<>Ok then raise EInvalidGraphic.Create('도형을 그릴 수 없습니다.');
      finally G.Free; end;
    finally Bitmap.Free; end;
  end;

begin
  Work.Assign(Current.Doc);
  Width := WidthSlider.Position;
  L := Min(ShapeStart.X,P.X); T := Min(ShapeStart.Y,P.Y);
  W := Abs(ShapeStart.X-P.X); H := Abs(ShapeStart.Y-P.Y);
  Dot := (W=0) and (H=0);
  Closed := (Current.Tool<>ptLine) and (W>0) and (H>0);
  Area := Rect(Max(0,Floor(L-Width/2)-1),Max(0,Floor(T-Width/2)-1),
    Min(Work.Width,Ceil(L+W+Width/2)+1),Min(Work.Height,Ceil(T+H+Width/2)+1));
  SetLength(Pixels,Area.Width*Min(BandHeight,Area.Height));
  Ink := OpaqueColor(StrokeColor);
  Path := TGPGraphicsPath.Create;
  Pen := nil;
  Fill := nil;
  try
    Pen := TGPPen.Create(Ink,Width);
    Pen.SetStartCap(LineCapRound); Pen.SetEndCap(LineCapRound);
    Pen.SetLineJoin(LineJoinRound);
    if Dot then Fill := TGPSolidBrush.Create(Ink)
    else Fill := TGPSolidBrush.Create(OpaqueColor(Paper));
    if not Closed then Path.AddLine(ShapeStart.X,ShapeStart.Y,P.X,P.Y)
    else case Current.Tool of
      ptRect: Path.AddRectangle(MakeRect(L,T,W,H));
      ptOval: Path.AddEllipse(L,T,W,H);
      ptRound:
        begin
          D := Min(16.0,Min(W,H));
          Path.AddArc(L,T,D,D,180,90);
          Path.AddArc(L+W-D,T,D,D,270,90);
          Path.AddArc(L+W-D,T+H-D,D,D,0,90);
          Path.AddArc(L,T+H-D,D,D,90,90);
          Path.CloseFigure;
        end;
    end;
    // Bound scratch memory even when a shape spans the entire document.
    Y := Area.Top;
    while Y<Area.Bottom do
    begin
      Rows := Min(BandHeight,Area.Bottom-Y);
      PaintBand;
      for var J := 0 to Rows-1 do
      begin
        Dest := Work.ScanLine[Y+J];
        for var I := 0 to Area.Width-1 do
        begin
          Pixel := Pixels[J*Area.Width+I];
          if Pixel shr 24=0 then Continue;
          Base := Dest[Area.Left+I];
          if not Current.Layers.Layer.Transparent then Base := Base and $FFFFFF;
          Dest[Area.Left+I] := CompositePixel(Pixel xor $FF000000,Base);
        end;
      end;
      Inc(Y,Rows);
    end;
  finally Fill.Free; Pen.Free; Path.Free; end;
end;

procedure TPaintForm.Down(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
var P: TPoint; S: string; Original: TColor;
begin
  if Button <> mbLeft then Exit;
  if not Current.Layers.Layer.Visible and not (Current.Tool in [ptSelect,ptPicker]) then Exit;
  CancelDrag;
  ActiveControl := nil;
  P := ImagePoint(X,Y);
  StartPt := P;
  LastPt := P;
  StrokeColor := Ink;
  if Current.Tool = ptErase then StrokeColor := Paper;
  try
    if Current.Tool = ptSelect then
    begin
      Moving := Current.Layers.Layer.Visible and Current.HasSelection and
        ContainsPixel(Current.Mask,Current.Selection,P.X,P.Y);
      if Moving then
      begin
        Piece := Selected;
        if Current.MoveBase = nil then Current.MoveBase := SelectionBase;
        Work := Clone(Current.Doc);
        Target := Current.Selection;
      end else
      begin
        ClearSelection;
        Target := BoundsOf(P,P);
      end;
    end else if Current.Tool = ptPicker then
    begin
      var Merged := Current.Layers.Flatten;
      try Ink := Merged.Canvas.Pixels[P.X,P.Y]; finally Merged.Free; end;
      UpdateView;
      Exit;
    end else
    begin
      Work := Clone(Current.Doc);
      case Current.Tool of
        ptPencil,ptBrush: DrawInkStroke(X,Y);
        ptErase: DrawEraseStroke(P);
        ptFill:
          begin
            Original := Work.Canvas.Pixels[P.X,P.Y];
            if ColorToRGB(Original) <> ColorToRGB(StrokeColor) then
            begin
              Work.Canvas.Brush.Color := StrokeColor;
              if not ExtFloodFill(Work.Canvas.Handle,P.X,P.Y,ColorToRGB(Original),FLOODFILLSURFACE) then
                raise Exception.Create('이 영역을 채울 수 없습니다.');
              Commit(Work);
            end;
            CancelDrag;
            Exit;
          end;
        ptText:
          begin
            S := '';
            if InputQuery('텍스트','입력할 문구',S) and (S <> '') then
            begin
              Work.Canvas.Font.Assign(TextFont);
              Work.Canvas.Font.Color := StrokeColor;
              Work.Canvas.Brush.Style := bsClear;
              Work.Canvas.TextOut(P.X,P.Y,S);
              Commit(Work);
            end;
            CancelDrag;
            Exit;
          end;
      else begin ShapeStart := ShapePoint(X,Y); DrawShape(ShapeStart); end;
      end;
    end;
    Dragging := True;
    ShowCoordinates(X,Y);
    ShowSelectionSize;
    if not (Current.Tool in [ptPencil,ptBrush,ptErase]) then View.Invalidate;
  except
    CancelDrag;
    raise;
  end;
end;

procedure TPaintForm.Move(Sender: TObject; Shift: TShiftState; X,Y: Integer);
var P: TPoint; L,TopY: Integer;
begin
  ShowCoordinates(X,Y);
  if not Dragging then Exit;
  if not ((ssLeft in Shift) or (ssRight in Shift)) then
  begin
    CancelDrag;
    Exit;
  end;
  P := ImagePoint(X,Y);
  if Moving then
  begin
    L := EnsureRange(Current.Selection.Left+P.X-StartPt.X,0,Current.Doc.Width-Piece.Width);
    TopY := EnsureRange(Current.Selection.Top+P.Y-StartPt.Y,0,Current.Doc.Height-Piece.Height);
    Target := Rect(L,TopY,L+Piece.Width,TopY+Piece.Height);
    Work.Assign(Current.MoveBase);
    Overlay(Work,Piece,Current.Mask,L,TopY,Current.Layers.Layer.Transparent);
  end else if Current.Tool = ptSelect then Target := BoundsOf(StartPt,P)
  else if Current.Tool in [ptPencil,ptBrush] then DrawInkStroke(X,Y)
  else if Current.Tool=ptErase then DrawEraseStroke(P)
  else DrawShape(ShapePoint(X,Y));
  LastPt := P;
  if Current.Tool=ptSelect then ShowSelectionSize;
  if not (Current.Tool in [ptPencil,ptBrush,ptErase]) then View.Invalidate;
end;

procedure TPaintForm.Up(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
begin
  if (Button<>mbLeft) or not Dragging then Exit;
  try
    Move(Sender,Shift+[ssLeft],X,Y);
    if Current.Tool in [ptPencil,ptBrush] then DrawInkSegment(LastInkInput);
    if Current.Tool = ptSelect then
    begin
      if Moving and not EqualRect(Current.Selection,Target) then Commit(Work);
      Current.Selection := Target;
      Current.HasSelection := Moving or (Current.Selection.Width > 1) or (Current.Selection.Height > 1);
    end else Commit(Work);
  finally
    CancelDrag;
    UpdateView;
  end;
end;

procedure TPaintForm.KeyPressed(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    if not Dragging then ClearSelection;
    CancelDrag;
    UpdateView;
    Key := 0;
  end;
end;

function TPaintForm.MayReplace: Boolean;
begin
  if not Current.Dirty then Exit(True);
  case MessageDlg('「'+Current.DisplayName+'」의 변경 내용을 저장할까요?',mtConfirmation,[mbYes,mbNo,mbCancel],0) of
    mrYes: Result := Save(False);
    mrNo: Result := True;
  else Result := False;
  end;
end;

procedure TPaintForm.Closing(Sender: TObject; var CanClose: Boolean);
begin
  CancelDrag;
  CanClose := False;
  for var Page in Documents do
    if Page.Dirty then
    begin
      ActivateDocument(Page);
      if not MayReplace then Exit;
    end;
  CanClose := True;
end;

function TPaintForm.Save(Choose,ExportOnly: Boolean): Boolean;
var D: TSaveDialog; Dest,Ext,Temp: string; G: TGraphic; Id: TGUID;
    ProjectOnly: Boolean; Flat: TBitmap;
begin
  Result := False;
  Dest := Current.FileName;
  ProjectOnly := Current.Layers.NeedsProject and not ExportOnly;
  if ProjectOnly and not SameText(ExtractFileExt(Dest),'.aeon') then
  begin
    Choose := True;
    if Dest<>'' then Dest := ChangeFileExt(Dest,'.aeon');
  end;
  if ExportOnly and (Dest<>'') then Dest := ChangeFileExt(Dest,'.png');
  if Choose or (Dest = '') then
  begin
    D := TSaveDialog.Create(Self);
    try
      if ProjectOnly then D.Filter := ProjectFormat
      else if ExportOnly then D.Filter := Formats
      else D.Filter := Formats+'|'+ProjectFormat;
      D.Options := D.Options+[ofOverwritePrompt,ofPathMustExist];
      D.FileName := Dest;
      D.DefaultExt := 'png';
      if ProjectOnly or SameText(ExtractFileExt(Dest),'.aeon') then
      begin
        D.DefaultExt := 'aeon';
        if not ProjectOnly then D.FilterIndex := 4;
      end;
      if SameText(ExtractFileExt(Dest),'.bmp') then D.FilterIndex := 3
      else if MatchText(ExtractFileExt(Dest),['.jpg','.jpeg']) then D.FilterIndex := 2;
      if not D.Execute then Exit;
      Dest := ExpandFileName(D.FileName);
    finally
      D.Free;
    end;
  end;
  for var Page in Documents do
    if (Page<>Current) and SameFileName(Page.FileName,Dest) then
      raise Exception.Create('다른 탭에 열려 있는 파일입니다. 다른 이름으로 저장하세요.');
  Ext := LowerCase(ExtractFileExt(Dest));
  if ProjectOnly and (Ext<>'.aeon') then
    raise Exception.Create('레이어를 저장하려면 .aeon 확장자를 사용하세요.');
  if (Ext='.aeon') and not ExportOnly then G := nil
  else if Ext = '.png' then G := TPngImage.Create
  else if (Ext = '.jpg') or (Ext = '.jpeg') then G := TJpegImage.Create
  else if Ext = '.bmp' then G := TBitmap.Create
  else raise Exception.Create('PNG, JPG 또는 BMP 확장자를 사용하세요.');
  try
    CreateGUID(Id);
    Temp := TPath.Combine(ExtractFilePath(Dest),GUIDToString(Id)+'.tmp');
    try
      if G=nil then Current.Layers.WriteProject(Temp)
      else
      begin
        Flat := Current.Layers.Flatten;
        try G.Assign(Flat); G.SaveToFile(Temp); finally Flat.Free; end;
      end;
      if not MoveFileEx(PChar(Temp),PChar(Dest),MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
        RaiseLastOSError;
    finally
      if FileExists(Temp) then System.SysUtils.DeleteFile(Temp);
    end;
  finally
    G.Free;
  end;
  if not ExportOnly then
  begin
    Current.FileName := Dest;
    Current.Dirty := False;
  end;
  UpdateView;
  Result := True;
end;

procedure TPaintForm.EditPixels(C: TCommand);
var Src,OutImage,NewMask,Base,B: TBitmap;
    W,H,I: Integer; R: TRect; S: string; Op: TPixelOp; Local: Boolean;
begin
  Local := Current.HasSelection and (C<>acCanvas);
  R := Rect(0,0,Current.Doc.Width,Current.Doc.Height);
  if Local then R := Current.Selection;
  W := R.Width; H := R.Height;
  if C in [acResize,acCanvas] then
  begin
    S := Format('%d x %d',[W,H]);
    if not InputQuery('크기 조정','너비 x 높이 (픽셀)',S) then Exit;
    S := LowerCase(StringReplace(S,'×','x',[rfReplaceAll]));
    I := Pos('x',S);
    if (I=0) or not TryStrToInt(Trim(Copy(S,1,I-1)),W) or
      not TryStrToInt(Trim(Copy(S,I+1,MaxInt)),H) then raise Exception.Create('예: 1280 x 720');
    CheckSize(W,H);
  end;
  Src := nil; OutImage := nil; NewMask := nil; Base := nil; B := nil;
  try
    if C=acCanvas then
    begin
      B := Current.Layers.Layer.Surface(W,H,Paper); B.Canvas.Draw(0,0,Current.Doc);
      Commit(B); ClearSelection; Exit;
    end;
    if C=acHeal then
    begin
      if not Local then Exit;
      B := HealSelection(Current.Doc,Current.Mask,R);
      Commit(B); ClearSelection; Exit;
    end;
    Src := Selected;
    if C=acRemoveBG then
    begin
      NewMask := ForegroundMask(Src,Current.Mask);
      if Local then Base := SelectionBase else Base := Current.Layers.Layer.Surface(W,H,Paper);
      B := Clone(Base);
      Overlay(B,Src,NewMask,R.Left,R.Top);
    end else
    begin
      case C of
        acCW: Op := opRight; acCCW: Op := opLeft; acHalf: Op := opHalf;
        acMirror: Op := opMirror; acFlip: Op := opFlip;
        acResize: Op := opScale;
      else Op := opInvert;
      end;
      OutImage := Transform(Src,Op,W,H);
      if not Local then
      begin
        if (Current.Layers.Count>1) and (C<>acInvert) then
        begin
          var Stack := Current.Layers.CopyStack;
          try
            for var Layer in Stack do
              if Layer=Stack.Layer then Layer.Replace(OutImage)
              else
              begin
                B := Transform(Layer.Image,Op,W,H);
                Layer.Replace(B);
              end;
            CommitStack(Stack);
          finally Stack.Free; end;
        end else Commit(OutImage);
        ClearSelection; Exit;
      end;
      if Current.Mask<>nil then
        if Op=opInvert then NewMask := Clone(Current.Mask)
        else NewMask := Transform(Current.Mask,Op,W,H);
      R.Right := R.Left+OutImage.Width; R.Bottom := R.Top+OutImage.Height;
      CheckSize(Max(R.Right,Current.Doc.Width),Max(R.Bottom,Current.Doc.Height));
      Base := SelectionBase;
      if (R.Right>Current.Doc.Width) or (R.Bottom>Current.Doc.Height) then
      begin
        B := Current.Layers.Layer.Surface(Max(R.Right,Current.Doc.Width),Max(R.Bottom,Current.Doc.Height),Paper);
        B.Canvas.Draw(0,0,Base); Base.Free; Base := B; B := nil;
      end;
      B := Clone(Base);
      Overlay(B,OutImage,NewMask,R.Left,R.Top,Current.Layers.Layer.Transparent);
    end;
    Commit(B);
    ClearSelection;
    PickTool(ptSelect);
    Current.Selection := R; Current.HasSelection := True;
    Current.Mask := NewMask; NewMask := nil;
    Current.MoveBase := Base; Base := nil;
  finally Src.Free; OutImage.Free; NewMask.Free; Base.Free; B.Free; end;
end;

procedure TPaintForm.Execute(C: TCommand);
var
  B, Src, Base: TBitmap;
  D: TOpenDialog;
  CD: TColorDialog;
  FD: TFontDialog;
  W,H,I: Integer;
  Bounds: TRect;
begin
  CancelDrag;
  if not Current.Layers.Layer.Visible and
    ((C in [acCut,acDelete,acPaste,acHeal,acRemoveBG,acInvert]) or
     (Current.HasSelection and (C in [acCW,acCCW,acHalf,acMirror,acFlip,acResize]))) then
    raise EInvalidOperation.Create('숨겨진 레이어입니다. 레이어 이름 앞의 체크박스를 켠 뒤 편집하세요.');
  B := nil;
  Src := nil;
  Base := nil;
  try
    case C of
      acNew,acNewTab:
        begin
          B := Blank(960,540,clWhite);
          AddDocument(B,'');
        end;
      acOpen:
        begin
          D := TOpenDialog.Create(Self);
          try
            D.Filter := '그림 및 레이어 파일|*.png;*.jpg;*.jpeg;*.bmp;*.aeon';
            D.Options := D.Options+[ofFileMustExist,ofAllowMultiSelect];
            if D.Execute then
              for I := 0 to D.Files.Count-1 do OpenDocument(ExpandFileName(D.Files[I]));
          finally D.Free; end;
        end;
      acCloseTab: begin CloseDocument(Current); Exit; end;
      acNextTab,acPrevTab:
        begin
          I := Documents.IndexOf(Current);
          if C=acNextTab then Inc(I) else Dec(I);
          ActivateDocument(Documents[(I+Documents.Count) mod Documents.Count]);
        end;
      acExit: begin Close; Exit; end;
      acAbout: ShowPaintAbout(Self);
      acSave,acSaveAs: Save(C = acSaveAs);
      acExport: Save(True,True);
      acUndo: History(Current.UndoList,Current.RedoList);
      acRedo: History(Current.RedoList,Current.UndoList);
      acAll:
        begin
          ClearSelection;
          PickTool(ptSelect);
          Current.Selection := Rect(0,0,Current.Doc.Width,Current.Doc.Height);
          Current.HasSelection := True;
        end;
      acCopyVisible:
        begin Src := Selected(True); Clipboard.Assign(Src); end;
      acInverseSelection:
        begin
          if not Current.HasSelection then begin Execute(acAll); Exit; end;
          B := InverseMask(Current.Doc.Width,Current.Doc.Height,Current.Selection,Current.Mask,Bounds);
          ClearSelection;
          Current.Selection := Bounds;
          Current.HasSelection := Assigned(B);
          Current.Mask := B; B := nil;
        end;
      acCopy,acCut,acDelete,acCrop:
        begin
          if not Current.HasSelection then Exit;
          if C in [acCopy,acCut] then
          begin
            Src := Selected;
            if Current.Layers.Layer.Transparent then
            begin
              B := Blank(Src.Width,Src.Height,Paper);
              Overlay(B,Src,nil,0,0,True);
              Clipboard.Assign(B);
              FreeAndNil(B);
            end else Clipboard.Assign(Src);
          end;
          if C = acCopy then Exit;
          if C = acCrop then CropLayers
          else
          begin
            B := SelectionBase;
            Commit(B);
          end;
          ClearSelection;
        end;
      acPaste:
        begin
          Src := ReadClipboardImage(Handle);
          W := Max(Src.Width,Current.Doc.Width);
          H := Max(Src.Height,Current.Doc.Height);
          Base := Current.Layers.Layer.Surface(W,H,Paper);
          Base.Canvas.Draw(0,0,Current.Doc);
          B := Clone(Base);
          B.Canvas.Draw(0,0,Src);
          // The clipboard reader returns a flattened image. Its reserved bytes
          // are not AeonPaint layer opacity.
          if Current.Layers.Layer.Transparent then
            for var Y := 0 to Src.Height-1 do
            begin
              var Row := PCardinal(B.ScanLine[Y]);
              for var X := 0 to Src.Width-1 do Row[X] := Row[X] and $FFFFFF;
            end;
          Commit(B);
          ClearSelection;
          PickTool(ptSelect);
          Current.MoveBase := Base; Base := nil;
          Current.Selection := Rect(0,0,Src.Width,Src.Height);
          Current.HasSelection := True;
          PlaceCanvas(Point(24,24));
        end;
      acResize,acCanvas,acCW,acCCW,acHalf,acMirror,acFlip,acInvert,acRemoveBG,acHeal:
        EditPixels(C);
      acZoomIn,acZoomOut,acActual:
        begin
          I := ZoomBox.ItemIndex;
          case C of
            acZoomIn: I := Min(High(Zooms),I+1);
            acZoomOut: I := Max(0,I-1);
            acActual: I := 3;
          end;
          ZoomBox.ItemIndex := I;
          ZoomChanged(nil);
        end;
      acFont:
        begin
          FD := TFontDialog.Create(Self);
          try
            FD.Font.Assign(TextFont);
            if FD.Execute then TextFont.Assign(FD.Font);
          finally FD.Free; end;
        end;
      acInk,acPaper:
        begin
          CD := TColorDialog.Create(Self);
          try
            CD.Options := CD.Options+[cdFullOpen];
            if C = acInk then CD.Color := Ink else CD.Color := Paper;
            if CD.Execute then
              if C = acInk then Ink := CD.Color else Paper := CD.Color;
          finally CD.Free; end;
        end;
    end;
    UpdateView;
  finally
    B.Free;
    Src.Free;
    Base.Free;
  end;
end;

end.







