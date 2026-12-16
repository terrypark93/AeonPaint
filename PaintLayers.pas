unit PaintLayers;

interface

uses System.Classes, System.Types, System.Generics.Collections, Vcl.Graphics;

const
  EmptyPixel = $FF010203;

type
  TPaintLayer = class
  private
    FThumbnail: TBitmap;
  public
    Name: string;
    Visible, Transparent: Boolean;
    Image: TBitmap;
    constructor Create;
    destructor Destroy; override;
    procedure Replace(var B: TBitmap);
    function Surface(W,H: Integer; Background: TColor): TBitmap;
    function Thumbnail(W,H: Integer): TBitmap;
  end;

  TLayerStack = class(TObjectList<TPaintLayer>)
    Active: Integer;
    function Layer: TPaintLayer;
    function CopyStack: TLayerStack;
    function NeedsProject: Boolean;
    procedure Composite(Dest,Preview: TBitmap; R: TRect);
    function Flatten: TBitmap;
    procedure WriteProject(const Path: string);
    class function ReadProject(const Path: string): TLayerStack; static;
  end;

// GDI writes zero in the reserved byte for solid ink. Values 1..254 store
// inverse opacity for antialiased edges; EmptyPixel denotes a fully clear pixel.
function CompositePixel(Over,Under: Cardinal): Cardinal;

implementation

uses System.SysUtils, System.Math, PaintClipboard;

{$POINTERMATH ON}

function CompositePixel(Over,Under: Cardinal): Cardinal;
var T,SrcWeight,DstWeight,Total: Cardinal;
  function Channel(Shift: Integer): Cardinal;
  begin
    Result := ((((Over shr Shift) and 255)*SrcWeight+
      ((Under shr Shift) and 255)*DstWeight+Total div 2) div Total) shl Shift;
  end;
begin
  if Over=EmptyPixel then Exit(Under);
  T := Over shr 24;
  if (T=0) or (T=255) then Exit(Over and $FFFFFF);
  if Under=EmptyPixel then Exit(Over);
  if (Under shr 24)=255 then Under := Under and $FFFFFF;
  SrcWeight := (255-T)*255;
  DstWeight := (255-(Under shr 24))*T;
  Total := SrcWeight+DstWeight;
  if Total=0 then Exit(EmptyPixel);
  Result := ((255-(Total+127) div 255) shl 24) or Channel(16) or Channel(8) or Channel(0);
end;

constructor TPaintLayer.Create;
begin
  inherited;
  Visible := True;
  Image := TBitmap.Create;
end;

destructor TPaintLayer.Destroy;
begin
  FThumbnail.Free;
  Image.Free;
  inherited;
end;

procedure TPaintLayer.Replace(var B: TBitmap);
begin
  FreeAndNil(FThumbnail);
  Image.Free;
  Image := B;
  B := nil;
end;

function TPaintLayer.Surface(W,H: Integer; Background: TColor): TBitmap;
var Y: Integer; Row: PCardinal;
begin
  CheckSize(W,H);
  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf32bit;
    Result.SetSize(W,H);
    if Transparent then
    begin
      Row := Result.ScanLine[0];
      for var X := 0 to W-1 do Row[X] := EmptyPixel;
      for Y := 1 to H-1 do Move(Row^,Result.ScanLine[Y]^,W*4);
    end else
    begin
      Result.Canvas.Brush.Color := Background;
      Result.Canvas.FillRect(Rect(0,0,W,H));
    end;
  except Result.Free; raise; end;
end;

function TPaintLayer.Thumbnail(W,H: Integer): TBitmap;
var X,Y,I,J,SampleX,SampleY,NX,NY: Integer;
    Source: array[0..5] of PCardinal;
    Dest: PCardinal;
    Pixel,Checker,Red,Green,Blue,N: Cardinal;
    Tile: Integer;
begin
  if (FThumbnail<>nil) and (FThumbnail.Width=W) and (FThumbnail.Height=H) then
    Exit(FThumbnail);
  FreeAndNil(FThumbnail);
  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf32bit;
    Result.SetSize(W,H);
    NX := EnsureRange((Image.Width+W-1) div W,1,Length(Source));
    NY := EnsureRange((Image.Height+H-1) div H,1,Length(Source));
    N := NX*NY;
    Tile := Max(3,Max(W,H) div 10);
    for Y := 0 to H-1 do
    begin
      for J := 0 to NY-1 do
      begin
        SampleY := Int64(2*(Y*NY+J)+1)*Image.Height div (2*H*NY);
        Source[J] := Image.ScanLine[SampleY];
      end;
      Dest := Result.ScanLine[Y];
      for X := 0 to W-1 do
      begin
        if Odd(X div Tile+Y div Tile) then Checker := $BFCDD9 else Checker := $E9EFF4;
        Red := 0; Green := 0; Blue := 0;
        for I := 0 to NX-1 do
        begin
          SampleX := Int64(2*(X*NX+I)+1)*Image.Width div (2*W*NX);
          for J := 0 to NY-1 do
          begin
            Pixel := Source[J][SampleX];
            if Transparent then Pixel := CompositePixel(Pixel,Checker);
            Inc(Red,(Pixel shr 16) and 255);
            Inc(Green,(Pixel shr 8) and 255);
            Inc(Blue,Pixel and 255);
          end;
        end;
        Dest[X] := ((Red div N) shl 16) or ((Green div N) shl 8) or (Blue div N);
      end;
    end;
    FThumbnail := Result;
  except Result.Free; raise; end;
