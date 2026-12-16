unit PaintAbout;

interface

uses Vcl.Forms;

procedure ShowPaintAbout(Owner: TForm);

implementation

{$R 'PaintAbout.res' 'PaintAbout.rc'}

uses Winapi.Windows, System.Classes, Vcl.Controls, Vcl.ExtCtrls, Vcl.StdCtrls,
  Vcl.Graphics, Vcl.Imaging.pngimage, PaintAppearance;

procedure ShowPaintAbout(Owner: TForm);
var
  Dialog: TForm;
  Artwork: TImage;
  CloseButton: TButton;
  function Dip(Value: Integer): Integer;
  begin
    Result := MulDiv(Value, Owner.CurrentPPI, 96);
  end;
  procedure AddText(const S: string; Top, Height, Size: Integer; Heading: Boolean);
  var L: TLabel;
  begin
    L := TLabel.Create(Dialog);
    L.Parent := Dialog;
    L.StyleElements := [];
    L.AutoSize := False;
    L.SetBounds(Dip(360), Dip(Top), Dip(284), Dip(Height));
    L.Font.Name := '맑은 고딕';
    L.Font.Height := -Dip(Size);
    L.Font.Color := PaleBlue;
    if Heading then
    begin
      L.Font.Name := 'Segoe UI';
      L.Font.Style := [fsBold];
      L.Font.Color := SkyBlue;
    end;
    L.WordWrap := True;
    L.Caption := S;
  end;
begin
  Dialog := TForm.CreateNew(Owner);
  try
    Dialog.PopupParent := Owner;
    Dialog.Position := poOwnerFormCenter;
    Dialog.BorderStyle := bsDialog;
    Dialog.BorderIcons := [biSystemMenu];
    Dialog.Caption := 'AeonPaint 정보';
    Dialog.StyleElements := [seBorder];
    Dialog.Color := Navy;
    Dialog.ClientWidth := Dip(664);
    Dialog.ClientHeight := Dip(272);

    Artwork := TImage.Create(Dialog);
    Artwork.Parent := Dialog;
    Artwork.SetBounds(Dip(16), Dip(16), Dip(320), Dip(240));
    Artwork.Proportional := True;
    Artwork.Stretch := True;
    Artwork.Center := True;
    var PNG := TPngImage.Create;
    try
      PNG.LoadFromResourceName(HInstance, 'ABOUT_ARTWORK');
      Artwork.Picture.Assign(PNG);
    finally
      PNG.Free;
    end;

    AddText('AeonPaint', 27, 46, 32, True);
    AddText('윈도 기본 그림판이 하두 오류나서'+sLineBreak+'코덱스가 맹글아줌..', 87, 53, 16, False);
    AddText('저작권없음..'+sLineBreak+'맘대로 써도 됨.', 157, 51, 15, False);
    CloseButton := TButton.Create(Dialog);
    CloseButton.Parent := Dialog;
    CloseButton.Caption := '닫기';
    CloseButton.SetBounds(Dip(566), Dip(225), Dip(78), Dip(31));
    CloseButton.Default := True;
    CloseButton.Cancel := True;
    CloseButton.ModalResult := mrOk;
    Dialog.ActiveControl := CloseButton;
    Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

end.


