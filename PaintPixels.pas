unit PaintPixels;

interface

uses System.Types, Vcl.Graphics;

type
  TPixelOp = (opRight, opLeft, opHalf, opMirror, opFlip, opScale, opInvert);

function Transform(B: TBitmap; Op: TPixelOp; W,H: Integer): TBitmap;
procedure Overlay(Dest, Image, Mask: TBitmap; X,Y: Integer; SkipEmpty: Boolean=False);
function ContainsPixel(Mask: TBitmap; const R: TRect; X,Y: Integer): Boolean;
function InverseMask(W,H: Integer; const R: TRect; Mask: TBitmap; out Bounds: TRect): TBitmap;
function ForegroundMask(Image, Mask: TBitmap): TBitmap;
function HealSelection(Image, Mask: TBitmap; const R: TRect): TBitmap;

implementation

uses System.Math, System.SysUtils, PaintClipboard, PaintLayers;

{$POINTERMATH ON}

function Bitmap32(W,H: Integer): TBitmap;
begin
  CheckSize(W,H);
  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf32bit;
    Result.SetSize(W,H);
  except
    Result.Free;
    raise;
  end;
end;

function Transform(B: TBitmap; Op: TPixelOp; W,H: Integer): TBitmap;
var X,Y: Integer; Src: PCardinal; Dst: TArray<PCardinal>;
begin
  if Op in [opRight,opLeft] then Result := Bitmap32(B.Height,B.Width)
  else if Op = opScale then Result := Bitmap32(W,H)
  else Result := Bitmap32(B.Width,B.Height);
  try
    SetLength(Dst,Result.Height);
    for Y := 0 to High(Dst) do Dst[Y] := Result.ScanLine[Y];
    if Op = opScale then
    begin
      for Y := 0 to H-1 do
      begin
        Src := B.ScanLine[Y*B.Height div H];
        for X := 0 to W-1 do Dst[Y][X] := Src[X*B.Width div W];
      end;
      Exit;
    end;
    for Y := 0 to B.Height-1 do
    begin
      Src := B.ScanLine[Y];
      case Op of
        opRight: for X := 0 to B.Width-1 do Dst[X][B.Height-1-Y] := Src[X];
        opLeft: for X := 0 to B.Width-1 do Dst[B.Width-1-X][Y] := Src[X];
        opHalf: for X := 0 to B.Width-1 do Dst[B.Height-1-Y][B.Width-1-X] := Src[X];
        opMirror: for X := 0 to B.Width-1 do Dst[Y][B.Width-1-X] := Src[X];
        opFlip: Move(Src^,Dst[B.Height-1-Y]^,B.Width*4);
        opInvert: for X := 0 to B.Width-1 do
          if Src[X]=EmptyPixel then Dst[Y][X] := EmptyPixel
          else Dst[Y][X] := Src[X] xor $FFFFFF;
      end;
    end;
  except
    Result.Free;
    raise;
  end;
end;

procedure Overlay(Dest, Image, Mask: TBitmap; X,Y: Integer; SkipEmpty: Boolean);
var I,J: Integer; S,D,M: PCardinal;
begin
  if (Mask=nil) and not SkipEmpty then
  begin
    Dest.Canvas.Draw(X,Y,Image);
    Exit;
  end;
  for J := 0 to Image.Height-1 do
  begin
    D := Dest.ScanLine[Y+J];
    S := Image.ScanLine[J];
    M := nil;
    if Mask<>nil then M := Mask.ScanLine[J];
    for I := 0 to Image.Width-1 do
      if (M=nil) or (M[I]<>0) then
        if SkipEmpty then D[X+I] := CompositePixel(S[I],D[X+I]) else D[X+I] := S[I];
  end;
end;

function ContainsPixel(Mask: TBitmap; const R: TRect; X,Y: Integer): Boolean;
begin
  Result := R.Contains(Point(X,Y)) and
    ((Mask=nil) or (PCardinal(Mask.ScanLine[Y-R.Top])[X-R.Left]<>0));
end;

