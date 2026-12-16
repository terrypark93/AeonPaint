unit PaintAppearance;

interface

uses System.Classes, System.Types, Winapi.Windows, Vcl.Graphics, Vcl.Buttons, Vcl.Controls;

const
  Navy = $30251B;
  PanelBlue = $403123;
  WorkspaceBlue = $4C3C2D;
  SubtleBlue = $977D63;
  SkyBlue = $F5C99C;
  PaleBlue = $F5E7DA;
  HoverBlue = $604C38;

type
  TPaintIcon = (piSelect,piPencil,piBrush,piErase,piFill,piPicker,piText,piLine,
    piRect,piOval,piRound,piNew,piOpen,piSave,piUndo,piRedo,piPaste,piInk,piPaper,
    piLayerAdd,piLayerDelete,piLayerUp,piLayerDown);

  TPaintButton = class(TSpeedButton)
  private
    FIcon: TPaintIcon;
    FColorSample: TColor;
  protected
    procedure Paint; override;
  public
    property Icon: TPaintIcon read FIcon write FIcon;
    property ColorSample: TColor read FColorSample write FColorSample;
  end;

implementation

uses System.Math, Winapi.GDIPAPI, Winapi.GDIPOBJ;

procedure TPaintButton.Paint;
var
  G: TGPGraphics;
  P: TGPPen;
  Fill: TGPSolidBrush;
  Scale: Single;
  Fore, Back: TColor;
  Box: TRect;
  function Argb(C: TColor): Cardinal;
  var RGB: Cardinal;
  begin
    RGB := ColorToRGB(C);
    Result := $FF000000 or (GetRValue(RGB) shl 16) or
      (GetGValue(RGB) shl 8) or GetBValue(RGB);
  end;
  procedure Line(X1,Y1,X2,Y2: Integer);
  begin G.DrawLine(P,X1,Y1,X2,Y2); end;
  procedure Path(const XY: array of Integer);
  var I: Integer;
  begin
    for I := 1 to Length(XY) div 2-1 do
      Line(XY[I*2-2],XY[I*2-1],XY[I*2],XY[I*2+1]);
  end;
begin
  Back := Parent.Brush.Color;
  Fore := PaleBlue;
  if Down then begin Back := SkyBlue; Fore := Navy; end
  else if MouseInControl then Back := HoverBlue;
  if not Enabled then Fore := SubtleBlue;
  Canvas.Brush.Color := Parent.Brush.Color;
  Canvas.FillRect(ClientRect);
  Canvas.Pen.Color := Back;
  Canvas.Brush.Color := Back;
  Box := ClientRect;
  InflateRect(Box,-1,-1);
  Canvas.RoundRect(Box.Left,Box.Top,Box.Right,Box.Bottom,8,8);

  G := TGPGraphics.Create(Canvas.Handle);
  P := TGPPen.Create(Argb(Fore),1.65);
  Fill := TGPSolidBrush.Create(Argb(FColorSample));
  try
    Scale := Min(Width,Height)/36;
    G.SetSmoothingMode(SmoothingModeAntiAlias);
    G.TranslateTransform((Width-24*Scale)/2,(Height-24*Scale)/2);
    G.ScaleTransform(Scale,Scale);
    P.SetStartCap(LineCapRound);
    P.SetEndCap(LineCapRound);
    case FIcon of
      piSelect: begin P.SetDashStyle(DashStyleDash); G.DrawRectangle(P,4,4,16,16); end;
      piPencil: begin Path([4,20,5,15,16,4,20,8,9,19,4,20]); Line(14,6,18,10); end;
      piBrush: begin
        Path([10,13,17,4,20,3,20,6,13,15,10,13]);
        G.DrawBezier(P,10,13,4,12,8,19,3,20);
        G.DrawBezier(P,3,20,10,22,16,18,13,15);
        Path([17,17,20,20,23,17]);
      end;
      piErase: begin Path([3,14,13,4,21,12,13,20,9,20,3,14]); Line(7,10,15,18); Line(11,20,21,20); end;
      piFill: begin Path([3,12,11,4,19,12,11,20,3,12]); Line(6,12,16,12); Line(8,3,13,8); G.DrawEllipse(P,18,16,3,4); end;
      piPicker: begin Path([4,20,5,15,14,6,18,10,9,19,4,20]); Line(12,5,19,12); Path([15,6,18,3,21,6,18,9]); end;
      piText: begin Path([4,8,4,5,20,5,20,8]); Line(12,5,12,20); Line(8,20,16,20); end;
      piLine: begin Line(5,19,19,5); G.DrawEllipse(P,3,17,3,3); G.DrawEllipse(P,18,3,3,3); end;
      piRect: G.DrawRectangle(P,3,5,18,14);
      piOval: G.DrawEllipse(P,3,5,18,14);
      piRound: begin
        Line(7,5,17,5); Line(7,19,17,19); Line(3,9,3,15); Line(21,9,21,15);
        G.DrawArc(P,3,5,8,8,180,90); G.DrawArc(P,13,5,8,8,270,90);
        G.DrawArc(P,13,11,8,8,0,90); G.DrawArc(P,3,11,8,8,90,90);
      end;
      piNew: begin Path([5,3,14,3,19,8,19,21,5,21,5,3]); Path([14,3,14,8,19,8]); end;
      piOpen: begin Path([3,18,3,6,9,6,11,8,20,8,20,10]); Path([3,19,6,11,22,11,19,19,3,19]); end;
      piSave: begin Path([4,4,17,4,20,7,20,20,4,20,4,4]); Path([8,4,8,10,16,10,16,4]); G.DrawRectangle(P,8,14,8,6); end;
      piUndo: begin Path([9,5,4,10,9,15]); Line(4,10,14,10); G.DrawBezier(P,14,10,21,10,21,18,17,20); end;
      piRedo: begin Path([15,5,20,10,15,15]); Line(20,10,10,10); G.DrawBezier(P,10,10,3,10,3,18,7,20); end;
      piPaste: begin Path([8,5,4,5,4,21,20,21,20,5,16,5]); G.DrawRectangle(P,8,3,8,4); Line(8,12,16,12); Line(8,16,14,16); end;
      piLayerAdd: begin
        Path([3,8,11,4,19,8,11,12,3,8]);
        Path([3,12,11,16,14,14]); Line(18,13,18,21); Line(14,17,22,17);
      end;
      piLayerDelete: begin
        Path([6,8,7,20,17,20,18,8]); Line(4,6,20,6);
        Path([9,6,9,3,15,3,15,6]); Line(10,10,10,17); Line(14,10,14,17);
      end;
      piLayerUp: begin
        Path([3,13,10,10,16,13,10,16,3,13]); Path([3,17,10,20,16,17]);
        Line(18,13,18,3); Path([14,7,18,3,22,7]);
      end;
      piLayerDown: begin
        Path([3,7,10,4,16,7,10,10,3,7]); Path([3,11,10,14,16,11]);
        Line(18,10,18,20); Path([14,16,18,20,22,16]);
      end;
      piInk,piPaper: begin
        G.FillEllipse(Fill,4,4,16,16); G.DrawEllipse(P,4,4,16,16);
        if FIcon=piPaper then G.DrawArc(P,1,1,22,22,25,130);
      end;
    end;
  finally
    Fill.Free; P.Free; G.Free;
  end;
end;

end.
