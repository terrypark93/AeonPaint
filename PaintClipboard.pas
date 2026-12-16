unit PaintClipboard;

interface

uses Winapi.Windows, System.SysUtils, System.Classes, Vcl.Graphics;

procedure CheckSize(W, H: Integer);
function ReadClipboardImage(Owner: HWND): TBitmap;

implementation

uses Vcl.Imaging.pngimage;

procedure CheckSize(W, H: Integer);
begin
  if (W < 1) or (H < 1) or (W > 16384) or (H > 16384) or
     (Int64(W) * H > 32 * 1024 * 1024) then
    raise ERangeError.Create('이미지는 한 변 16,384픽셀, 전체 3,355만 픽셀까지 지원합니다.');
end;

function ReadClipboardImage(Owner: HWND): TBitmap;
var
  Attempt: Integer;
  Opened: Boolean;
  Data: THandle;
  Info: Winapi.Windows.TBitmap;
  P: PByte;
  N: NativeUInt;
  Stream: TMemoryStream;
  PNG: TPngImage;
  function BigEndian32(Index: Integer): Cardinal;
  begin
    Result := (Cardinal(P[Index]) shl 24) or (Cardinal(P[Index+1]) shl 16)
      or (Cardinal(P[Index+2]) shl 8) or P[Index+3];
  end;
begin
  for Attempt := 1 to 6 do
  begin
    Opened := OpenClipboard(Owner);
    if Opened then Break;
    Sleep(15);
  end;
  if not Opened then
    raise Exception.Create('다른 앱이 클립보드를 사용 중입니다. 잠시 후 다시 시도하세요.');
  Stream := nil;
  Result := nil;
  try
    try
      // Windows also synthesizes CF_BITMAP for DIB and DIBV5 producers.
      Data := GetClipboardData(CF_BITMAP);
      if Data <> 0 then
      begin
        if GetObject(Data, SizeOf(Info), @Info) = 0 then RaiseLastOSError;
        CheckSize(Info.bmWidth, Info.bmHeight);
        Result := TBitmap.Create;
        Result.LoadFromClipboardFormat(CF_BITMAP, Data, GetClipboardData(CF_PALETTE));
        Exit;
      end;
      Data := GetClipboardData(RegisterClipboardFormat('PNG'));
      if Data = 0 then raise Exception.Create('클립보드에 붙여넣을 이미지가 없습니다.');
      N := GlobalSize(Data);
      if (N < 33) or (N > 128 * 1024 * 1024) then
        raise Exception.Create('클립보드 PNG 크기가 올바르지 않습니다.');
      P := GlobalLock(Data);
      if P = nil then RaiseLastOSError;
      try
        if (BigEndian32(0) <> $89504E47) or (BigEndian32(4) <> $0D0A1A0A)
          or (BigEndian32(12) <> $49484452) then
          raise Exception.Create('손상된 PNG 이미지입니다.');
        CheckSize(Integer(BigEndian32(16)), Integer(BigEndian32(20)));
        Stream := TMemoryStream.Create;
        Stream.WriteBuffer(P^, N);
        Stream.Position := 0;
      finally
        GlobalUnlock(Data);
      end;
    finally
      CloseClipboard;
    end;
    PNG := TPngImage.Create;
    try
      PNG.LoadFromStream(Stream);
      Result := TBitmap.Create;
      Result.PixelFormat := pf32bit;
      Result.SetSize(PNG.Width, PNG.Height);
      Result.Canvas.Brush.Color := clWhite;
      Result.Canvas.FillRect(Rect(0, 0, PNG.Width, PNG.Height));
      Result.Canvas.Draw(0, 0, PNG);
    finally
      PNG.Free;
    end;
  except
    FreeAndNil(Result);
    Stream.Free;
    raise;
  end;
  Stream.Free;
end;

end.