function InverseMask(W,H: Integer; const R: TRect; Mask: TBitmap; out Bounds: TRect): TBitmap;
var X,Y: Integer; M,D: PCardinal; Full: TBitmap;
begin
  Result := nil;
  Full := Bitmap32(W,H);
  try
    Bounds := Rect(W,H,0,0);
    for Y := 0 to H-1 do
    begin
      D := Full.ScanLine[Y];
      M := nil;
      if Assigned(Mask) and (Y>=R.Top) and (Y<R.Bottom) then M := Mask.ScanLine[Y-R.Top];
      for X := 0 to W-1 do
      begin
        if not R.Contains(Point(X,Y)) or ((M<>nil) and (M[X-R.Left]=0)) then
        begin
          D[X] := $FFFFFF;
          Bounds.Left := Min(Bounds.Left,X); Bounds.Right := Max(Bounds.Right,X+1);
          Bounds.Top := Min(Bounds.Top,Y); Bounds.Bottom := Max(Bounds.Bottom,Y+1);
        end else D[X] := 0;
      end;
    end;
    if Bounds.IsEmpty then Exit;
    Result := Bitmap32(Bounds.Width,Bounds.Height);
    Result.Canvas.CopyRect(Rect(0,0,Bounds.Width,Bounds.Height),Full.Canvas,Bounds);
  finally Full.Free; end;
end;

function Distance(A,B: Cardinal): Integer;
begin
  Result := Abs(Integer(A and 255)-Integer(B and 255))+
    Abs(Integer((A shr 8) and 255)-Integer((B shr 8) and 255))+
    Abs(Integer((A shr 16) and 255)-Integer((B shr 16) and 255));
end;

function ForegroundMask(Image, Mask: TBitmap): TBitmap;
var W,H,X,Y,Head,Tail,N: Integer; Q: TArray<Integer>;
    Pixels,Marks: TArray<PCardinal>; BG: Cardinal;
    Histogram: array[0..4095] of Integer; Samples: array[0..4095] of Cardinal;
    Best: Integer;
  procedure Sample(I,J: Integer);
  var V: Cardinal; K: Integer;
  begin
    if Marks[J][I]=0 then Exit;
    V := Pixels[J][I];
    K := ((V shr 12) and $F00) or ((V shr 8) and $F0) or ((V shr 4) and $F);
    Inc(Histogram[K]); Samples[K] := V;
    if Histogram[K]>Histogram[Best] then Best := K;
  end;
  procedure Visit(I,J: Integer);
  begin
    if (I<0) or (I>=W) or (J<0) or (J>=H) then Exit;
    if (Marks[J][I]=0) or (Distance(Pixels[J][I],BG)>75) then Exit;
    Marks[J][I] := 0;
    Q[Tail] := J*W+I; Inc(Tail);
  end;
begin
  W := Image.Width; H := Image.Height;
  Result := Bitmap32(W,H);
  try
    SetLength(Pixels,H); SetLength(Marks,H); SetLength(Q,W*H);
    for Y := 0 to H-1 do
    begin
      Pixels[Y] := Image.ScanLine[Y]; Marks[Y] := Result.ScanLine[Y];
      if Mask=nil then FillChar(Marks[Y]^,W*4,$FF)
      else Move(Mask.ScanLine[Y]^,Marks[Y]^,W*4);
    end;
    FillChar(Histogram,SizeOf(Histogram),0); Best := 0;
    for X := 0 to W-1 do begin Sample(X,0); Sample(X,H-1); end;
    for Y := 1 to H-2 do begin Sample(0,Y); Sample(W-1,Y); end;
    if Histogram[Best]=0 then Exit;
    BG := Samples[Best]; Head := 0; Tail := 0;
    for X := 0 to W-1 do begin Visit(X,0); Visit(X,H-1); end;
    for Y := 1 to H-2 do begin Visit(0,Y); Visit(W-1,Y); end;
    while Head<Tail do
    begin
      N := Q[Head]; Inc(Head); X := N mod W; Y := N div W;
      Visit(X-1,Y); Visit(X+1,Y); Visit(X,Y-1); Visit(X,Y+1);
    end;
  except Result.Free; raise; end;
end;

