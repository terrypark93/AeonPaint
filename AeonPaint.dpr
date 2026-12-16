program AeonPaint;

{$R *.res}
{$R 'PaintTheme.res' 'PaintTheme.rc'}
{$R 'PaintCursors.res' 'PaintCursors.rc'}

uses
  Vcl.Forms, Vcl.Themes, Vcl.Styles,
  PaintMain in 'PaintMain.pas',
  PaintClipboard in 'PaintClipboard.pas';

begin
  Application.Initialize;
  TStyleManager.SetStyle(TStyleManager.LoadFromResource(HInstance, 'AEON_DARK', 'VCLSTYLE'));
  Application.MainFormOnTaskbar := True;
  Application.Title := 'AeonPaint';
  Application.CreateForm(TPaintForm, PaintForm);
  Application.Run;
end.


