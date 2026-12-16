unit PaintBrushes;

interface

uses System.Types;

type
  TInkStyle = (inkRound, inkCalligraphy, inkNib, inkAir, inkOil, inkCrayon,
    inkMarker, inkGraphite, inkWater);
  TBrushSegment = record
    A, B: TPointF;
    DX, DY, VX, VY, LengthSq, Aspect, Radius: Double;
    Style: TInkStyle;
    Seed: Cardinal;
    procedure Init(const StartPt,EndPt: TPointF; Width: Double; Kind: TInkStyle; GrainSeed: Cardinal);
    function Coverage(X,Y: Integer): Integer;
  end;

const
  BrushNames: array[TInkStyle] of string = ('브러시','붓글씨 브러시','붓글씨 펜',
    '에어브러시','유화 브러시','크레용','마커','일반 연필','수채화 브러시');

function TaperLength(Width: Double): Double;
function HandwritingWidth(Width,FromStart,FromEnd: Double): Double;

implementation

uses System.Math;

function TaperLength(Width: Double): Double;
begin
  Result := Max(6.0,Width*2.5);
end;

function HandwritingWidth(Width,FromStart,FromEnd: Double): Double;
begin
  Result := Width*(0.16+0.84*Min(1.0,Min(FromStart,FromEnd)/TaperLength(Width)));
end;

procedure TBrushSegment.Init(const StartPt,EndPt: TPointF; Width: Double;
  Kind: TInkStyle; GrainSeed: Cardinal);
begin
  A := StartPt; B := EndPt; Style := Kind; Seed := GrainSeed;
  Radius := Width*0.5;
  Aspect := 1;
  case Style of
    inkCalligraphy: Aspect := 3.8;
    inkNib: Aspect := 2.5;
    inkMarker: Aspect := 1.6;
    inkGraphite: Radius := Max(0.6,Radius*0.55);
  end;
  DX := B.X-A.X; DY := B.Y-A.Y;
  // Stretch along the nib's minor axis when measuring distance to the swept tip.
  VX := DX; VY := DY;
  if Aspect<>1 then
  begin
    VX := (DX+DY)*0.70710678;
    VY := (DY-DX)*0.70710678*Aspect;
    if Style=inkNib then begin VX := (DX-DY)*0.70710678; VY := (DX+DY)*0.70710678*Aspect; end;
  end;
  LengthSq := Sqr(VX)+Sqr(VY);
end;

function Grain(X,Y: Integer; Seed: Cardinal): Double;
var H: Cardinal;
begin
  H := Cardinal(X)*$1F123BB5 xor Cardinal(Y)*$5F356495 xor Seed;
  H := (H xor (H shr 16))*$45D9F3B;
  Result := ((H xor (H shr 16)) and $FFFF)/65535;
end;

function TBrushSegment.Coverage(X,Y: Integer): Integer;
var U,V,OX,OY,T,D,Edge,F,N: Double;
begin
  OX := X-A.X; OY := Y-A.Y; U := OX; V := OY;
  if Aspect<>1 then
  begin
    U := (OX+OY)*0.70710678; V := (OY-OX)*0.70710678*Aspect;
    if Style=inkNib then begin U := (OX-OY)*0.70710678; V := (OX+OY)*0.70710678*Aspect; end;
  end;
  T := 0;
  if LengthSq>0 then T := EnsureRange((U*VX+V*VY)/LengthSq,0.0,1.0);
  D := Sqr(U-T*VX)+Sqr(V-T*VY);
  if D>=Sqr(Radius+0.5*Aspect) then Exit(0);
  D := Sqrt(D);
  Edge := EnsureRange(0.5+(Radius-D)/Aspect,0.0,1.0);
  F := 1;
  case Style of
    inkAir: begin
      N := Grain(X,Y,Seed);
      if N>Sqr(Max(0.0,1-D/(Radius+0.5)))*0.82 then Exit(0);
      F := 0.35+0.65*Grain(Y,X,Seed);
    end;
    inkOil: F := 0.42+0.46*Grain(X div 13,Y,Seed)+0.12*Grain(X,Y,Seed);
    inkCrayon: begin
      N := Grain(X,Y,Seed);
      if N<0.19 then Exit(0);
      F := 0.2+0.8*N;
    end;
    inkMarker: F := 0.62;
    inkGraphite: F := 0.18+0.72*Grain(X,Y,Seed);
    inkWater: F := 0.22+0.25*Sqr(Min(1.0,D/Radius))+0.1*Grain(X div 6,Y div 5,Seed);
  end;
  Result := Round(255*Edge*F);
end;

end.