// Reconstruct missing texture in 8px tiles from nearby unselected patches.
// Score each candidate against known pixels immediately around the destination.
function HealSelection(Image, Mask: TBitmap; const R: TRect): TBitmap;
const Tile = 8;
var X,Y,I,J,K,DX,DY,TW,TH,BestX,BestY,Score,Best,Count: Integer;
    TX,TY,FallbackX,FallbackY: Integer; Sources,OutRows,MaskRows: TArray<PCardinal>;
    function Inside(A,B: Integer): Boolean;
    begin
      Result := R.Contains(Point(A,B)) and
        ((Mask=nil) or (MaskRows[B-R.Top][A-R.Left]<>0));
    end;
    procedure Candidate(A,B: Integer);
    var U,V,Val,N: Integer;
    begin
      A := EnsureRange(A,0,Image.Width-TW);
      B := EnsureRange(B,0,Image.Height-TH);
      for V := 0 to TH-1 do
        for U := 0 to TW-1 do if Inside(A+U,B+V) then Exit;
      Val := 0; N := 0;
      for U := 0 to TW-1 do
      begin
        if TY>0 then begin Inc(Val,Distance(OutRows[TY-1][TX+U],Sources[B][A+U])); Inc(N); end;
        if (TY+TH<Image.Height) and not Inside(TX+U,TY+TH) then
        begin Inc(Val,Distance(Sources[TY+TH][TX+U],Sources[B+TH-1][A+U])); Inc(N); end;
      end;
      for V := 0 to TH-1 do
      begin
        if TX>0 then begin Inc(Val,Distance(OutRows[TY+V][TX-1],Sources[B+V][A])); Inc(N); end;
        if (TX+TW<Image.Width) and not Inside(TX+TW,TY+V) then
        begin Inc(Val,Distance(Sources[TY+V][TX+TW],Sources[B+V][A+TW-1])); Inc(N); end;
      end;
      Score := Val div Max(1,N);
      if Score<Best then begin Best := Score; BestX := A; BestY := B; end;
    end;
begin
  Result := Bitmap32(Image.Width,Image.Height);
  try
    Result.Canvas.Draw(0,0,Image);
    SetLength(Sources,Image.Height); SetLength(OutRows,Image.Height);
    for Y := 0 to Image.Height-1 do begin Sources[Y] := Image.ScanLine[Y]; OutRows[Y] := Result.ScanLine[Y]; end;
    if Assigned(Mask) then begin SetLength(MaskRows,R.Height); for Y := 0 to R.Height-1 do MaskRows[Y] := Mask.ScanLine[Y]; end;
    FallbackX := -1; FallbackY := -1; TY := R.Top;
    while TY<R.Bottom do
    begin
      TH := Min(Tile,R.Bottom-TY); TX := R.Left;
      while TX<R.Right do
      begin
        TW := Min(Tile,R.Right-TX); Best := MaxInt; Count := 0;
        for J := 0 to TH-1 do for I := 0 to TW-1 do if Inside(TX+I,TY+J) then Inc(Count);
        if Count>0 then
        begin
          for K := -1 to 1 do
          begin
            Candidate(R.Left-TW,TY+K*Tile); Candidate(R.Right,TY+K*Tile);
            Candidate(TX+K*Tile,R.Top-TH); Candidate(TX+K*Tile,R.Bottom);
            if Assigned(Mask) then begin Candidate(TX+K*Tile,TY-Tile); Candidate(TX+K*Tile,TY+Tile); end;
          end;
          if Best=MaxInt then
          begin
            // A narrow source strip or a hole may have no complete donor tile.
            if FallbackX<0 then
            begin
              for DY := 0 to Image.Height-1 do
              begin
                for DX := 0 to Image.Width-1 do if not Inside(DX,DY) then
                begin FallbackX := DX; FallbackY := DY; Break; end;
                if FallbackX>=0 then Break;
              end;
              if FallbackX<0 then raise Exception.Create('선택 영역 밖에 참고할 그림이 필요합니다.');
            end;
            BestX := FallbackX; BestY := FallbackY; Best := -1;
          end;
          for Y := 0 to TH-1 do for X := 0 to TW-1 do if Inside(TX+X,TY+Y) then
            if Best=-1 then OutRows[TY+Y][TX+X] := Sources[BestY][BestX]
            else OutRows[TY+Y][TX+X] := Sources[BestY+Y][BestX+X];
        end;
        Inc(TX,TW);
      end;
      Inc(TY,TH);
    end;
  except Result.Free; raise; end;
end;

end.

