using System;
using System.ComponentModel;
using System.Diagnostics;
using System.Runtime.InteropServices;

namespace CBinding.ToolRunner
{
  static class Program
  {
    [DllImport ("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool SetDllDirectory (string directory);

    static int Main (string[] args)
    {
      // The IDE sets the process DLL directory to GTK. Its MinGW DLLs can be
      // incompatible with the compiler's. Reset it only in this child process.
      if (args.Length != 1)
        return 1;
      try {
        if (!SetDllDirectory (null))
          throw new Win32Exception ();
        var arguments = Environment.GetEnvironmentVariable ("CBINDING_TOOL_ARGUMENTS");
        Environment.SetEnvironmentVariable ("CBINDING_TOOL_ARGUMENTS", null);
        var start = new ProcessStartInfo (args [0], arguments) { UseShellExecute = false };
        using (var process = Process.Start (start)) {
          process.WaitForExit ();
          return process.ExitCode;
        }
      } catch (Win32Exception ex) {
        Console.Error.WriteLine ("{0}: {1}", args [0], ex.Message);
        return 1;
      }
    }
  }
}