end;

function TLayerStack.Layer: TPaintLayer;
begin
  Result := Items[Active];
end;

function TLayerStack.CopyStack: TLayerStack;
var P,N: TPaintLayer;
begin
  Result := TLayerStack.Create;
  try
    Result.Active := Active;
    for P in Self do
    begin
      N := TPaintLayer.Create;
      Result.Add(N);
      N.Visible := P.Visible; N.Transparent := P.Transparent;
      N.Name := P.Name;
      N.Image.Assign(P.Image);
      if P.FThumbnail<>nil then
      begin
        N.FThumbnail := TBitmap.Create;
        N.FThumbnail.Assign(P.FThumbnail);
      end;
    end;
  except Result.Free; raise; end;
end;

function TLayerStack.NeedsProject: Boolean;
begin
  Result := (Count>1) or Layer.Transparent or not Layer.Visible or (Layer.Name<>'배경');
end;

procedure TLayerStack.Composite(Dest,Preview: TBitmap; R: TRect);
var P: TPaintLayer; B: TBitmap; S,D: PCardinal; X,Y: Integer;
begin
  R.Intersect(Rect(0,0,Dest.Width,Dest.Height));
  if R.IsEmpty then Exit;
  Dest.Canvas.Brush.Color := clWhite;
  Dest.Canvas.FillRect(R);
  for P in Self do
    if P.Visible then
    begin
      if (P=Layer) and Assigned(Preview) then B := Preview else B := P.Image;
      if not P.Transparent then
        Dest.Canvas.CopyRect(R,B.Canvas,R)
      else
        for Y := R.Top to R.Bottom-1 do
        begin
          S := B.ScanLine[Y]; D := Dest.ScanLine[Y];
          for X := R.Left to R.Right-1 do
            D[X] := CompositePixel(S[X],D[X] and $FFFFFF);
        end;
    end;
end;

function TLayerStack.Flatten: TBitmap;
begin
  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf32bit;
    Result.SetSize(Layer.Image.Width,Layer.Image.Height);
    Composite(Result,nil,Rect(0,0,Result.Width,Result.Height));
  except Result.Free; raise; end;
end;

// Versioned, top-down 32-bit rows. Keep hidden pixels and the active layer.
const LegacyMagic = $314E5041; ProjectMagic = $324E5041;

procedure TLayerStack.WriteProject(const Path: string);
var F: TFileStream; P: TPaintLayer; S: UTF8String;
  procedure Put(V: Integer);
  begin F.WriteBuffer(V,SizeOf(V)); end;
begin
  F := TFileStream.Create(Path,fmCreate);
  try
    Put(ProjectMagic); Put(Layer.Image.Width); Put(Layer.Image.Height);
    Put(Count); Put(Active);
    for P in Self do
    begin
      S := UTF8String(P.Name);
      Put(Length(S));
      if Length(S)>0 then F.WriteBuffer(S[1],Length(S));
      Put(Ord(P.Visible) or (Ord(P.Transparent) shl 1));
      for var Y := 0 to P.Image.Height-1 do
        F.WriteBuffer(P.Image.ScanLine[Y]^,P.Image.Width*4);
    end;
  finally F.Free; end;
end;

class function TLayerStack.ReadProject(const Path: string): TLayerStack;
var F: TFileStream; W,H,N,K,Flags,Version: Integer; S: UTF8String; P: TPaintLayer;
    Row: PCardinal;
  function Get: Integer;
  begin F.ReadBuffer(Result,SizeOf(Result)); end;
  procedure Invalid;
  begin raise EReadError.Create('레이어 파일이 손상되었거나 지원하지 않는 버전입니다.'); end;
begin
  F := TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);
  try
    Result := TLayerStack.Create;
    try
      Version := Get;
      if (Version<>LegacyMagic) and (Version<>ProjectMagic) then Invalid;
      W := Get; H := Get; CheckSize(W,H);
      N := Get; Result.Active := Get;
      if (N<1) or (Result.Active<0) or (Result.Active>=N) or
        (N>(F.Size-F.Position) div (Int64(W)*H*4+8)) then Invalid;
      for var I := 1 to N do
      begin
        K := Get;
        if (K<1) or (K>65536) or (K>F.Size-F.Position) then Invalid;
        SetLength(S,K); F.ReadBuffer(S[1],K);
        P := TPaintLayer.Create; Result.Add(P);
        P.Name := string(S); Flags := Get;
        if (Flags<0) or (Flags>3) then Invalid;
        P.Visible := (Flags and 1)<>0; P.Transparent := (Flags and 2)<>0;
        if F.Size-F.Position<Int64(W)*H*4 then Invalid;
        P.Image.PixelFormat := pf32bit;
        P.Image.SetSize(W,H);
        for var Y := 0 to H-1 do
        begin
          Row := P.Image.ScanLine[Y];
          F.ReadBuffer(Row^,W*4);
          if (Version=LegacyMagic) and P.Transparent then
            for var X := 0 to W-1 do
              if Row[X]<>EmptyPixel then Row[X] := Row[X] and $FFFFFF;
        end;
      end;
      if F.Position<>F.Size then Invalid;
    except Result.Free; raise; end;
  finally F.Free; end;
end;

end.
