using Gtk;
using MonoDevelop.Core;

namespace CBinding
{
  public partial class NewTargetDialog
  {
    readonly Entry targetName = new Entry { Hexpand = true, ActivatesDefault = true };
    readonly ComboBoxText targetType = new ComboBoxText ();

    void Build ()
    {
      Title = GettextCatalog.GetString ("New Target");
      Resizable = false;
      DefaultWidth = 410;
      var grid = new Grid { BorderWidth = 12, RowSpacing = 6, ColumnSpacing = 15 };
      grid.Attach (new Label (GettextCatalog.GetString ("Target name")) { Xalign = 0 }, 0, 0, 1, 1);
      grid.Attach (targetName, 1, 0, 1, 1);
      grid.Attach (new Label (GettextCatalog.GetString ("Target type")) { Xalign = 0 }, 0, 1, 1, 1);
      grid.Attach (targetType, 1, 1, 1, 1);
      targetType.Append (nameof (CMakeTarget.Types.Binary), GettextCatalog.GetString ("Binary"));
      targetType.Append (nameof (CMakeTarget.Types.StaticLibrary), GettextCatalog.GetString ("Static Library"));
      targetType.Append (nameof (CMakeTarget.Types.SharedLibrary), GettextCatalog.GetString ("Shared Library"));
      targetType.Append (nameof (CMakeTarget.Types.Module), GettextCatalog.GetString ("Module"));
      targetType.Append (nameof (CMakeTarget.Types.ObjectLibrary), GettextCatalog.GetString ("Object"));
      targetType.Active = 0;
      ContentArea.Add (grid);
      ContentArea.ShowAll ();
      AddButton (GettextCatalog.GetString ("Cancel"), ResponseType.Cancel);
      AddButton (GettextCatalog.GetString ("OK"), ResponseType.Ok);
      DefaultResponse = ResponseType.Ok;
    }
  }
}
