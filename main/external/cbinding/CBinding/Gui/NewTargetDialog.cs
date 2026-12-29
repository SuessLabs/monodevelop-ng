using System;
using Gtk;

namespace CBinding
{
  public partial class NewTargetDialog : Dialog
  {
    public CMakeTarget.Types TargetType { get; private set; }
    public string TargetName { get; private set; }

    public NewTargetDialog ()
    {
      Build ();
      Response += (sender, args) => {
        if (args.ResponseId == ResponseType.Ok) {
          TargetName = targetName.Text;
          TargetType = (CMakeTarget.Types)Enum.Parse (typeof (CMakeTarget.Types), targetType.ActiveId);
        }
      };
    }
  }
}
